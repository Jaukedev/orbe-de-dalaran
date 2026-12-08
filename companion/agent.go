package main

// Los agentes que pueden responder: Claude (tu suscripción, por la CLI de Claude
// Code), el modelo local de Ollama, o cualquier otra CLI que se configure en
// orbe.json. Todos reciben lo mismo (instrucciones + pregunta) y devuelven texto.
//
// Claude corre encerrado: sin herramientas que toquen el PC (solo WebSearch y
// WebFetch), sin servidores MCP, sin tus ajustes ni ganchos, sin guardar sesión, y
// en una carpeta vacía. Solo puede leer lo que le pasamos y buscar en la web.

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

type Agent interface {
	Name() string
	Ask(system, user string) (string, error)
}

// agentFor elige el agente según orbe.json (cambia en vivo desde el juego).
func agentFor(cfg *Config, ollama *Ollama) Agent {
	switch cfg.Agent {
	case "claude":
		return &claudeAgent{cfg: cfg}
	case "muse":
		return museAgent(cfg)
	case "chatgpt":
		return chatgptAgent(cfg)
	case "api":
		return otherAPIAgent(cfg)
	case "custom":
		return &customAgent{cfg: cfg}
	}
	return &localAgent{cfg: cfg, ollama: ollama}
}

// Claude ----------------------------------------------------------------------

type claudeAgent struct{ cfg *Config }

func (a *claudeAgent) Name() string { return "Claude (" + a.cfg.Claude.Model + ")" }

func claudeExe(cfg *Config) string {
	if cfg.Claude.Exe != "" {
		return cfg.Claude.Exe
	}
	native := filepath.Join(os.Getenv("APPDATA"), "npm", "node_modules", "@anthropic-ai", "claude-code", "bin", "claude.exe")
	if _, err := os.Stat(native); err == nil {
		return native
	}
	if p, err := exec.LookPath("claude"); err == nil {
		return p
	}
	return "claude"
}

func (a *claudeAgent) Ask(system, user string) (string, error) {
	dir := filepath.Join(exeDir(), "agente") // carpeta vacía: sin CLAUDE.md ni ajustes de ningún proyecto
	os.MkdirAll(dir, 0o755)
	sysFile := filepath.Join(dir, "instrucciones.md")
	if err := os.WriteFile(sysFile, []byte(system), 0o644); err != nil {
		return "", err
	}
	args := []string{"-p", "--output-format", "json", "--model", a.cfg.Claude.Model,
		"--append-system-prompt-file", sysFile,
		"--strict-mcp-config", "--setting-sources", "project", "--no-session-persistence",
		"--tools", "WebSearch", "WebFetch", // las únicas herramientas que existen para él…
		"--allowedTools", "WebSearch", "WebFetch"} // …y permiso para usarlas sin preguntar (-p no puede preguntar)
	cmd := exec.Command(claudeExe(a.cfg), args...)
	cmd.Dir = dir
	cmd.Stdin = strings.NewReader(user)
	hideWindow(cmd)
	var out, errb bytes.Buffer
	cmd.Stdout, cmd.Stderr = &out, &errb
	done := make(chan error, 1)
	if err := cmd.Start(); err != nil {
		return "", fmt.Errorf("no encuentro Claude Code (%v): instálalo o revisa claude.exe en orbe.json", err)
	}
	go func() { done <- cmd.Wait() }()
	select {
	case <-done:
	case <-time.After(150 * time.Second):
		killTree(cmd)
		return "", fmt.Errorf("Claude tardó demasiado")
	}
	var r struct {
		Result  string `json:"result"`
		IsError bool   `json:"is_error"`
	}
	if err := json.Unmarshal(out.Bytes(), &r); err != nil {
		return "", fmt.Errorf("Claude no respondió (%s)", strings.TrimSpace(firstLine(errb.String()+out.String())))
	}
	if r.IsError {
		if strings.Contains(r.Result, "authenticate") || strings.Contains(r.Result, "401") || strings.Contains(r.Result, "log in") {
			return "", fmt.Errorf("Claude necesita iniciar sesión: abre una terminal, escribe claude y luego /login")
		}
		return "", fmt.Errorf("Claude: %s", firstLine(r.Result))
	}
	return r.Result, nil
}

func firstLine(s string) string {
	s, _, _ = strings.Cut(strings.TrimSpace(s), "\n")
	if len(s) > 200 {
		s = s[:200]
	}
	return s
}

// Local (Ollama) --------------------------------------------------------------

type localAgent struct {
	cfg    *Config
	ollama *Ollama
}

func (a *localAgent) Name() string { return "local (" + a.cfg.Model + ")" }

func (a *localAgent) Ask(system, user string) (string, error) {
	if err := a.ollama.Ensure(); err != nil {
		return "", err
	}
	body, _ := json.Marshal(map[string]any{
		"model": a.cfg.Model, "stream": false, "format": "json", "keep_alive": "15m",
		"options": map[string]any{"temperature": 0.2, "num_ctx": 4096, "num_gpu": a.cfg.GPULayers},
		"messages": []map[string]string{{"role": "system", "content": system}, {"role": "user", "content": user}},
	})
	c := http.Client{Timeout: 120 * time.Second}
	resp, err := c.Post(a.cfg.OllamaURL+"/api/chat", "application/json", bytes.NewReader(body))
	if err != nil {
		return "", fmt.Errorf("Ollama no responde: %w", err)
	}
	defer resp.Body.Close()
	var out struct {
		Message struct{ Content string } `json:"message"`
		Error   string                   `json:"error"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", err
	}
	if out.Error != "" {
		return "", fmt.Errorf("Ollama: %s", out.Error)
	}
	return out.Message.Content, nil
}

// Personalizado: cualquier CLI. En orbe.json, "custom": {"command": ["mi-agente", "-p"]}
// La pregunta (con las instrucciones delante) entra por la entrada estándar.

type customAgent struct{ cfg *Config }

func (a *customAgent) Name() string { return "personalizado" }

func (a *customAgent) Ask(system, user string) (string, error) {
	c := a.cfg.Custom.Command
	if len(c) == 0 {
		return "", fmt.Errorf("falta \"custom\": {\"command\": [...]} en orbe.json")
	}
	cmd := exec.Command(c[0], c[1:]...)
	cmd.Stdin = strings.NewReader(system + "\n\n" + user)
	hideWindow(cmd)
	out, err := cmd.Output()
	if err != nil {
		return "", fmt.Errorf("el agente personalizado falló: %v", err)
	}
	return string(out), nil
}

// API compatible con OpenAI: Muse Spark de Meta, u otra (OpenRouter, DeepSeek,
// Groq…) configurada en orbe.json. La clave va en un .txt aparte que se abre con
// el Bloc de notas desde Ajustes: nunca pasa por el juego ni por su registro de chat.

type apiAgent struct {
	name, url, model, keyFile, keyHelp string
	search                             bool // Responses API con la búsqueda web de la propia API
}

func museAgent(cfg *Config) *apiAgent {
	return &apiAgent{name: "Muse Spark (" + cfg.Muse.Model + ")", url: "https://api.meta.ai/v1", model: cfg.Muse.Model,
		keyFile: "clave-muse.txt", search: true,
		keyHelp: "tu clave de la API de Meta (empieza con LLM_). Se crea en https://dev.meta.ai > API keys > Create API key."}
}

// ChatGPT por la API de OpenAI (de pago por uso, aparte de la suscripción de ChatGPT), con su búsqueda web.
func chatgptAgent(cfg *Config) *apiAgent {
	return &apiAgent{name: "ChatGPT (" + cfg.ChatGPT.Model + ")", url: "https://api.openai.com/v1", model: cfg.ChatGPT.Model,
		keyFile: "clave-chatgpt.txt", search: true,
		keyHelp: "tu clave de la API de OpenAI (empieza con sk-). Se crea en https://platform.openai.com/api-keys."}
}

func otherAPIAgent(cfg *Config) *apiAgent {
	return &apiAgent{name: "API (" + cfg.API.Model + ")", url: strings.TrimRight(cfg.API.URL, "/"), model: cfg.API.Model,
		keyFile: "clave-api.txt", search: cfg.API.Search,
		keyHelp: "la clave de tu API compatible con OpenAI. La dirección y el modelo van en orbe.json, en \"api\"."}
}

func (a *apiAgent) Name() string { return a.name }

func (a *apiAgent) keyPath() string { return filepath.Join(exeDir(), a.keyFile) }

// key: la primera línea del .txt que no sea un comentario.
func (a *apiAgent) key() string {
	data, _ := os.ReadFile(a.keyPath())
	for _, l := range strings.Split(string(data), "\n") {
		if l = strings.TrimSpace(l); l != "" && !strings.HasPrefix(l, "#") {
			return l
		}
	}
	switch a.keyFile {
	case "clave-muse.txt":
		return os.Getenv("MODEL_API_KEY")
	case "clave-chatgpt.txt":
		return os.Getenv("OPENAI_API_KEY")
	}
	return ""
}

// OpenKeyFile crea el .txt con instrucciones si no existe y lo abre en el Bloc de notas.
func (a *apiAgent) OpenKeyFile() error {
	if _, err := os.Stat(a.keyPath()); os.IsNotExist(err) {
		help := "# Pega en la línea de abajo " + a.keyHelp + "\n# Guarda (Ctrl+S), cierra y pulsa \"Guardar y probar\" en el juego.\n# La clave solo se usa desde este PC para hablar con la API.\n\n"
		if err := os.WriteFile(a.keyPath(), []byte(help), 0o600); err != nil {
			return err
		}
	}
	return exec.Command("notepad.exe", a.keyPath()).Start()
}

func (a *apiAgent) Ask(system, user string) (string, error) {
	key := a.key()
	if key == "" {
		return "", fmt.Errorf("falta la clave: en Ajustes pulsa \"Poner clave\"")
	}
	if a.url == "" || a.model == "" {
		return "", fmt.Errorf("falta \"api\": {\"url\": ..., \"model\": ...} en orbe.json")
	}
	var body []byte
	endpoint := a.url + "/chat/completions"
	if a.search { // la búsqueda web solo existe en la Responses API
		endpoint = a.url + "/responses"
		body, _ = json.Marshal(map[string]any{"model": a.model, "instructions": system, "input": user,
			"tools": []map[string]string{{"type": "web_search"}}})
	} else {
		body, _ = json.Marshal(map[string]any{"model": a.model,
			"messages": []map[string]string{{"role": "system", "content": system}, {"role": "user", "content": user}}})
	}
	req, _ := http.NewRequest("POST", endpoint, bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+key)
	req.Header.Set("Content-Type", "application/json")
	resp, err := (&http.Client{Timeout: 150 * time.Second}).Do(req)
	if err != nil {
		return "", fmt.Errorf("%s no responde: %v", a.name, err)
	}
	defer resp.Body.Close()
	raw, _ := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	return parseAPIReply(resp.StatusCode, raw)
}

// parseAPIReply saca el texto de una respuesta de chat/completions o de responses.
func parseAPIReply(status int, raw []byte) (string, error) {
	var r struct {
		Choices []struct {
			Message struct{ Content string } `json:"message"`
		} `json:"choices"`
		OutputText string `json:"output_text"`
		Output     []struct {
			Type    string `json:"type"`
			Content []struct {
				Type string `json:"type"`
				Text string `json:"text"`
			} `json:"content"`
		} `json:"output"`
		Error json.RawMessage `json:"error"`
	}
	json.Unmarshal(raw, &r)
	switch {
	case status == 401 || status == 403:
		return "", fmt.Errorf("la API rechazó la clave o tu cuenta (%d): %s", status, firstLine(string(raw)))
	case status >= 300:
		return "", fmt.Errorf("la API respondió %d: %s", status, firstLine(string(raw)))
	}
	if len(r.Choices) > 0 {
		return r.Choices[0].Message.Content, nil
	}
	if r.OutputText != "" {
		return r.OutputText, nil
	}
	var sb strings.Builder
	for _, o := range r.Output {
		for _, c := range o.Content {
			if c.Type == "output_text" {
				sb.WriteString(c.Text)
			}
		}
	}
	if sb.Len() == 0 {
		return "", fmt.Errorf("la API no devolvió texto: %s", firstLine(string(raw)))
	}
	return sb.String(), nil
}

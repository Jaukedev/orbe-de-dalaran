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
	case "chatgpt":
		return &codexAgent{}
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

// ChatGPT (Codex CLI) ---------------------------------------------------------
// Como Claude: el programa oficial de OpenAI con la sesión de tu cuenta de ChatGPT,
// así que entra en tu suscripción (Plus o Pro) y no se paga aparte como la API.

type codexAgent struct{}

func (a *codexAgent) Name() string { return "ChatGPT (Codex)" }

func codexExe() string {
	if p, err := exec.LookPath("codex"); err == nil {
		return p
	}
	return "codex"
}

func (a *codexAgent) Ask(system, user string) (string, error) {
	dir := filepath.Join(exeDir(), "agente") // la misma carpeta vacía que Claude
	os.MkdirAll(dir, 0o755)
	outFile := filepath.Join(dir, "codex-respuesta.txt")
	os.Remove(outFile)
	// sin -m: el modelo que tu plan tenga por defecto. exec ya corre en solo lectura.
	cmd := exec.Command(codexExe(), "exec", "--skip-git-repo-check", "-o", outFile, "-")
	cmd.Dir = dir
	cmd.Stdin = strings.NewReader(system + "\n\n---\n\n" + user) // Codex no tiene instrucciones aparte: van primero
	hideWindow(cmd)
	var out bytes.Buffer
	cmd.Stdout, cmd.Stderr = &out, &out
	done := make(chan error, 1)
	if err := cmd.Start(); err != nil {
		return "", fmt.Errorf("no encuentro Codex (%v): pulsa Activar en Ajustes", err)
	}
	go func() { done <- cmd.Wait() }()
	var err error
	select {
	case err = <-done:
	case <-time.After(150 * time.Second):
		killTree(cmd)
		return "", fmt.Errorf("ChatGPT tardó demasiado")
	}
	if reply, _ := os.ReadFile(outFile); len(bytes.TrimSpace(reply)) > 0 {
		return strings.TrimSpace(string(reply)), nil
	}
	log := strings.ToLower(out.String())
	if strings.Contains(log, "login") || strings.Contains(log, "401") || strings.Contains(log, "auth") {
		return "", fmt.Errorf("ChatGPT necesita iniciar sesión: pulsa Activar en Ajustes")
	}
	return "", fmt.Errorf("ChatGPT no respondió (%v: %s)", err, firstLine(out.String()))
}

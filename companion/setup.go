package main

// Estado y activación de cada agente, para Ajustes: sin preguntarle nada a nadie (es
// instantáneo) se ve si cada uno está listo, y "Activar" abre justo lo que falta: el
// instalador, la página de la clave, el Bloc de notas o la descarga del modelo.

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

var agentOrder = []string{"claude", "chatgpt", "muse", "api", "local"}

// readiness: ok, y si no, qué falta (en pocas palabras, para el juego).
func readiness(cfg *Config, name string) (bool, string) {
	switch name {
	case "claude":
		if !claudeInstalled(cfg) {
			return false, "falta instalar Claude Code"
		}
		if !claudeLoggedIn() {
			return false, "falta iniciar sesión en Claude"
		}
	case "chatgpt", "muse", "api":
		a := apiFor(cfg, name)
		if a.key() == "" {
			return false, "falta la clave"
		}
		if a.url == "" || a.model == "" {
			return false, "falta la dirección o el modelo en orbe.json"
		}
	case "local":
		if !ollamaInstalled(cfg) {
			return false, "falta instalar Ollama"
		}
		if !ollamaHasModel(cfg.Model) {
			return false, "falta bajar el modelo " + cfg.Model
		}
	}
	return true, "listo"
}

// statusBlock: lo que va al final de cada respuesta de Ajustes, una línea por agente.
func statusBlock(cfg *Config) string {
	var b strings.Builder
	b.WriteString("\n##ESTADOS##")
	for _, n := range agentOrder {
		ok, why := readiness(cfg, n)
		fmt.Fprintf(&b, "\n%s=%v=%s", n, ok, why)
	}
	return b.String()
}

func apiFor(cfg *Config, name string) *apiAgent {
	switch name {
	case "chatgpt":
		return chatgptAgent(cfg)
	case "muse":
		return museAgent(cfg)
	}
	return otherAPIAgent(cfg)
}

func claudeInstalled(cfg *Config) bool {
	exe := claudeExe(cfg)
	if _, err := os.Stat(exe); err == nil {
		return true
	}
	_, err := exec.LookPath(exe)
	return err == nil
}

// Claude Code guarda la sesión en ~/.claude/.credentials.json
func claudeLoggedIn() bool {
	home, _ := os.UserHomeDir()
	_, err := os.Stat(filepath.Join(home, ".claude", ".credentials.json"))
	return err == nil
}

func ollamaInstalled(cfg *Config) bool {
	if _, err := os.Stat(cfg.OllamaExe); err == nil {
		return true
	}
	_, err := exec.LookPath("ollama")
	return err == nil
}

// ollamaHasModel mira el manifiesto en ~/.ollama (o OLLAMA_MODELS): "qwen2.5:3b" → library/qwen2.5/3b
func ollamaHasModel(model string) bool {
	dir := os.Getenv("OLLAMA_MODELS")
	if dir == "" {
		home, _ := os.UserHomeDir()
		dir = filepath.Join(home, ".ollama", "models")
	}
	name, tag, ok := strings.Cut(model, ":")
	if !ok {
		tag = "latest"
	}
	if !strings.Contains(name, "/") {
		name = "library/" + name
	}
	_, err := os.Stat(filepath.Join(dir, "manifests", "registry.ollama.ai", filepath.FromSlash(name), tag))
	return err == nil
}

// activate abre lo que le falta al agente. Devuelve qué hizo, para el juego.
func activate(cfg *Config, name string) string {
	const alt = " (puede quedar detrás del juego: Alt+Tab)"
	switch name {
	case "claude":
		if !claudeInstalled(cfg) {
			// el instalador oficial; al terminar abre claude, que pide iniciar sesión
			terminal("irm https://claude.ai/install.ps1 | iex; claude")
			return "Abrí una ventana que instala Claude Code y luego te pide iniciar sesión" + alt + ". Necesitas una suscripción de Claude (Pro o Max)."
		}
		terminal("& '" + claudeExe(cfg) + "'")
		return "Abrí Claude en una ventana" + alt + ": elige iniciar sesión con tu cuenta de Claude y luego ciérrala."
	case "chatgpt", "muse", "api":
		a := apiFor(cfg, name)
		pages := map[string]string{"chatgpt": "https://platform.openai.com/api-keys", "muse": "https://dev.meta.ai"}
		if u := pages[name]; u != "" {
			openURL(u)
		}
		if name == "api" {
			exec.Command("notepad.exe", filepath.Join(exeDir(), "orbe.json")).Start()
		}
		if err := a.OpenKeyFile(); err != nil {
			return "No pude abrir " + a.keyFile + ": " + err.Error()
		}
		if name == "api" {
			return "Abrí orbe.json (pon la dirección y el modelo en \"api\") y " + a.keyFile + " (pega la clave)" + alt + "."
		}
		return "Abrí la página de claves y " + a.keyFile + alt + ": crea una clave, pégala en el Bloc de notas y guarda."
	case "local":
		if !ollamaInstalled(cfg) {
			openURL("https://ollama.com/download")
			return "Abrí la descarga de Ollama" + alt + ". Instálalo y vuelve a pulsar Activar para bajar el modelo."
		}
		terminal("ollama pull " + cfg.Model)
		return "Abrí una ventana que baja el modelo " + cfg.Model + alt + " (unos 2 GB)."
	}
	return "Ese agente no se activa desde aquí."
}

func openURL(u string) { exec.Command("rundll32", "url.dll,FileProtocolHandler", u).Start() }

// terminal abre una ventana de PowerShell visible que corre script y queda abierta.
func terminal(script string) {
	exec.Command("cmd", "/c", "start", "Orbe de Dalaran", "powershell", "-NoExit", "-NoProfile", "-Command", script).Start()
}

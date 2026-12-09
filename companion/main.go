// orbe.exe: el programa acompañante del addon Orbe de Dalaran.
//
//	orbe            escucha al juego en segundo plano (arranca con Windows, sin ventana);
//	                prende Ollama solo cuando hace falta. Lo que hace queda en orbe.log
//	orbe index      solo regenera el índice de búsqueda del addon
//	orbe preparar   índice, clave, ranuras y señales, sin quedarse escuchando
//	orbe preguntar "¿dónde está Senani?"   prueba el modelo sin el juego
//
// Configuración: orbe.json junto al .exe (se crea la primera vez).
package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"runtime/debug"
	"strings"
	"sync"
	"time"
)

type Config struct {
	Agent  string `json:"agent"` // claude | chatgpt | muse | api | local | custom (se elige en el juego: Orbe > Ajustes)
	Claude struct {
		Model string `json:"model"` // haiku | sonnet | opus
		Exe   string `json:"exe"`   // vacío: el claude.exe de Claude Code
	} `json:"claude"`
	ChatGPT struct {
		Model string `json:"model"` // gpt-5-nano | gpt-5-mini | gpt-5; la clave va en clave-chatgpt.txt
	} `json:"chatgpt"`
	Muse struct {
		Model string `json:"model"` // muse-spark-1.3 | muse-spark-1.3-contributor (más barato; Meta entrena con lo que mandas)
	} `json:"muse"`
	API struct { // otra API compatible con OpenAI; la clave va en clave-api.txt
		URL    string `json:"url"` // p. ej. https://openrouter.ai/api/v1
		Model  string `json:"model"`
		Search bool   `json:"search"` // usar la Responses API con su búsqueda web
	} `json:"api"`
	Custom struct {
		Command []string `json:"command"` // otra CLI de agente; la pregunta entra por stdin
	} `json:"custom"`
	NoAutostart bool   `json:"noAutostart"` // true: no arrancar con Windows (casilla en Orbe > Ajustes)
	WowDir      string `json:"wowDir"`
	Model       string `json:"model"`
	OllamaURL   string `json:"ollamaURL"`
	OllamaExe   string `json:"ollamaExe"`
	GPULayers   int    `json:"gpuLayers"` // 0: el modelo va por CPU y la VRAM queda para el juego
	Voice       struct {
		Enabled    bool   `json:"enabled"`
		PiperExe   string `json:"piperExe"`
		PiperModel string `json:"piperModel"`
	} `json:"voice"`
}

func exeDir() string {
	p, err := os.Executable()
	if err != nil || strings.Contains(p, os.TempDir()) { // "go run": la carpeta actual
		d, _ := os.Getwd()
		return d
	}
	return filepath.Dir(p)
}

func loadConfig() (*Config, error) {
	path := filepath.Join(exeDir(), "orbe.json")
	cfg := &Config{
		WowDir:    `C:\Program Files (x86)\World of Warcraft\_forever_`,
		Model:     "qwen2.5:3b",
		OllamaURL: "http://127.0.0.1:11434",
		OllamaExe: filepath.Join(os.Getenv("LOCALAPPDATA"), "Programs", "Ollama", "ollama.exe"),
	}
	data, err := os.ReadFile(path)
	if err != nil && !os.IsNotExist(err) {
		return nil, err
	}
	if err == nil {
		if err := json.Unmarshal(data, cfg); err != nil {
			return nil, err
		}
	}
	if cfg.Agent == "" {
		cfg.Agent = "claude"
	}
	if cfg.Claude.Model == "" {
		cfg.Claude.Model = "sonnet"
	}
	if cfg.ChatGPT.Model == "" {
		cfg.ChatGPT.Model = "gpt-5-mini"
	}
	if cfg.Muse.Model == "" {
		cfg.Muse.Model = "muse-spark-1.3"
	}
	return cfg, saveConfig(cfg) // deja escritas las claves nuevas para quien quiera editarlas
}

func saveConfig(cfg *Config) error {
	out, _ := json.MarshalIndent(cfg, "", "  ")
	return writeAtomic(filepath.Join(exeDir(), "orbe.json"), out)
}

var agentNames = map[string]bool{"claude": true, "chatgpt": true, "muse": true, "api": true, "local": true, "custom": true}
var chatgptModels = map[string]string{"rapido": "gpt-5-nano", "equilibrado": "gpt-5-mini", "maximo": "gpt-5"}
var claudeModels = map[string]bool{"haiku": true, "sonnet": true, "opus": true}
var museModels = map[string]string{"normal": "muse-spark-1.3", "economico": "muse-spark-1.3-contributor"}

// applyConfig aplica un cambio pedido desde el juego ("agent=claude model=sonnet"),
// lo guarda y prueba el agente. Devuelve lo que se muestra en Ajustes, y al final el
// estado de todos los agentes (statusBlock) para que el juego lo muestre al elegir.
func applyConfig(cfg *Config, kv map[string]string, agent func() Agent) string {
	return configReply(cfg, kv, agent) + statusBlock(cfg)
}

func configReply(cfg *Config, kv map[string]string, agent func() Agent) string {
	if kv["revisar"] != "" { // solo el estado, sin cambiar ni probar nada
		return ""
	}
	if v := kv["activar"]; agentNames[v] {
		return activate(cfg, v)
	}
	if v := kv["instalar"]; v != "" {
		return installGame(cfg, v)
	}
	if v := kv["autoarranque"]; v != "" {
		cfg.NoAutostart = v == "0"
		if err := saveConfig(cfg); err != nil {
			return "No pude guardar orbe.json: " + err.Error()
		}
		if err := setAutostart(!cfg.NoAutostart); err != nil {
			return "No pude cambiar el arranque con Windows: " + err.Error()
		}
		return map[bool]string{true: "Listo: el programa Orbe se abrirá solo con Windows.", false: "Listo: el programa Orbe ya no se abrirá con Windows."}[!cfg.NoAutostart]
	}
	if v := chatgptModels[kv["gpt"]]; v != "" {
		cfg.ChatGPT.Model = v
	}
	if v := kv["agent"]; agentNames[v] {
		cfg.Agent = v
	}
	if v := kv["model"]; claudeModels[v] {
		cfg.Claude.Model = v
	}
	if v := museModels[kv["muse"]]; v != "" {
		cfg.Muse.Model = v
	}
	if err := saveConfig(cfg); err != nil {
		return "No pude guardar orbe.json: " + err.Error()
	}
	a := agent()
	if kv["abrir"] == "clave" { // "Poner clave": el Bloc de notas con el .txt de la clave
		api, ok := a.(*apiAgent)
		if !ok {
			return a.Name() + " no usa clave."
		}
		if err := api.OpenKeyFile(); err != nil {
			return "No pude abrir " + api.keyFile + ": " + err.Error()
		}
		return "Abrí " + api.keyFile + " en el Bloc de notas (puede quedar detrás del juego: Alt+Tab). Pega la clave, guarda y pulsa Guardar y probar."
	}
	if _, err := a.Ask(`Responde SOLO con JSON: {"respuesta": "listo"}`, "prueba de conexión"); err != nil {
		return "Elegido " + a.Name() + ", pero no responde: " + err.Error()
	}
	return "Listo: ahora te responde " + a.Name() + "."
}

func say(format string, a ...any) {
	line := time.Now().Format("2006-01-02 15:04:05 ") + fmt.Sprintf(format, a...)
	fmt.Println(line) // sin consola (arranque con Windows) no se ve, por eso también va a orbe.log
	logLine(line)
}

func ollamaUp(cfg *Config) bool {
	c := http.Client{Timeout: 2 * time.Second}
	r, err := c.Get(cfg.OllamaURL + "/api/tags")
	if err != nil {
		return false
	}
	r.Body.Close()
	return r.StatusCode == 200
}

func historyLog(q, a string) {
	f, err := os.OpenFile(filepath.Join(exeDir(), "historial.log"), os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
	if err != nil {
		return
	}
	defer f.Close()
	fmt.Fprintf(f, "%s\nP: %s\nR: %s\n\n", time.Now().Format("2006-01-02 15:04:05"), q, a)
}

func main() {
	listening := len(os.Args) == 1 // sin argumentos: el modo que escucha al juego
	if !listening {
		attachConsole() // "orbe.exe preguntar …" desde una terminal muestra su salida ahí
	}
	if listening {
		lock, ok := singleInstance()
		if !ok {
			return // ya hay un orbe escuchando
		}
		// Sin consola, un fallo no deja rastro: se anota en orbe.log y el orbe se
		// vuelve a lanzar solo (soltando antes el candado de una sola copia).
		defer func() {
			if r := recover(); r != nil {
				say("FALLO: %v\n%s", r, debug.Stack())
				lock.Close()
				again := exec.Command(os.Args[0])
				again.Dir = exeDir()
				hideWindow(again)
				if err := again.Start(); err != nil {
					say("no pude reiniciarme: %v", err)
				}
			}
		}()
		defer lock.Close()
	}
	cfg, err := loadConfig()
	if err != nil {
		fail("orbe.json: %v", err)
	}
	if listening {
		if err := setAutostart(!cfg.NoAutostart); err != nil {
			say("no pude ajustar el arranque con Windows: %v", err)
		}
	}
	addons := filepath.Join(cfg.WowDir, "Interface", "AddOns")
	if _, err := os.Stat(filepath.Join(addons, "OrbeDeDalaran")); err != nil {
		fail("no encuentro el addon en %s: revisa wowDir en orbe.json", addons)
	}
	say("Leyendo los datos de Polestar…")
	db, err := LoadDB(addons)
	if err != nil {
		fail("no pude leer Polestar_QuestDB: %v", err)
	}
	if len(db.Quests) == 0 {
		say("Polestar no está instalado: funciono sin su base de misiones (sin búsqueda de misiones ni rutas).")
	}
	n, err := writeIndex(db, filepath.Join(addons, "OrbeDeDalaran"))
	if err != nil {
		fail("no pude escribir el índice: %v", err)
	}
	say("Índice: %d nombres (%d misiones, %d PNJ, %d ítems).", n, len(db.Quests), len(db.Npcs), len(db.Items))
	if len(os.Args) > 1 && os.Args[1] == "index" {
		return
	}
	if len(os.Args) > 1 && os.Args[1] == "preparar" {
		need, err := NewBridge(cfg.WowDir).Setup()
		if err != nil {
			fail("no pude preparar el puente: %v", err)
		}
		say("Puente listo (en el juego hace falta: %s).", map[string]string{"": "nada", "reload": "/reload", "relaunch": "cerrarlo y abrirlo"}[need])
		return
	}

	ollama := &Ollama{cfg: cfg}
	defer ollama.Stop()
	agent := func() Agent { return agentFor(cfg, ollama) }
	brain := NewBrain(db, cfg, agent)

	if len(os.Args) > 2 && os.Args[1] == "preguntar" {
		a := &Ask{ID: "prueba", Question: strings.Join(os.Args[2:], " ")}
		if f := os.Getenv("ORBE_CTX"); f != "" { // líneas de contexto como las manda el juego, para probar
			data, _ := os.ReadFile(f)
			a.Ctx = strings.Split(strings.TrimSpace(strings.ReplaceAll(string(data), "\r", "")), "\n")
		}
		text, actions, err := brain.Ask(a)
		if err != nil {
			fail("%v", err)
		}
		fmt.Printf("%s\n[acciones: %s]\n", text, actions)
		return
	}

	b := NewBridge(cfg.WowDir)
	need, err := b.Setup()
	if err != nil {
		fail("no pude preparar el puente: %v", err)
	}
	switch need {
	case "relaunch":
		say("Archivos del puente creados. CIERRA Y VUELVE A ABRIR el juego una vez para que vea las señales.")
	case "reload":
		say("Archivos del puente creados. Escribe /reload en el juego.")
	}
	pat := b.linePattern()
	answer := func(a *Ask) {
		defer func() { // una pregunta que hace fallar algo no tumba el programa
			if r := recover(); r != nil {
				say("FALLO con la pregunta %q: %v\n%s", a.Question, r, debug.Stack())
				b.Deliver(a.ID, "El orbe tropezó con esa pregunta. Inténtalo de nuevo con otras palabras.", "")
			}
		}()
		if a.Cfg != nil { // un cambio desde Orbe > Ajustes
			status := applyConfig(cfg, a.Cfg, agent)
			say("Ajustes: %v → %s", a.Cfg, status)
			if err := b.Deliver(a.ID, status, ""); err != nil {
				say("no pude entregar la respuesta: %v", err)
			}
			return
		}
		if strings.TrimSpace(a.Question) == "" {
			return
		}
		say("Pregunta (%s): %s", agent().Name(), a.Question)
		traySetTip("Orbe de Dalaran: pensando…")
		defer traySetTip("Orbe de Dalaran: escuchando")
		start := time.Now()
		text, actions, err := brain.Ask(a)
		if err != nil {
			text, actions = "El orbe se nubló: "+err.Error(), ""
		}
		say("Respuesta (%.1f s): %s %s", time.Since(start).Seconds(), text, actions)
		historyLog(a.Question, text)
		if err := b.Deliver(a.ID, text, actions); err != nil {
			say("no pude entregar la respuesta: %v", err)
		}
		if cfg.Voice.Enabled {
			go speak(cfg, text)
		}
	}

	// Si el juego ya estaba abierto: su saludo y lo que preguntó hace poco.
	pending, err := b.CatchUp(pat, time.Now(), 10*time.Minute)
	if err != nil {
		say("error leyendo el registro: %v", err)
	}
	if b.gen != "" {
		say("El juego ya estaba abierto (sesión %s).", b.gen)
	}

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt)
	quit := make(chan struct{})
	var quitOnce sync.Once
	stopTray := startTray(filepath.Join(addons, "OrbeDeDalaran", "Media", "Orb.tga"), func() { quitOnce.Do(func() { close(quit) }) })
	defer stopTray()
	say("El orbe escucha. Pregunta en el juego con /orbe. Para cerrarlo: clic derecho en su ícono, junto al reloj.")
	for _, a := range pending {
		answer(a)
	}
	tick := time.NewTicker(250 * time.Millisecond)
	defer tick.Stop()
	for {
		select {
		case <-stop:
			say("Cerrando el orbe.")
			return
		case <-quit:
			say("Cerrando el orbe (desde la bandeja).")
			return
		case <-tick.C:
		}
		ollama.StopIfIdle()
		asks, hello, err := b.Poll(pat)
		if err != nil {
			say("error leyendo el registro: %v", err)
			continue
		}
		if hello {
			say("El juego saludó (sesión %s).", b.gen)
		}
		for _, a := range asks {
			answer(a)
		}
	}
}

func fail(format string, a ...any) {
	say("ERROR: "+format, a...) // queda en orbe.log
	os.Exit(1)
}

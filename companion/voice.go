package main

// Fase 5, opcional: la respuesta en voz alta con Piper (voz local, sin conexión).
// Se activa en orbe.json: "voice": {"enabled": true, "piperExe": "...\\piper.exe",
// "piperModel": "...\\es_MX-claude-high.onnx"}. Suena en el PC, así que también
// llega al stream.

import (
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"sync"
)

var speakMu sync.Mutex
var wowCodes = regexp.MustCompile(`\|c[0-9a-fA-F]{8}|\|r|\|H[^|]*\|h|\|h|\|T[^|]*\|t|\{mapa:\d+\}`)

func speak(cfg *Config, text string) {
	if cfg.Voice.PiperExe == "" || cfg.Voice.PiperModel == "" {
		return
	}
	speakMu.Lock() // una frase a la vez
	defer speakMu.Unlock()
	text = wowCodes.ReplaceAllString(text, "")
	wav := filepath.Join(os.TempDir(), "orbe-voz.wav")
	cmd := exec.Command(cfg.Voice.PiperExe, "--model", cfg.Voice.PiperModel, "--output_file", wav)
	cmd.Stdin = strings.NewReader(text)
	hideWindow(cmd)
	if err := cmd.Run(); err != nil {
		say("voz: %v", err)
		return
	}
	play := exec.Command("powershell", "-NoProfile", "-Command",
		"(New-Object Media.SoundPlayer $args[0]).PlaySync()", wav)
	hideWindow(play)
	if err := play.Run(); err != nil {
		say("voz: %v", err)
	}
}

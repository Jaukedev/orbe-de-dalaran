package main

// Para que el orbe corra invisible y arranque con Windows sin que lo notes:
//   * Ollama solo se prende cuando llega una pregunta y se apaga tras 10 minutos
//     sin uso, así que en reposo el programa casi no gasta nada.
//   * Una sola copia a la vez: si ya hay una escuchando, la nueva se va.
//   * Lo que hace queda en orbe.log (sin consola no hay dónde mostrarlo).

import (
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"sync"
	"time"
)

const ollamaIdle = 10 * time.Minute

type Ollama struct {
	cfg     *Config
	mu      sync.Mutex
	proc    *exec.Cmd // el que prendimos nosotros, o nil
	lastUse time.Time
}

// Ensure deja Ollama respondiendo; lo prende si hace falta.
func (o *Ollama) Ensure() error {
	o.mu.Lock()
	defer o.mu.Unlock()
	o.lastUse = time.Now()
	if ollamaUp(o.cfg) {
		return nil
	}
	cmd := exec.Command(o.cfg.OllamaExe, "serve")
	hideWindow(cmd)
	if err := cmd.Start(); err != nil {
		return fmt.Errorf("no pude prender Ollama (%s): %w", o.cfg.OllamaExe, err)
	}
	o.proc = cmd
	go cmd.Wait() // que no quede un proceso zombi al apagarlo
	say("Ollama prendido.")
	for i := 0; i < 40; i++ {
		if ollamaUp(o.cfg) {
			return nil
		}
		time.Sleep(500 * time.Millisecond)
	}
	return fmt.Errorf("Ollama no respondió en 20 s")
}

// StopIfIdle apaga el Ollama que prendimos si lleva rato sin uso.
func (o *Ollama) StopIfIdle() {
	o.mu.Lock()
	defer o.mu.Unlock()
	if o.proc != nil && time.Since(o.lastUse) > ollamaIdle {
		killTree(o.proc)
		o.proc = nil
		say("Ollama apagado tras %d minutos sin preguntas.", int(ollamaIdle.Minutes()))
	}
}

func (o *Ollama) Stop() {
	o.mu.Lock()
	defer o.mu.Unlock()
	if o.proc != nil {
		killTree(o.proc)
		o.proc = nil
	}
}

// singleInstance: el puerto local sirve de candado y se suelta solo si el
// programa se cierra o se cae.
func singleInstance() (net.Listener, bool) {
	l, err := net.Listen("tcp", "127.0.0.1:47231")
	return l, err == nil
}

var logMu sync.Mutex

// logLine agrega una línea a orbe.log; si pasa de 1 MB, empieza uno nuevo.
func logLine(line string) {
	logMu.Lock()
	defer logMu.Unlock()
	path := filepath.Join(exeDir(), "orbe.log")
	if st, err := os.Stat(path); err == nil && st.Size() > 1<<20 {
		os.Rename(path, path+".1")
	}
	f, err := os.OpenFile(path, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
	if err != nil {
		return
	}
	defer f.Close()
	fmt.Fprintln(f, line)
}

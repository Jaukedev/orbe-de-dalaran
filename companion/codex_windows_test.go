//go:build windows

package main

import (
	"os"
	"path/filepath"
	"testing"
)

// Un codex.cmd falso en el PATH: el orbe tiene que leer la respuesta del archivo de -o.
func TestCodexAgentReadsLastMessage(t *testing.T) {
	bin, work := t.TempDir(), t.TempDir()
	// args: exec --skip-git-repo-check -o ARCHIVO -  → %4 es el archivo
	os.WriteFile(filepath.Join(bin, "codex.cmd"), []byte("@echo {\"respuesta\":\"hola\"}> %4\r\n"), 0o755)
	t.Setenv("PATH", bin+string(os.PathListSeparator)+os.Getenv("PATH"))
	old, _ := os.Getwd()
	os.Chdir(work) // exeDir() en pruebas es la carpeta actual: que "agente" quede en un temporal
	defer os.Chdir(old)
	got, err := (&codexAgent{}).Ask("instrucciones", "pregunta")
	if err != nil || got != `{"respuesta":"hola"}` {
		t.Fatalf("got %q err %v", got, err)
	}
}

// Sin codex en el PATH falta instalarlo; con uno que dice "sesión iniciada", está listo.
func TestCodexReadiness(t *testing.T) {
	bin := t.TempDir()
	t.Setenv("PATH", bin)
	if ok, why := readiness(&Config{}, "chatgpt"); ok || why != "falta instalar Codex" {
		t.Fatalf("sin codex: %v %q", ok, why)
	}
	os.WriteFile(filepath.Join(bin, "codex.cmd"), []byte("@exit /b 1\r\n"), 0o755)
	if ok, why := readiness(&Config{}, "chatgpt"); ok || why != "falta iniciar sesión en ChatGPT" {
		t.Fatalf("sin sesión: %v %q", ok, why)
	}
	os.WriteFile(filepath.Join(bin, "codex.cmd"), []byte("@exit /b 0\r\n"), 0o755)
	if ok, _ := readiness(&Config{}, "chatgpt"); !ok {
		t.Fatal("con sesión debería estar listo")
	}
}

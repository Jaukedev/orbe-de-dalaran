//go:build windows

package main

import (
	"os"
	"os/exec"
	"strings"
)

const runKey = `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`

// setAutostart: orbe.exe arranca con Windows (solo este usuario, sin pedir administrador).
// Se llama en cada arranque, así que si el addon cambia de carpeta la ruta se corrige sola.
func setAutostart(on bool) error {
	exe, err := os.Executable()
	if err != nil || strings.Contains(exe, os.TempDir()) { // "go run" o pruebas: no registrar un .exe temporal
		return err
	}
	args := []string{"delete", runKey, "/v", "OrbeDeDalaran", "/f"}
	if on {
		args = []string{"add", runKey, "/v", "OrbeDeDalaran", "/t", "REG_SZ", "/d", `"` + exe + `"`, "/f"}
	}
	cmd := exec.Command("reg", args...)
	hideWindow(cmd)
	if err := cmd.Run(); err != nil && on { // borrar lo que no existe falla y da igual
		return err
	}
	return nil
}

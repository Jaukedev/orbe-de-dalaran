//go:build windows

package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// setAutostart: orbe.exe arranca con Windows con un acceso directo en la carpeta Inicio
// (solo este usuario, sin pedir administrador). La clave Run de 1.2.2 se borra: en algunos
// PCs Windows la salta sin decir por qué; la carpeta Inicio sí se respeta.
func setAutostart(on bool) error {
	exe, err := os.Executable()
	if err != nil || strings.Contains(exe, os.TempDir()) { // "go run" o pruebas: no registrar un .exe temporal
		return err
	}
	old := exec.Command("reg", "delete", `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`, "/v", "OrbeDeDalaran", "/f")
	hideWindow(old)
	old.Run() // no existir también está bien
	lnk := filepath.Join(os.Getenv("APPDATA"), `Microsoft\Windows\Start Menu\Programs\Startup\Orbe de Dalaran.lnk`)
	if !on {
		if err := os.Remove(lnk); err != nil && !os.IsNotExist(err) {
			return err
		}
		return nil
	}
	// Se rehace en cada arranque: si el addon cambió de carpeta, el acceso apunta al .exe nuevo.
	ps := exec.Command("powershell", "-NoProfile", "-NonInteractive", "-Command",
		`$s=(New-Object -ComObject WScript.Shell).CreateShortcut($env:ORBE_LNK);`+
			`$s.TargetPath=$env:ORBE_EXE;$s.WorkingDirectory=$env:ORBE_DIR;$s.Save()`)
	ps.Env = append(os.Environ(), "ORBE_LNK="+lnk, "ORBE_EXE="+exe, "ORBE_DIR="+filepath.Dir(exe)) // rutas por entorno: sin líos de comillas
	hideWindow(ps)
	if out, err := ps.CombinedOutput(); err != nil {
		return fmt.Errorf("%v: %s", err, strings.TrimSpace(string(out)))
	}
	return nil
}

//go:build windows

package main

import (
	"os/exec"
	"strconv"
	"syscall"
)

// hideWindow: los procesos que prende el orbe (Ollama, Piper) no abren consola.
func hideWindow(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: 0x08000000} // CREATE_NO_WINDOW
}

// killTree cierra el proceso y sus hijos: "ollama serve" deja vivo su "ollama
// runner" (el modelo en RAM, ~2 GB) si solo se cierra el padre.
func killTree(p *exec.Cmd) {
	k := exec.Command("taskkill", "/T", "/F", "/PID", strconv.Itoa(p.Process.Pid))
	hideWindow(k)
	if k.Run() != nil {
		p.Process.Kill()
	}
}

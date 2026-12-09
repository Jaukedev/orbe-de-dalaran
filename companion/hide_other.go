//go:build !windows

package main

import "os/exec"

func hideWindow(*exec.Cmd) {}

func killTree(p *exec.Cmd) { p.Process.Kill() }

func setAutostart(bool) error { return nil }

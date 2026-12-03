//go:build !windows

package main

func startTray(string, func()) func() { return func() {} }
func traySetTip(string)               {}
func trayNotify(string, string)       {}
func attachConsole()                  {}

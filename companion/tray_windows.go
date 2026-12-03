//go:build windows

package main

// El ícono del orbe en la bandeja de Windows (junto al reloj), sin ventana de
// consola: el programa se compila con -H=windowsgui. Clic derecho: menú; doble
// clic: el registro. Solo llamadas de Windows (user32/shell32), sin dependencias.

import (
	"bytes"
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"runtime"
	"sync"
	"syscall"
	"unsafe"
)

var (
	user32  = syscall.NewLazyDLL("user32.dll")
	shell32 = syscall.NewLazyDLL("shell32.dll")
	kernel  = syscall.NewLazyDLL("kernel32.dll")

	pRegisterClassEx   = user32.NewProc("RegisterClassExW")
	pCreateWindowEx    = user32.NewProc("CreateWindowExW")
	pDefWindowProc     = user32.NewProc("DefWindowProcW")
	pGetMessage        = user32.NewProc("GetMessageW")
	pTranslateMessage  = user32.NewProc("TranslateMessage")
	pDispatchMessage   = user32.NewProc("DispatchMessageW")
	pPostMessage       = user32.NewProc("PostMessageW")
	pPostQuitMessage   = user32.NewProc("PostQuitMessage")
	pDestroyWindow     = user32.NewProc("DestroyWindow")
	pCreatePopupMenu   = user32.NewProc("CreatePopupMenu")
	pAppendMenu        = user32.NewProc("AppendMenuW")
	pTrackPopupMenu    = user32.NewProc("TrackPopupMenu")
	pDestroyMenu       = user32.NewProc("DestroyMenu")
	pSetForeground     = user32.NewProc("SetForegroundWindow")
	pGetCursorPos      = user32.NewProc("GetCursorPos")
	pRegisterWindowMsg = user32.NewProc("RegisterWindowMessageW")
	pCreateIconFromRes = user32.NewProc("CreateIconFromResourceEx")
	pLoadIcon          = user32.NewProc("LoadIconW")
	pShellNotifyIcon   = shell32.NewProc("Shell_NotifyIconW")
	pShellExecute      = shell32.NewProc("ShellExecuteW")
	pGetModuleHandle   = kernel.NewProc("GetModuleHandleW")
	pAttachConsole     = kernel.NewProc("AttachConsole")
)

const (
	wmDestroy    = 0x0002
	wmClose      = 0x0010
	wmCommand    = 0x0111
	wmLButtonDbl = 0x0203
	wmRButtonUp  = 0x0205
	wmTray       = 0x8001 // WM_APP + 1
	nimAdd       = 0
	nimModify    = 1
	nimDelete    = 2
	nifMessage   = 1
	nifIcon      = 2
	nifTip       = 4
	nifInfo      = 0x10
	niifInfo     = 1
	mfString     = 0
	mfGrayed     = 1
	mfSeparator  = 0x800
	tpmReturnCmd = 0x100
	tpmRightBtn  = 0x2
	cmdLog       = 1
	cmdFolder    = 2
	cmdQuit      = 3
)

type wndClassEx struct {
	Size, Style                        uint32
	WndProc                            uintptr
	ClsExtra, WndExtra                 int32
	Instance, Icon, Cursor, Background uintptr
	MenuName, ClassName                *uint16
	IconSm                             uintptr
}

type msg struct {
	Hwnd           uintptr
	Message        uint32
	WParam, LParam uintptr
	Time           uint32
	X, Y           int32
	Private        uint32
}

type notifyIconData struct {
	Size             uint32
	Wnd              uintptr
	ID, Flags        uint32
	CallbackMessage  uint32
	Icon             uintptr
	Tip              [128]uint16
	State, StateMask uint32
	Info             [256]uint16
	Version          uint32
	InfoTitle        [64]uint16
	InfoFlags        uint32
	Guid             [16]byte
	BalloonIcon      uintptr
}

var tray struct {
	sync.Mutex
	hwnd    uintptr
	nid     notifyIconData
	created uint32 // "TaskbarCreated": el explorador se reinició, hay que volver a poner el ícono
	quit    func()
	tip     string
}

func u16(s string) *uint16 { p, _ := syscall.UTF16PtrFromString(s); return p }

func setTipField(s string) {
	t, _ := syscall.UTF16FromString(s)
	if len(t) > len(tray.nid.Tip) {
		t = append(t[:len(tray.nid.Tip)-1], 0)
	}
	tray.nid.Tip = [128]uint16{}
	copy(tray.nid.Tip[:], t)
}

// traySetTip cambia el texto al pasar el mouse ("escuchando", "pensando…").
func traySetTip(s string) {
	tray.Lock()
	defer tray.Unlock()
	tray.tip = s
	if tray.hwnd == 0 {
		return
	}
	setTipField(s)
	pShellNotifyIcon.Call(nimModify, uintptr(unsafe.Pointer(&tray.nid)))
}

// trayNotify muestra un aviso de Windows desde el ícono (fuera del juego).
func trayNotify(title, msg string) {
	tray.Lock()
	defer tray.Unlock()
	if tray.hwnd == 0 {
		return
	}
	n := tray.nid
	n.Flags |= nifInfo
	n.InfoFlags = niifInfo
	t, _ := syscall.UTF16FromString(title)
	m, _ := syscall.UTF16FromString(msg)
	copy(n.InfoTitle[:len(n.InfoTitle)-1], t)
	copy(n.Info[:len(n.Info)-1], m)
	pShellNotifyIcon.Call(nimModify, uintptr(unsafe.Pointer(&n)))
}

func open(file, args string) {
	var a uintptr
	if args != "" {
		a = uintptr(unsafe.Pointer(u16(args)))
	}
	pShellExecute.Call(0, uintptr(unsafe.Pointer(u16("open"))), uintptr(unsafe.Pointer(u16(file))), a, 0, 1)
}

func showMenu(hwnd uintptr) {
	m, _, _ := pCreatePopupMenu.Call()
	add := func(flags, id uintptr, text string) {
		var t uintptr
		if text != "" {
			t = uintptr(unsafe.Pointer(u16(text)))
		}
		pAppendMenu.Call(m, flags, id, t)
	}
	tray.Lock()
	tip := tray.tip
	tray.Unlock()
	add(mfString|mfGrayed, 0, tip)
	add(mfSeparator, 0, "")
	add(mfString, cmdLog, "Ver qué hizo (registro)")
	add(mfString, cmdFolder, "Abrir la carpeta del programa")
	add(mfSeparator, 0, "")
	add(mfString, cmdQuit, "Cerrar el orbe")
	var pt struct{ X, Y int32 }
	pGetCursorPos.Call(uintptr(unsafe.Pointer(&pt)))
	pSetForeground.Call(hwnd) // sin esto el menú no se cierra al hacer clic afuera
	cmd, _, _ := pTrackPopupMenu.Call(m, tpmReturnCmd|tpmRightBtn, uintptr(pt.X), uintptr(pt.Y), 0, hwnd, 0)
	pDestroyMenu.Call(m)
	switch cmd {
	case cmdLog:
		open("notepad.exe", filepath.Join(exeDir(), "orbe.log"))
	case cmdFolder:
		open(exeDir(), "")
	case cmdQuit:
		if tray.quit != nil {
			tray.quit()
		}
	}
}

func wndProc(hwnd, m, wp, lp uintptr) uintptr {
	switch uint32(m) {
	case wmTray:
		switch uint32(lp) & 0xffff {
		case wmRButtonUp:
			showMenu(hwnd)
		case wmLButtonDbl:
			open("notepad.exe", filepath.Join(exeDir(), "orbe.log"))
		}
		return 0
	case wmClose:
		pDestroyWindow.Call(hwnd)
		return 0
	case wmDestroy:
		pShellNotifyIcon.Call(nimDelete, uintptr(unsafe.Pointer(&tray.nid)))
		pPostQuitMessage.Call(0)
		return 0
	}
	if tray.created != 0 && uint32(m) == tray.created {
		pShellNotifyIcon.Call(nimAdd, uintptr(unsafe.Pointer(&tray.nid)))
		return 0
	}
	r, _, _ := pDefWindowProc.Call(hwnd, m, wp, lp)
	return r
}

// orbIcon: el orbe del addon (Media/Orb.tga, 64x64 BGRA) a 32x32, como ícono de Windows.
func orbIcon(tga string) uintptr {
	if img := readTGA(tga); img != nil {
		var buf bytes.Buffer
		if png.Encode(&buf, halve(img)) == nil {
			b := buf.Bytes()
			h, _, _ := pCreateIconFromRes.Call(uintptr(unsafe.Pointer(&b[0])), uintptr(len(b)), 1, 0x00030000, 32, 32, 0)
			if h != 0 {
				return h
			}
		}
	}
	h, _, _ := pLoadIcon.Call(0, 32512) // IDI_APPLICATION
	return h
}

// readTGA lee un TGA sin comprimir de 32 bits (como los que escribe cmd/texgen).
func readTGA(path string) *image.NRGBA {
	d, err := os.ReadFile(path)
	if err != nil || len(d) < 18 || d[2] != 2 || d[16] != 32 {
		return nil
	}
	w, h := int(d[12])|int(d[13])<<8, int(d[14])|int(d[15])<<8
	px := d[18+int(d[0]):]
	if len(px) < w*h*4 {
		return nil
	}
	topDown := d[17]&0x20 != 0
	img := image.NewNRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		row := y
		if !topDown {
			row = h - 1 - y
		}
		for x := 0; x < w; x++ {
			i := (row*w + x) * 4
			img.SetNRGBA(x, y, color.NRGBA{px[i+2], px[i+1], px[i], px[i+3]})
		}
	}
	return img
}

// halve: mitad de tamaño promediando cada 2x2 (pesando por la transparencia).
func halve(src *image.NRGBA) *image.NRGBA {
	b := src.Bounds()
	dst := image.NewNRGBA(image.Rect(0, 0, b.Dx()/2, b.Dy()/2))
	for y := 0; y < b.Dy()/2; y++ {
		for x := 0; x < b.Dx()/2; x++ {
			var r, g, bl, a uint32
			for _, o := range [4][2]int{{0, 0}, {1, 0}, {0, 1}, {1, 1}} {
				c := src.NRGBAAt(2*x+o[0], 2*y+o[1])
				r += uint32(c.R) * uint32(c.A)
				g += uint32(c.G) * uint32(c.A)
				bl += uint32(c.B) * uint32(c.A)
				a += uint32(c.A)
			}
			if a > 0 {
				dst.SetNRGBA(x, y, color.NRGBA{uint8(r / a), uint8(g / a), uint8(bl / a), uint8(a / 4)})
			}
		}
	}
	return dst
}

// startTray pone el ícono y devuelve con qué sacarlo. quit: lo que hace "Cerrar el orbe".
func startTray(iconPath string, quit func()) (stop func()) {
	ready := make(chan bool)
	go func() {
		runtime.LockOSThread() // la ventana y sus mensajes viven en este hilo
		inst, _, _ := pGetModuleHandle.Call(0)
		cls := u16("OrbeDeDalaranTray")
		wc := wndClassEx{WndProc: syscall.NewCallback(wndProc), Instance: inst, ClassName: cls}
		wc.Size = uint32(unsafe.Sizeof(wc))
		pRegisterClassEx.Call(uintptr(unsafe.Pointer(&wc)))
		hwnd, _, _ := pCreateWindowEx.Call(0, uintptr(unsafe.Pointer(cls)), uintptr(unsafe.Pointer(u16("Orbe de Dalaran"))),
			0, 0, 0, 0, 0, 0, 0, inst, 0)
		if hwnd == 0 {
			ready <- false
			return
		}
		created, _, _ := pRegisterWindowMsg.Call(uintptr(unsafe.Pointer(u16("TaskbarCreated"))))
		tray.Lock()
		tray.hwnd, tray.quit, tray.created = hwnd, quit, uint32(created)
		tray.nid = notifyIconData{Wnd: hwnd, ID: 1, Flags: nifMessage | nifIcon | nifTip, CallbackMessage: wmTray, Icon: orbIcon(iconPath)}
		tray.nid.Size = uint32(unsafe.Sizeof(tray.nid))
		if tray.tip == "" {
			tray.tip = "Orbe de Dalaran: escuchando"
		}
		setTipField(tray.tip)
		r, _, _ := pShellNotifyIcon.Call(nimAdd, uintptr(unsafe.Pointer(&tray.nid)))
		tray.Unlock()
		ready <- r != 0
		var m msg
		for {
			r, _, _ := pGetMessage.Call(uintptr(unsafe.Pointer(&m)), 0, 0, 0)
			if int32(r) <= 0 {
				return
			}
			pTranslateMessage.Call(uintptr(unsafe.Pointer(&m)))
			pDispatchMessage.Call(uintptr(unsafe.Pointer(&m)))
		}
	}()
	if !<-ready {
		say("no pude poner el ícono en la bandeja (el orbe sigue funcionando)")
	}
	return func() {
		if tray.hwnd != 0 {
			pPostMessage.Call(tray.hwnd, wmClose, 0, 0)
		}
	}
}

// attachConsole: compilado sin consola, "orbe.exe preguntar …" desde una terminal
// igual muestra su salida en esa terminal.
func attachConsole() {
	if r, _, _ := pAttachConsole.Call(^uintptr(0)); r == 0 { // ATTACH_PARENT_PROCESS
		return
	}
	if f, err := os.OpenFile("CONOUT$", os.O_WRONLY, 0); err == nil {
		os.Stdout, os.Stderr = f, f
	}
}

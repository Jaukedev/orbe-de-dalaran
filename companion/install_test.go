package main

import (
	"archive/zip"
	"bytes"
	"os"
	"path/filepath"
	"testing"
)

func zipOf(t *testing.T, files map[string]string) []byte {
	var buf bytes.Buffer
	w := zip.NewWriter(&buf)
	for name, body := range files {
		f, err := w.Create(name)
		if err != nil {
			t.Fatal(err)
		}
		f.Write([]byte(body))
	}
	w.Close()
	return buf.Bytes()
}

func TestExtractAddon(t *testing.T) {
	dir := t.TempDir()
	n, err := extractAddon(zipOf(t, map[string]string{
		"AsedioArcano/AsedioArcano.toc": "## Title: x",
		"AsedioArcano/Media/Icon.tga":   "img",
		"Otro/malo.lua":                 "no",
	}), "AsedioArcano", dir)
	if err != nil || n != 2 {
		t.Fatalf("n=%d err=%v", n, err)
	}
	if b, _ := os.ReadFile(filepath.Join(dir, "AsedioArcano", "Media", "Icon.tga")); string(b) != "img" {
		t.Error("no escribió el ícono")
	}
	if _, err := os.Stat(filepath.Join(dir, "Otro")); err == nil {
		t.Error("escribió una carpeta que no es del juego")
	}
	if _, err := extractAddon(zipOf(t, map[string]string{"AsedioArcano/../../fuera.lua": "x"}), "AsedioArcano", dir); err == nil {
		t.Error("dejó salir de la carpeta")
	}
	if _, err := extractAddon(zipOf(t, map[string]string{"Otro/a.lua": "x"}), "AsedioArcano", dir); err == nil {
		t.Error("un zip sin la carpeta no es error")
	}
}

func TestTagOf(t *testing.T) {
	for in, want := range map[string]string{
		"https://github.com/a/b/releases/tag/v1.5.0": "v1.5.0",
		"https://github.com/a/b/releases":            "",
		"https://github.com/a/b/releases/tag/../x":   "",
		"https://github.com/a/b/releases/tag/v1?x=1": "",
	} {
		if got := tagOf(in); got != want {
			t.Errorf("%s: %q, quería %q", in, got, want)
		}
	}
}

// El zip trae Data\Key.lua vacío (para que el juego cargue sin errores antes de abrir
// orbe.exe): Setup tiene que reemplazarlo por una clave real.
func TestSetupReplacesShippedKey(t *testing.T) {
	wow := t.TempDir()
	data := filepath.Join(wow, "Interface", "AddOns", "OrbeDeDalaran", "Data")
	os.MkdirAll(data, 0o755)
	shipped, err := os.ReadFile(filepath.Join("..", "addon", "OrbeDeDalaran", "Data", "Key.lua"))
	if err != nil {
		t.Fatal(err)
	}
	os.WriteFile(filepath.Join(data, "Key.lua"), shipped, 0o644)
	need, err := NewBridge(wow).Setup()
	if err != nil || need == "" { // pide recargar o reiniciar el juego
		t.Fatalf("need=%q err=%v", need, err)
	}
	if b, _ := os.ReadFile(filepath.Join(data, "Key.lua")); !keyLine.Match(b) {
		t.Errorf("no quedó una clave: %s", b)
	}
}

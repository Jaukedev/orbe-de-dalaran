package main

// Primeros pasos: "Instalar" en Ajustes baja la última versión de un juego de la Sala
// de Juegos desde su release de GitHub y la deja en Interface\AddOns. Solo estos repos
// y solo la carpeta del addon que corresponde: nada más del zip se escribe.

import (
	"archive/zip"
	"bytes"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"
)

var games = map[string]struct{ repo, folder string }{
	"asedio":  {"Jaukedev/asedio-arcano", "AsedioArcano"},
	"criptas": {"Jaukedev/criptas-de-karazhan", "CriptasDeKarazhan"},
}

const maxZip = 64 << 20

func installGame(cfg *Config, id string) string {
	g, ok := games[id]
	if !ok {
		return "No conozco ese juego."
	}
	// La API de GitHub corta a las 60 consultas por hora sin cuenta; la página
	// releases/latest no: redirige a .../tag/vX.Y.Z, y el zip se llama <Carpeta>-X.Y.Z.zip.
	page := "https://github.com/" + g.repo + "/releases/latest"
	c := http.Client{Timeout: 60 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	r, err := c.Get(page)
	if err != nil {
		return "No pude hablar con GitHub: " + err.Error()
	}
	r.Body.Close()
	tag := tagOf(r.Header.Get("Location"))
	if tag == "" {
		return "GitHub no dijo cuál es la última versión (" + r.Status + ")."
	}
	url := "https://github.com/" + g.repo + "/releases/download/" + tag + "/" + g.folder + "-" + strings.TrimPrefix(tag, "v") + ".zip"
	c.CheckRedirect = nil // la descarga sí redirige (a objects.githubusercontent.com)
	r, err = c.Get(url)
	if err != nil {
		return "No pude bajar el juego: " + err.Error()
	}
	data, err := io.ReadAll(io.LimitReader(r.Body, maxZip+1))
	r.Body.Close()
	if r.StatusCode != http.StatusOK {
		return "No encontré el zip de " + tag + " (" + r.Status + ")."
	}
	if err != nil || len(data) > maxZip {
		return "No pude bajar el juego (¿muy grande o se cortó?)."
	}
	n, err := extractAddon(data, g.folder, filepath.Join(cfg.WowDir, "Interface", "AddOns"))
	if err != nil {
		return "No pude instalarlo: " + err.Error()
	}
	say("instalé %s %s (%d archivos)", g.folder, tag, n)
	return fmt.Sprintf("Listo: instalé %s %s. Escribe /reload para jugarlo.", g.folder, tag)
}

// extractAddon escribe solo las entradas "<folder>/..." del zip dentro de addons/<folder>.
func extractAddon(data []byte, folder, addons string) (int, error) {
	zr, err := zip.NewReader(bytes.NewReader(data), int64(len(data)))
	if err != nil {
		return 0, err
	}
	root := filepath.Join(addons, folder)
	n := 0
	for _, f := range zr.File {
		name := strings.ReplaceAll(f.Name, `\`, "/")
		if !strings.HasPrefix(name, folder+"/") || f.FileInfo().IsDir() {
			continue
		}
		dst := filepath.Join(addons, filepath.FromSlash(name))
		if rel, err := filepath.Rel(root, dst); err != nil || strings.HasPrefix(rel, "..") {
			return n, fmt.Errorf("ruta peligrosa en el zip: %s", f.Name)
		}
		if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
			return n, err
		}
		src, err := f.Open()
		if err != nil {
			return n, err
		}
		out, err := os.Create(dst)
		if err == nil {
			_, err = io.Copy(out, io.LimitReader(src, maxZip))
			if cerr := out.Close(); err == nil {
				err = cerr
			}
		}
		src.Close()
		if err != nil {
			return n, err
		}
		n++
	}
	if n == 0 {
		return 0, fmt.Errorf("el zip no trae la carpeta %s", folder)
	}
	return n, nil
}

// tagOf saca "v1.5.0" de ".../releases/tag/v1.5.0"; solo letras, números, punto y guion.
func tagOf(location string) string {
	_, tag, ok := strings.Cut(location, "/releases/tag/")
	if !ok || tag == "" || len(tag) > 40 {
		return ""
	}
	for _, c := range tag {
		if !(c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '.' || c == '-' || c == '_') {
			return ""
		}
	}
	return tag
}

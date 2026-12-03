package main

// El lado del PC del puente (Bridge.lua tiene el del juego). Solo patrones que
// Blizzard tolera hace años: leer un registro que escribe el juego (como Warcraft
// Logs) y escribir un archivo del addon que el juego lee al recargar (como
// WeakAuras Companion). Nada en vivo: la respuesta se ve tras /reload.
//   * Data\Key.lua: la clave que acompaña cada línea del addon en el registro.
//   * Data\Inbox.lua: las últimas respuestas; el juego las lee al recargar.
//   * Logs\WoWChatLog.txt: se lee lo nuevo cada cuarto de segundo.

import (
	"bytes"
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const keptReplies = 20

type Bridge struct {
	addons, addonDir, logPath string
	key                       string
	replies                   [][3]string // id, texto, acciones
	offset                    int64
	asks                      map[string]*Ask
}

type Ask struct {
	ID, Question string
	Ctx          []string
	Cfg          map[string]string // un cambio de ajustes ("cfg"), en vez de una pregunta
}

func NewBridge(wowDir string) *Bridge {
	addons := filepath.Join(wowDir, "Interface", "AddOns")
	return &Bridge{addons: addons, addonDir: filepath.Join(addons, "OrbeDeDalaran"),
		logPath: filepath.Join(wowDir, "Logs", "WoWChatLog.txt"), asks: map[string]*Ask{}}
}

var keyLine = regexp.MustCompile(`OrbeDeDalaranKey = "([0-9a-f]{32})"`)

// Setup crea la clave si falta y borra lo que dejó la versión anterior del puente
// (las ranuras OrbeInbox y las señales .wav). Devuelve qué hace falta en el juego
// después: "" nada o "reload".
func (b *Bridge) Setup() (string, error) {
	need := ""
	keyPath := filepath.Join(b.addonDir, "Data", "Key.lua")
	if data, err := os.ReadFile(keyPath); err == nil {
		if m := keyLine.FindSubmatch(data); m != nil {
			b.key = string(m[1])
		}
	}
	if b.key == "" {
		raw := make([]byte, 16)
		if _, err := rand.Read(raw); err != nil {
			return "", err
		}
		b.key = hex.EncodeToString(raw)
		os.MkdirAll(filepath.Dir(keyPath), 0o755)
		body := "-- Creado por orbe.exe. Clave secreta del puente: no la compartas.\nOrbeDeDalaranKey = \"" + b.key + "\"\n"
		if err := writeAtomic(keyPath, []byte(body)); err != nil {
			return "", err
		}
		need = "reload"
	}
	b.removeOldBridge()
	return need, nil
}

// removeOldBridge borra las ranuras OrbeInbox01..60 y Signal\ de la 1.0.0, solo si
// son nuestras (la ranura lleva la nota que les ponía orbe.exe).
func (b *Bridge) removeOldBridge() {
	for n := 1; n <= 60; n++ {
		dir := filepath.Join(b.addons, fmt.Sprintf("OrbeInbox%02d", n))
		toc, err := os.ReadFile(filepath.Join(dir, filepath.Base(dir)+".toc"))
		if err == nil && bytes.Contains(toc, []byte("Respuestas del programa Orbe")) {
			os.RemoveAll(dir)
		}
	}
	sig := filepath.Join(b.addonDir, "Signal")
	if _, err := os.Stat(filepath.Join(sig, "valid.wav")); err == nil {
		os.RemoveAll(sig)
	}
}

// Las líneas del registro: "12/1 21:03:04.123  ORBE <clave> <qué> <resto>"
func (b *Bridge) linePattern() *regexp.Regexp {
	return regexp.MustCompile(`^\d+/\d+ [\d:.]+\s+ORBE ` + b.key + ` (\w+) (.*)$`)
}

// CatchUp lee el registro desde el principio al abrir el programa y devuelve las
// preguntas de los últimos maxAge segundos, que quedaron sin respuesta. El id de
// cada pregunta es la hora Unix en que se hizo (Bridge.lua).
func (b *Bridge) CatchUp(pat *regexp.Regexp, now time.Time, maxAge time.Duration) ([]*Ask, error) {
	b.offset = 0
	asks, err := b.Poll(pat)
	if err != nil {
		return nil, err
	}
	var recent []*Ask
	for _, a := range asks {
		if id, err := strconv.ParseInt(a.ID, 10, 64); err == nil && now.Sub(time.Unix(id, 0)) <= maxAge {
			recent = append(recent, a)
		}
	}
	b.asks = map[string]*Ask{} // las que quedaron a medias son viejas
	return recent, nil
}

// Poll lee las líneas nuevas completas y devuelve las preguntas listas (con su
// contexto completo).
func (b *Bridge) Poll(pat *regexp.Regexp) (ready []*Ask, err error) {
	st, err := os.Stat(b.logPath)
	if err != nil {
		return nil, nil // todavía no hay registro: el juego no ha escrito nada
	}
	if st.Size() < b.offset {
		b.offset = 0 // el archivo se recortó
	}
	if st.Size() == b.offset {
		return nil, nil
	}
	f, err := os.Open(b.logPath)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	buf := make([]byte, st.Size()-b.offset)
	n, _ := f.ReadAt(buf, b.offset)
	buf = buf[:n]
	end := bytes.LastIndexByte(buf, '\n') + 1
	b.offset += int64(end)
	for _, raw := range strings.Split(string(buf[:end]), "\n") {
		line := strings.TrimRight(raw, "\r")
		m := pat.FindStringSubmatch(line)
		if m == nil {
			continue
		}
		what, rest := m[1], m[2]
		switch what {
		case "cfg": // "<id> agent=claude model=sonnet"
			id, kvs, _ := strings.Cut(rest, " ")
			a := &Ask{ID: id, Cfg: map[string]string{}}
			for _, f := range strings.Fields(kvs) {
				if k, v, ok := strings.Cut(f, "="); ok {
					a.Cfg[k] = v
				}
			}
			ready = append(ready, a)
		case "ask": // "<id> <pregunta>"
			id, q, _ := strings.Cut(rest, " ")
			b.asks[id] = &Ask{ID: id, Question: q}
		case "ctx": // "<id> <línea>"
			id, l, _ := strings.Cut(rest, " ")
			a := b.asks[id]
			if a == nil {
				continue
			}
			if l == "fin" {
				ready = append(ready, a)
				delete(b.asks, id)
			} else {
				a.Ctx = append(a.Ctx, l)
			}
		}
	}
	return ready, nil
}

// Deliver guarda la respuesta en Data\Inbox.lua (con las últimas anteriores: el
// juego toma las que esperaba al recargar) y avisa desde la bandeja.
func (b *Bridge) Deliver(id, text, actions string) error {
	b.replies = append(b.replies, [3]string{id, text, actions})
	if len(b.replies) > keptReplies {
		b.replies = b.replies[len(b.replies)-keptReplies:]
	}
	var body strings.Builder
	body.WriteString("-- Escrito por orbe.exe: las últimas respuestas. El juego las lee al recargar (/reload).\nOrbeDeDalaran_Inbox = {\n")
	for _, r := range b.replies {
		fmt.Fprintf(&body, "\t{ id = %q, text = %s, actions = %q },\n", r[0], luaLongString(r[1]), r[2])
	}
	body.WriteString("}\n")
	os.MkdirAll(filepath.Join(b.addonDir, "Data"), 0o755)
	if err := writeAtomic(filepath.Join(b.addonDir, "Data", "Inbox.lua"), []byte(body.String())); err != nil {
		return err
	}
	trayNotify("Respuesta lista", "En el juego pulsa «Recargar» en el orbe o escribe /reload.")
	return nil
}

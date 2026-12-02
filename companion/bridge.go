package main

// El lado del PC del puente (Bridge.lua tiene el del juego):
//   * Data\Key.lua: la clave que acompaña cada línea del addon en el registro.
//   * OrbeInbox01..60: las ranuras donde se escriben las respuestas.
//   * Signal\0001..0300.wav: vacías; una con sonido avisa al juego que hay respuesta.
//   * Logs\WoWChatLog.txt: se lee lo nuevo cada cuarto de segundo.

import (
	"bytes"
	"crypto/rand"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	inboxSlots = 60  // igual que SLOTS en Bridge.lua
	signals    = 300 // igual que SIGNALS en Bridge.lua
	keptReplies = 20
)

type Bridge struct {
	addons, addonDir, logPath string
	key                       string
	gen                       string
	watching                  int // la señal que vigila el juego, del saludo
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

// Setup crea lo que falte: clave, ranuras y señales. Devuelve qué hace falta en el
// juego después: "" nada, "reload" o "relaunch" (las señales nuevas solo se ven
// al abrir el juego de nuevo).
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
	for n := 1; n <= inboxSlots; n++ {
		dir := b.slotDir(n)
		toc := filepath.Join(dir, filepath.Base(dir)+".toc")
		if _, err := os.Stat(toc); err == nil {
			continue
		}
		os.MkdirAll(dir, 0o755)
		body := fmt.Sprintf("## Interface: 16001\n## Title: Orbe de Dalaran: ranura %02d\n"+
			"## Notes: Respuestas del programa Orbe. La escribe orbe.exe.\n## LoadOnDemand: 1\n"+
			"## Dependencies: OrbeDeDalaran\n## Group: OrbeDeDalaran\n\ndata.lua\n", n)
		if err := os.WriteFile(toc, []byte(body), 0o644); err != nil {
			return "", err
		}
		os.WriteFile(filepath.Join(dir, "data.lua"), []byte("-- vacía hasta que llegue una respuesta\n"), 0o644)
		need = "reload"
	}
	sig := filepath.Join(b.addonDir, "Signal")
	os.MkdirAll(sig, 0o755)
	want := map[string][]byte{"empty.wav": nil, "valid.wav": silentWav()}
	for n := 1; n <= signals; n++ {
		want[fmt.Sprintf("%04d.wav", n)] = nil
	}
	for name, data := range want {
		p := filepath.Join(sig, name)
		if _, err := os.Stat(p); err == nil {
			continue
		}
		if err := os.WriteFile(p, data, 0o644); err != nil {
			return "", err
		}
		need = "relaunch"
	}
	return need, nil
}

func (b *Bridge) slotDir(n int) string { return filepath.Join(b.addons, fmt.Sprintf("OrbeInbox%02d", n)) }

// silentWav: una décima de segundo de silencio, 8 kHz, 8 bits.
func silentWav() []byte {
	data := bytes.Repeat([]byte{0x80}, 800)
	var w bytes.Buffer
	w.WriteString("RIFF")
	binary.Write(&w, binary.LittleEndian, uint32(36+len(data)))
	w.WriteString("WAVEfmt ")
	for _, v := range []any{uint32(16), uint16(1), uint16(1), uint32(8000), uint32(8000), uint16(1), uint16(8)} {
		binary.Write(&w, binary.LittleEndian, v) // fmt: PCM, mono, 8 kHz, 8000 B/s, bloque 1, 8 bits
	}
	w.WriteString("data")
	binary.Write(&w, binary.LittleEndian, uint32(len(data)))
	w.Write(data)
	return w.Bytes()
}

func (b *Bridge) signalPath(n int) string {
	return filepath.Join(b.addonDir, "Signal", fmt.Sprintf("%04d.wav", n))
}

func (b *Bridge) setSignal(n int, raised bool) error {
	var data []byte
	if raised {
		data = silentWav()
	}
	return writeAtomic(b.signalPath(n), data)
}

// Las líneas del registro: "12/1 21:03:04.123  ORBE <clave> <qué> <resto>"
func (b *Bridge) linePattern() *regexp.Regexp {
	return regexp.MustCompile(`^\d+/\d+ [\d:.]+\s+ORBE ` + b.key + ` (\w+) (.*)$`)
}

// CatchUp lee el registro desde el principio al abrir el programa: toma el último
// saludo del juego (si el juego se abrió antes que el programa) y devuelve las
// preguntas de los últimos maxAge segundos, que quedaron sin respuesta. El id de
// cada pregunta es la hora Unix en que se hizo (Bridge.lua).
func (b *Bridge) CatchUp(pat *regexp.Regexp, now time.Time, maxAge time.Duration) ([]*Ask, error) {
	b.offset = 0
	asks, _, err := b.Poll(pat)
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
// contexto completo) y si llegó un saludo nuevo.
func (b *Bridge) Poll(pat *regexp.Regexp) (ready []*Ask, hello bool, err error) {
	st, err := os.Stat(b.logPath)
	if err != nil {
		return nil, false, nil // todavía no hay registro: el juego no ha escrito nada
	}
	if st.Size() < b.offset {
		b.offset = 0 // el archivo se recortó
	}
	if st.Size() == b.offset {
		return nil, false, nil
	}
	f, err := os.Open(b.logPath)
	if err != nil {
		return nil, false, err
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
		case "hello": // "<gen> <señal>"
			var g string
			var s int
			fmt.Sscanf(rest, "%s %d", &g, &s)
			b.gen, b.watching, hello = g, s, true
			b.replies = nil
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
	return ready, hello, nil
}

// Deliver escribe la respuesta en todas las ranuras y levanta la señal.
// Todas, porque desde aquí no se sabe cuál cargó ya el juego; una cargada no se
// vuelve a leer hasta /reload, así que reescribirla no molesta.
func (b *Bridge) Deliver(id, text, actions string) error {
	if b.gen == "" {
		return fmt.Errorf("el juego no ha saludado todavía: haz /reload")
	}
	b.replies = append(b.replies, [3]string{id, text, actions})
	if len(b.replies) > keptReplies {
		b.replies = b.replies[len(b.replies)-keptReplies:]
	}
	var body strings.Builder
	body.WriteString("-- Escrito por orbe.exe\n")
	for _, r := range b.replies {
		fmt.Fprintf(&body, "OrbeDeDalaran_Reply(%q, %q, %s, %q)\n", b.gen, r[0], luaLongString(r[1]), r[2])
	}
	for n := 1; n <= inboxSlots; n++ {
		if err := writeAtomic(filepath.Join(b.slotDir(n), "data.lua"), []byte(body.String())); err != nil {
			return err
		}
	}
	if b.watching > 0 {
		// bajar las siguientes, por si quedó alguna levantada de antes, y levantar la vigilada
		for k, n := 1, b.watching%signals+1; k <= 5; k, n = k+1, n%signals+1 {
			b.setSignal(n, false)
		}
		if err := b.setSignal(b.watching, true); err != nil {
			return err
		}
		b.watching = b.watching%signals + 1
	}
	return nil
}

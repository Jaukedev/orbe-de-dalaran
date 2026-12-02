package main

// "orbe index": el índice de búsqueda por nombre que usa el addon (Search.lua).
// Una línea por cosa: "<tipo>\t<id>\t<nombre a mostrar>\t<normalizado>|<otro>".

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"unicode"
)

var accentMap = map[rune]string{
	'á': "a", 'é': "e", 'í': "i", 'ó': "o", 'ú': "u", 'ü': "u", 'ñ': "n",
	'Á': "a", 'É': "e", 'Í': "i", 'Ó': "o", 'Ú': "u", 'Ü': "u", 'Ñ': "n",
	'à': "a", 'è': "e", 'ì': "i", 'ò': "o", 'ù': "u",
	'â': "a", 'ê': "e", 'î': "i", 'ô': "o", 'û': "u",
	'ä': "a", 'ë': "e", 'ï': "i", 'ö': "o", 'ç': "c",
	'¿': " ", '¡': " ", '’': "",
}

// normalize debe dar lo mismo que Normalize() en addon/OrbeDeDalaran/Search.lua:
// tildes fuera, minúsculas, sin apóstrofos, todo lo que no sea a-z0-9 a un espacio.
func normalize(s string) string {
	var b strings.Builder
	for _, r := range s {
		if r < 128 {
			b.WriteRune(r)
		} else if v, ok := accentMap[r]; ok {
			b.WriteString(v)
		} else {
			b.WriteByte(' ')
		}
	}
	s = strings.ToLower(b.String())
	s = strings.ReplaceAll(s, "'", "")
	b.Reset()
	space := false
	for _, r := range s {
		if (r >= 'a' && r <= 'z') || unicode.IsDigit(r) {
			if space && b.Len() > 0 {
				b.WriteByte(' ')
			}
			space = false
			b.WriteRune(r)
		} else {
			space = true
		}
	}
	return b.String()
}

func clean(s string) string { // sin tabuladores ni saltos de línea para el índice
	return strings.NewReplacer("\t", " ", "\n", " ", "\r", " ").Replace(s)
}

type indexEntry struct {
	kind string
	id   int
	en   string
}

func buildIndex(db *DB) string {
	var entries []indexEntry
	for id, e := range db.Npcs {
		entries = append(entries, indexEntry{"n", id, e.Name})
	}
	for id, e := range db.Objects {
		entries = append(entries, indexEntry{"o", id, e.Name})
	}
	for id, q := range db.Quests {
		entries = append(entries, indexEntry{"q", id, q.Title})
	}
	for id, it := range db.Items {
		entries = append(entries, indexEntry{"i", id, it.Name})
	}
	sort.Slice(entries, func(i, j int) bool {
		if entries[i].kind != entries[j].kind {
			return entries[i].kind < entries[j].kind
		}
		return entries[i].id < entries[j].id
	})
	esKind := map[string]string{"n": "npc", "o": "object", "q": "quest", "i": "item"}
	var b strings.Builder
	b.WriteByte('\n')
	for _, e := range entries {
		es := db.Es[esKind[e.kind]][e.id]
		display := es
		if display == "" {
			display = e.en
		}
		if display == "" {
			continue
		}
		names := []string{}
		for _, n := range []string{es, e.en} {
			if nn := normalize(n); nn != "" && (len(names) == 0 || names[0] != nn) {
				names = append(names, nn)
			}
		}
		if len(names) == 0 {
			continue
		}
		fmt.Fprintf(&b, "%s\t%d\t%s\t%s\n", e.kind, e.id, clean(display), strings.Join(names, "|"))
	}
	return b.String()
}

// luaLongString envuelve el texto en un string largo de Lua que el texto no cierra.
func luaLongString(text string) string {
	level := 0
	for strings.Contains(text+"]", "]"+strings.Repeat("=", level)+"]") {
		level++
	}
	eq := strings.Repeat("=", level)
	return "[" + eq + "[\n" + text + "]" + eq + "]"
}

func writeIndex(db *DB, addonDir string) (int, error) {
	text := buildIndex(db)
	body := "-- Generado por orbe.exe (orbe index) desde Polestar_QuestDB y Polestar_esMX. No editar.\n" +
		"OrbeDeDalaran_Index = " + luaLongString(text) + "\n"
	dir := filepath.Join(addonDir, "Data")
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return 0, err
	}
	return strings.Count(text, "\n") - 1, writeAtomic(filepath.Join(dir, "Index.lua"), []byte(body))
}

// writeAtomic reemplaza el archivo entero, para que el juego nunca lea uno a medias.
func writeAtomic(path string, data []byte) error {
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return err
	}
	return os.Rename(tmp, path)
}

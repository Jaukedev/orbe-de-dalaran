package main

// Lee los datos que Polestar ya tiene instalados: Polestar_QuestDB (misiones,
// PNJ, objetos e ítems, generados por "forge data questdb") y los nombres en
// español de Polestar_esMX. Formato de los registros: Polestar/Quests/QuestDB.lua.

import (
	"bufio"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
)

type Spawn struct {
	Map  int
	Era  bool
	X, Y float64
}

type Entity struct { // PNJ u objeto
	ID     int
	Name   string // en inglés, como viene en la base
	Spawns []Spawn
}

type Objective struct {
	Kind  string // kill, item, object, event, talk
	ID    int
	Count int
}

type Quest struct {
	ID, Level, MinLevel int
	Title               string
	Faction             string // Alliance, Horde o ""
	Start, Finish       []int  // >0 PNJ, <0 objeto
	StartItem           []int  // ítems que empiezan la misión
	Pre                 []int  // basta haber hecho UNA de estas antes
	PreAll              []int  // hay que haber hecho TODAS estas antes
	Zone                int
	Objectives          []Objective
}

type Drop struct {
	ID     int
	Chance float64
}

type Item struct {
	ID       int
	Name     string
	Droppers []Drop
	Objects  []Drop
	Vendors  []int
}

type DB struct {
	Npcs    map[int]*Entity
	Objects map[int]*Entity
	Quests  map[int]*Quest
	Items   map[int]*Item
	Es      map[string]map[int]string // tipo (npc, quest, item, object, map) -> id -> nombre en español
}

var recordLine = regexp.MustCompile(`^(\d+)\t(.*)$`)
var chunkKind = regexp.MustCompile(`^R\("(\w+)"`)
var hexEsc = regexp.MustCompile(`%([0-9A-Fa-f]{2})`)

func unescape(s string) string {
	return hexEsc.ReplaceAllStringFunc(s, func(m string) string {
		v, _ := strconv.ParseUint(m[1:], 16, 8)
		return string(rune(v))
	})
}

// field: "'texto", "{1,2,3" (lista), número o vacío.
type field string

func (f field) str() string {
	if strings.HasPrefix(string(f), "'") {
		return unescape(string(f)[1:])
	}
	return ""
}

func (f field) num() float64 {
	v, _ := strconv.ParseFloat(string(f), 64)
	return v
}

func (f field) ints() []int { // un número o una lista
	s := strings.TrimPrefix(string(f), "{")
	if s == "" {
		return nil
	}
	var out []int
	for _, p := range strings.Split(s, ",") {
		if v, err := strconv.Atoi(p); err == nil {
			out = append(out, v)
		}
	}
	return out
}

func split(payload string) []field {
	parts := strings.Split(payload, ";")
	out := make([]field, len(parts))
	for i, p := range parts {
		out[i] = field(p)
	}
	return out
}

func at(fs []field, i int) field { // 1-based, como en QuestDB.lua
	if i-1 < len(fs) {
		return fs[i-1]
	}
	return ""
}

// eachRecord llama fn(id, payload) por cada registro "<id>\t<payload>" del archivo.
// Con kinds, también pasa el tipo del bloque R("<tipo>", ...) en el que está.
func eachRecord(path string, fn func(kind string, id int, payload string)) error {
	f, err := os.Open(path)
	if err != nil {
		return err
	}
	defer f.Close()
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 1<<20), 1<<24)
	kind := ""
	for sc.Scan() {
		line := sc.Text()
		if m := chunkKind.FindStringSubmatch(line); m != nil {
			kind = m[1]
			continue
		}
		if m := recordLine.FindStringSubmatch(line); m != nil {
			id, _ := strconv.Atoi(m[1])
			fn(kind, id, m[2])
		}
	}
	return sc.Err()
}

func parseEntity(id int, payload string) *Entity {
	fs := split(payload)
	e := &Entity{ID: id, Name: at(fs, 1).str()}
	// por mapa: uiMapID, marco (0 Era, 1 actual), cantidad, luego x, y, radio por grupo
	i := 2
	for i+2 <= len(fs) {
		m, frame, count := int(at(fs, i).num()), at(fs, i+1).num(), int(at(fs, i+2).num())
		j := i + 3
		for c := 0; c < count; c++ {
			e.Spawns = append(e.Spawns, Spawn{Map: m, Era: frame == 0, X: at(fs, j).num(), Y: at(fs, j+1).num()})
			j += 3
		}
		i = j
	}
	return e
}

var objectiveKinds = []string{"", "kill", "item", "object", "event", "talk"}

func parseQuest(id int, payload string) *Quest {
	fs := split(payload)
	q := &Quest{ID: id, Title: at(fs, 1).str(), Level: int(at(fs, 2).num()), MinLevel: int(at(fs, 3).num()),
		Start: at(fs, 7).ints(), Finish: at(fs, 8).ints(), StartItem: at(fs, 9).ints(), Zone: int(at(fs, 13).num()),
		Pre: at(fs, 10).ints(), PreAll: at(fs, 17).ints()}
	switch int(at(fs, 6).num()) {
	case 1:
		q.Faction = "Alliance"
	case 2:
		q.Faction = "Horde"
	}
	obj := at(fs, 12).ints()
	for i := 0; i+2 < len(obj); i += 3 {
		k := ""
		if obj[i] >= 1 && obj[i] < len(objectiveKinds) {
			k = objectiveKinds[obj[i]]
		}
		q.Objectives = append(q.Objectives, Objective{Kind: k, ID: obj[i+1], Count: obj[i+2]})
	}
	return q
}

func parseItem(id int, payload string) *Item {
	fs := split(payload)
	it := &Item{ID: id, Name: at(fs, 1).str()}
	n := int(at(fs, 2).num())
	for k := 1; k <= n; k++ {
		it.Droppers = append(it.Droppers, Drop{int(at(fs, 1+2*k).num()), at(fs, 2+2*k).num()})
	}
	i := 3 + 2*n
	no := int(at(fs, i).num())
	for k := 1; k <= no; k++ {
		it.Objects = append(it.Objects, Drop{int(at(fs, i+2*k-1).num()), at(fs, i+2*k).num()})
	}
	for j := i + 2*no + 1; j <= len(fs); j++ {
		if v := int(at(fs, j).num()); v > 0 {
			it.Vendors = append(it.Vendors, v)
		}
	}
	return it
}

// LoadDB lee los datos desde la carpeta AddOns del juego.
func LoadDB(addons string) (*DB, error) {
	db := &DB{Npcs: map[int]*Entity{}, Objects: map[int]*Entity{}, Quests: map[int]*Quest{}, Items: map[int]*Item{},
		Es: map[string]map[int]string{}}
	q := filepath.Join(addons, "Polestar_QuestDB")
	steps := []struct {
		file string
		fn   func(string, int, string)
	}{
		{"Npcs.lua", func(_ string, id int, p string) { db.Npcs[id] = parseEntity(id, p) }},
		{"Objects.lua", func(_ string, id int, p string) { db.Objects[id] = parseEntity(id, p) }},
		{"Quests.lua", func(_ string, id int, p string) { db.Quests[id] = parseQuest(id, p) }},
		{"Items.lua", func(_ string, id int, p string) { db.Items[id] = parseItem(id, p) }},
	}
	if _, err := os.Stat(q); err != nil {
		steps = nil // sin Polestar: base vacía, el Orbe responde con la IA y lo que ve el juego
	}
	for _, s := range steps {
		if err := eachRecord(filepath.Join(q, s.file), s.fn); err != nil {
			return nil, err
		}
	}
	for _, loc := range []string{"Polestar_esMX", "Polestar_esES"} {
		path := filepath.Join(addons, loc, "Names.lua")
		if _, err := os.Stat(path); err != nil {
			continue
		}
		err := eachRecord(path, func(kind string, id int, p string) {
			if db.Es[kind] == nil {
				db.Es[kind] = map[int]string{}
			}
			db.Es[kind][id] = unescape(p)
		})
		if err != nil {
			return nil, err
		}
		break
	}
	return db, nil
}

// forFaction: si una misión le sirve a ese bando ("Horde", "Alliance"; vacío = cualquiera).
func (q *Quest) forFaction(f string) bool { return q.Faction == "" || f == "" || q.Faction == f }

// Chain: la misión con todas las que hay que hacer antes, en orden (las previas
// primero). De las previas "basta una", elige la de tu bando. El juego se salta
// las que ya hiciste (Guide.lua), así que la guía empieza desde donde vas.
func (db *DB) Chain(id int, faction string) []int {
	var out []int
	seen := map[int]bool{}
	var walk func(id, depth int)
	walk = func(id, depth int) {
		q := db.Quests[id]
		if q == nil || seen[id] || depth > 25 {
			return
		}
		seen[id] = true
		for _, p := range q.PreAll {
			walk(p, depth+1)
		}
		for _, p := range q.Pre { // basta una: la primera de tu bando
			if pq := db.Quests[p]; pq != nil && pq.forFaction(faction) {
				walk(p, depth+1)
				break
			}
		}
		out = append(out, id)
	}
	walk(id, 0)
	return out
}

// Nombres en español cuando los hay.
func (db *DB) NpcName(id int) string   { return db.name("npc", id, db.Npcs[id]) }
func (db *DB) ObjName(id int) string   { return db.name("object", id, db.Objects[id]) }
func (db *DB) QuestName(id int) string {
	if s := db.Es["quest"][id]; s != "" {
		return s
	}
	if q := db.Quests[id]; q != nil {
		return q.Title
	}
	return ""
}
func (db *DB) ItemName(id int) string {
	if s := db.Es["item"][id]; s != "" {
		return s
	}
	if it := db.Items[id]; it != nil {
		return it.Name
	}
	return ""
}
// MapName: una marca que el addon cambia por el nombre de la zona en tu idioma
// (C_Map.GetMapInfo). Polestar_esMX no trae nombres por uiMapID.
func (db *DB) MapName(id int) string { return "{mapa:" + strconv.Itoa(id) + "}" }

func (db *DB) name(kind string, id int, e *Entity) string {
	if s := db.Es[kind][id]; s != "" {
		return s
	}
	if e != nil {
		return e.Name
	}
	return ""
}

package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestNormalize(t *testing.T) {
	cases := map[string]string{
		"¿Dónde está Senani Corazón Atronador?": "donde esta senani corazon atronador",
		"Gri'lek the Wanderer":                  "grilek the wanderer",
		"  Lengua de oso gris  ":                "lengua de oso gris",
		"Sangre de león de montaña":             "sangre de leon de montana",
		"Wanted: Gath'Ilzogg":                   "wanted gathilzogg",
	}
	for in, want := range cases {
		if got := normalize(in); got != want {
			t.Errorf("normalize(%q) = %q, quiero %q", in, got, want)
		}
	}
}

func TestParseRecords(t *testing.T) {
	npc := parseEntity(12696, "'Senani Thunderheart;1440;1;1;73.7;61.3;1")
	if npc.Name != "Senani Thunderheart" || len(npc.Spawns) != 1 || npc.Spawns[0].Map != 1440 || npc.Spawns[0].X != 73.7 || npc.Spawns[0].Era {
		t.Fatalf("PNJ mal leído: %+v", npc)
	}
	two := parseEntity(92, "'Rock Elemental;1418;0;2;43.5;82.5;55;14.5;34.5;63;1428;0;1;97.9;12;28")
	if len(two.Spawns) != 3 || two.Spawns[2].Map != 1428 || !two.Spawns[0].Era {
		t.Fatalf("varios mapas mal leídos: %+v", two.Spawns)
	}
	q := parseQuest(2, "'Sharptalon's Claw;30;20;178;;2;;12696;16305;6383;;;1440;;;;;2;16305")
	if q.Title != "Sharptalon's Claw" || q.Level != 30 || q.Faction != "Horde" || q.Finish[0] != 12696 || q.Zone != 1440 {
		t.Fatalf("misión mal leída: %+v", q)
	}
	q7 := parseQuest(7, "'Kobold Camp Cleanup;2;1;77;;1;197;197;;783;;{1,6,10;1429;;;;;1")
	if len(q7.Objectives) != 1 || q7.Objectives[0].Kind != "kill" || q7.Objectives[0].ID != 6 || q7.Objectives[0].Count != 10 {
		t.Fatalf("objetivos mal leídos: %+v", q7.Objectives)
	}
	it := parseItem(159, "'Refreshing Spring Water;2;3577;100;3662;100;1;3658;100;151;152")
	if len(it.Droppers) != 2 || it.Droppers[1].ID != 3662 || len(it.Objects) != 1 || len(it.Vendors) != 2 || it.Vendors[1] != 152 {
		t.Fatalf("ítem mal leído: %+v", it)
	}
	if unescape("Wanted%3A Gath") != "Wanted: Gath" {
		t.Fatal("escapes por porcentaje mal leídos")
	}
}

func TestLuaLongString(t *testing.T) {
	if got := luaLongString("hola"); got != "[[\nhola]]" {
		t.Fatalf("%q", got)
	}
	if got := luaLongString("a]]b]"); got != "[=[\na]]b]]=]" {
		t.Fatalf("no escapó el cierre: %q", got)
	}
}

func TestBridgePoll(t *testing.T) {
	dir := t.TempDir()
	os.MkdirAll(filepath.Join(dir, "Logs"), 0o755)
	b := NewBridge(dir)
	b.key = "0123456789abcdef0123456789abcdef"
	log := strings.Join([]string{
		"12/1 21:03:04.123  ORBE " + b.key + " hello 17330001234 7",
		"12/1 21:03:05.000  Gruñón dice: ORBE " + b.key + " ask 9 falso", // chat de otro: no cuenta
		"12/1 21:03:06.000  ORBE ffffffffffffffffffffffffffffffff ask 8 clave mala",
		"12/1 21:03:07.000  ORBE " + b.key + " ask 1733 ¿dónde está Senani?",
		"12/1 21:03:07.001  ORBE " + b.key + " ctx 1733 yo nivel 29 Orc HUNTER Horde",
		"12/1 21:03:07.002  ORBE " + b.key + " ctx 1733 fin",
		"12/1 21:03:07.003  ORBE " + b.key + " ask 1734 a medias", // sin "fin" todavía
		"12/1 21:03:08.000  ORBE " + b.key + " cfg 1735 agent=claude model=haiku",
		"",
	}, "\r\n")
	os.WriteFile(b.logPath, []byte(log), 0o644)
	asks, hello, err := b.Poll(b.linePattern())
	if err != nil || !hello || b.gen != "17330001234" || b.watching != 7 {
		t.Fatalf("saludo: %v %v %q %d", err, hello, b.gen, b.watching)
	}
	if len(asks) != 2 || asks[0].ID != "1733" || asks[0].Question != "¿dónde está Senani?" || len(asks[0].Ctx) != 1 {
		t.Fatalf("preguntas: %+v", asks)
	}
	if asks[1].ID != "1735" || asks[1].Cfg["agent"] != "claude" || asks[1].Cfg["model"] != "haiku" {
		t.Fatalf("ajustes: %+v", asks[1])
	}
}

func TestCatchUpTakesHelloAndRecentAsks(t *testing.T) {
	dir := t.TempDir()
	os.MkdirAll(filepath.Join(dir, "Logs"), 0o755)
	b := NewBridge(dir)
	b.key = "0123456789abcdef0123456789abcdef"
	now := time.Unix(1_796_143_300, 0)
	ts := "12/1 13:40:35.962  ORBE " + b.key + " "
	log := strings.Join([]string{
		ts + "hello 17961425579364 0",
		ts + "ask 1796140000 vieja", ts + "ctx 1796140000 fin", // de hace casi una hora: no
		ts + "ask 1796143235 que debo hacer ahora siendo cazador?", ts + "ctx 1796143235 fin",
		"",
	}, "\r\n")
	os.WriteFile(b.logPath, []byte(log), 0o644)
	asks, err := b.CatchUp(b.linePattern(), now, 10*time.Minute)
	if err != nil || b.gen != "17961425579364" {
		t.Fatalf("saludo: %v %q", err, b.gen)
	}
	if len(asks) != 1 || asks[0].ID != "1796143235" {
		t.Fatalf("quiero solo la pregunta reciente: %+v", asks)
	}
	if again, _, _ := b.Poll(b.linePattern()); len(again) != 0 {
		t.Fatalf("no debe repetir lo ya leído: %+v", again)
	}
}

func TestValidateKeepsOnlyKnownIDs(t *testing.T) {
	br := &Brain{}
	known := map[string]bool{"n12696": true, "q2": true, "q7": true}
	text, act, err := br.validate(`{"respuesta":"Está en Vallefresno.","llevar":{"tipo":"npc","id":12696},"ruta":[]}`, known)
	if err != nil || text == "" || act != "npc:12696" {
		t.Fatalf("%q %q %v", text, act, err)
	}
	_, act, _ = br.validate(`{"respuesta":"x","llevar":{"tipo":"npc","id":999999},"ruta":[]}`, known)
	if act != "" {
		t.Fatalf("dejó pasar un ID inventado: %q", act)
	}
	_, act, _ = br.validate(`{"respuesta":"x","llevar":null,"ruta":[7,555,2]}`, known)
	if act != "route:7,2|ruta del orbe" {
		t.Fatalf("ruta: %q", act)
	}
	text, act, _ = br.validate(`{"respuesta":"Empieza por la misión id 7 «Limpieza».","ruta":[{"id":7},{"id":2}]}`, known)
	if act != "route:7,2|ruta del orbe" || text != "Empieza por la misión Limpieza." {
		t.Fatalf("ruta como objetos / limpieza de id: %q %q", text, act)
	}
	if _, _, err := br.validate(`no es json`, known); err == nil {
		t.Fatal("aceptó una respuesta sin formato")
	}
	if _, _, err := br.validate(`{"respuesta":"","llevar":null,"ruta":[]}`, known); err == nil {
		t.Fatal("aceptó una respuesta vacía sin datos para completarla")
	}
	if got := readable("PNJ id 12696 «Senani»: en {mapa:1440} (73.7, 61.3)."); got != "PNJ Senani: en {mapa:1440} (73.7, 61.3)." {
		t.Fatalf("readable: %q", got)
	}
	// Claude a veces envuelve el JSON en un bloque de código
	text, act, err = br.validate("```json\n{\"respuesta\":\"Está en {mapa:1440}.\",\"llevar\":{\"tipo\":\"npc\",\"id\":12696}}\n```", known)
	if err != nil || text != "Está en {mapa:1440}." || act != "npc:12696" {
		t.Fatalf("bloque de código: %q %q %v", text, act, err)
	}
	// tolerancia: id entre comillas, otra clave para el texto, "mapa 1440" suelto
	text, act, err = br.validate(`{"answer":"Está en mapa 1440.","llevar":{"tipo":"PNJ","id":"12696"}}`, known)
	if err != nil || text != "Está en {mapa:1440}." || act != "npc:12696" {
		t.Fatalf("tolerancia: %q %q %v", text, act, err)
	}
}

func TestCandidatesMatchAllWords(t *testing.T) {
	br := &Brain{search: []searchEntry{
		{"n", 2406, "leon de montana|mountain lion"},
		{"i", 3496, "sangre de leon de montana|mountain lion blood"},
		{"i", 1, "sangre de murloc|murloc blood"},
	}}
	got := br.candidates("¿Dónde consigo sangre de león de montaña?", 5)
	if len(got) != 1 || got[0].id != 3496 {
		t.Fatalf("quiero solo el ítem 3496, tengo %+v", got)
	}
	if got := br.candidates("¿qué opinas?", 5); len(got) != 0 {
		t.Fatalf("sin palabras útiles no debe encontrar nada: %+v", got)
	}
}

func TestGuideAndLinkTokens(t *testing.T) {
	br := &Brain{}
	known := map[string]bool{"q498": true, "q549": true, "n12696": true}
	text, act, err := br.validate(`{"respuesta":"## Plan\n- Habla con {pnj:12696}\n- Haz {mision:498} y {mision:999999}","guia":{"titulo":"Mi ruta","misiones":[498,549,777]}}`, known)
	if err != nil || act != "route:498,549|Mi ruta" {
		t.Fatalf("guía: %q %v", act, err)
	}
	if !strings.Contains(text, "{pnj:12696}") || !strings.Contains(text, "{mision:498}") || strings.Contains(text, "999999") {
		t.Fatalf("enlaces: deja los conocidos y quita los inventados: %q", text)
	}
}

func TestNameTokensResolveAgainstTheBase(t *testing.T) {
	br := &Brain{search: []searchEntry{{"n", 256386, "dokimi"}, {"q", 676, "la sentencia|the sentence"}}}
	known := map[string]bool{}
	text, act, err := br.validate(`{"respuesta":"Entrégalos a {pnj:Dokimi}; antes, {mision:La Sentencia}. Y {pnj:Nadie Inventado}.","llevar":{"tipo":"npc","nombre":"Dokimi"}}`, known)
	if err != nil || act != "npc:256386" {
		t.Fatalf("llevar por nombre: %q %v", act, err)
	}
	if !strings.Contains(text, "{pnj:256386}") || !strings.Contains(text, "{mision:676}") || !strings.Contains(text, "Nadie Inventado") || strings.Contains(text, "{pnj:Nadie") {
		t.Fatalf("nombres a enlaces: %q", text)
	}
}

func TestLookupPrefersYourFactionAndTheFullChain(t *testing.T) {
	db := &DB{Quests: map[int]*Quest{
		10: {ID: 10, Level: 30, Faction: "Alliance"},               // "Más fuerte que el acero" de la Alianza
		20: {ID: 20, Level: 30, Faction: "Horde", PreAll: []int{19}}, // la de la Horda, con una previa
		19: {ID: 19, Level: 28, Pre: []int{17, 18}},                 // de las previas basta una: la de tu bando
		17: {ID: 17, Level: 26, Faction: "Alliance"},
		18: {ID: 18, Level: 26, Faction: "Horde"},
	}}
	br := &Brain{db: db, faction: "Horde", level: 31, search: []searchEntry{
		{"q", 10, "mas fuerte que el acero|stronger than steel"},
		{"q", 20, "mas fuerte que el acero|stronger than steel"},
	}}
	if id := br.lookup("q", "Más fuerte que el acero"); id != 20 {
		t.Fatalf("quiero la de la Horda (20), tengo %d", id)
	}
	if got := fmt.Sprint(br.fullRoute([]int{20})); got != "[18 19 20]" {
		t.Fatalf("cadena: %s", got)
	}
	_, act, err := br.validate(`{"respuesta":"x","guia":{"titulo":"Bolsa","misiones":["Más fuerte que el acero"]}}`, map[string]bool{})
	if err != nil || act != "route:18,19,20|Bolsa" {
		t.Fatalf("guía por nombre con previas: %q %v", act, err)
	}
}

func TestFactsMarkTheQuestLog(t *testing.T) {
	br := &Brain{}
	facts, known := br.Facts(&Ask{Question: "¿qué hago?", Ctx: []string{"mision 539 La batalla de Trabalomas :: 3/10 Granjero"}})
	if !known["q539"] || len(facts) == 0 || !strings.Contains(facts[0], "EN TU REGISTRO: {mision:539} «La batalla de Trabalomas» — progreso: 3/10 Granjero") {
		t.Fatalf("registro: %q", facts)
	}
}

func TestFactsDoneAndBags(t *testing.T) {
	br := &Brain{}
	facts, _ := br.Facts(&Ask{Question: "x", Ctx: []string{"hechas 7,15", "hechas 783", "item 2318 12 Cuero ligero", "bolsas equipadas (casillas): 16, 6"}})
	all := strings.Join(facts, "\n")
	for _, want := range []string{"ha completado 3 misiones", "EN TUS BOLSAS", "{item:2318} «Cuero ligero» x12", "Jugador: bolsas equipadas (casillas): 16, 6"} {
		if !strings.Contains(all, want) {
			t.Fatalf("falta %q en %q", want, all)
		}
	}
	if got := br.cleanTokens("mira {item:99999}", map[string]bool{}); got != "mira {item:99999}" {
		t.Fatalf("ítem de la web: %q", got)
	}
}

func TestParseAPIReply(t *testing.T) {
	chat := `{"choices":[{"message":{"content":"{\"respuesta\":\"hola\"}"}}]}`
	if got, err := parseAPIReply(200, []byte(chat)); err != nil || got != `{"respuesta":"hola"}` {
		t.Fatalf("chat: %q %v", got, err)
	}
	resp := `{"output":[{"type":"web_search_call"},{"type":"message","content":[{"type":"output_text","text":"uno "},{"type":"output_text","text":"dos"}]}]}`
	if got, err := parseAPIReply(200, []byte(resp)); err != nil || got != "uno dos" {
		t.Fatalf("responses: %q %v", got, err)
	}
	if _, err := parseAPIReply(401, []byte(`{"error":"bad key"}`)); err == nil || !strings.Contains(err.Error(), "clave") {
		t.Fatalf("401: %v", err)
	}
}

func TestOpenOrbGuide(t *testing.T) {
	br := &Brain{}
	_, actions, err := br.validate(`{"respuesta": "Ahí va.", "abrir": "Mascotas"}`, map[string]bool{})
	if err != nil || actions != "guide:mascotas" {
		t.Fatalf("abrir: %q %v", actions, err)
	}
	if _, actions, _ := br.validate(`{"respuesta": "x", "abrir": "otra"}`, map[string]bool{}); actions != "" {
		t.Fatalf("guía desconocida: %q", actions)
	}
}

func TestTalentBuild(t *testing.T) {
	br := &Brain{}
	_, actions, err := br.validate(`{"respuesta": "Bestias.", "talentos": [104960, "104960", {"id": 104961}, 0]}`, map[string]bool{})
	if err != nil || actions != "talents:104960,104960,104961" {
		t.Fatalf("talentos: %q %v", actions, err)
	}
}

func TestSilentWav(t *testing.T) {
	w := silentWav()
	if string(w[:4]) != "RIFF" || string(w[8:12]) != "WAVE" || len(w) != 44+800 {
		t.Fatalf("wav mal formado: %d bytes", len(w))
	}
}

func TestLoadDBSinPolestar(t *testing.T) {
	db, err := LoadDB(t.TempDir())
	if err != nil || db == nil || len(db.Quests) != 0 {
		t.Fatalf("sin Polestar debe dar base vacía, no error: %v", err)
	}
	if _, err := writeIndex(db, t.TempDir()); err != nil {
		t.Fatal(err)
	}
}

func TestAgentStatus(t *testing.T) {
	dir := t.TempDir()
	t.Setenv("OLLAMA_MODELS", dir)
	if ollamaHasModel("qwen2.5:3b") {
		t.Fatal("sin manifiesto no hay modelo")
	}
	os.MkdirAll(filepath.Join(dir, "manifests", "registry.ollama.ai", "library", "qwen2.5"), 0o755)
	os.WriteFile(filepath.Join(dir, "manifests", "registry.ollama.ai", "library", "qwen2.5", "3b"), []byte("{}"), 0o644)
	if !ollamaHasModel("qwen2.5:3b") {
		t.Fatal("con manifiesto el modelo está")
	}
	cfg := &Config{}
	cfg.ChatGPT.Model = "gpt-5-mini"
	t.Setenv("OPENAI_API_KEY", "")
	if ok, why := readiness(cfg, "chatgpt"); ok || why != "falta la clave" {
		t.Fatalf("chatgpt sin clave: %v %q", ok, why)
	}
	t.Setenv("OPENAI_API_KEY", "sk-prueba")
	if ok, _ := readiness(cfg, "chatgpt"); !ok {
		t.Fatal("chatgpt con clave debería estar listo")
	}
	b := statusBlock(cfg)
	if !strings.Contains(b, "##ESTADOS##") || !strings.Contains(b, "\nchatgpt=true=listo") {
		t.Fatalf("bloque de estados: %q", b)
	}
	if got := configReply(cfg, map[string]string{"revisar": "1"}, nil); got != "" {
		t.Fatalf("revisar no debe decir nada más: %q", got)
	}
}

func TestLangOf(t *testing.T) {
	for loc, want := range map[string]string{"esMX": "es", "esES": "es", "ptBR": "pt", "enUS": "en", "deDE": "en"} {
		if got := langOf([]string{"yo nivel 1", "idioma " + loc}); got != want {
			t.Errorf("%s: %s, quería %s", loc, got, want)
		}
	}
	if langOf(nil) != "es" || !dontKnow("Não sei: nada") || dontKnow("Sé dónde está") {
		t.Error("sin idioma o dontKnow fallan")
	}
}

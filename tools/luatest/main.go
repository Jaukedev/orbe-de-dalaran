// luatest carga los archivos Lua del addon en Lua 5.1 (gopher-lua) con funciones
// de WoW simuladas, y prueba la búsqueda, el motor y los enlaces sin abrir el juego.
//
//	go run . <carpeta del addon>
package main

import (
	"fmt"
	"os"
	"path/filepath"

	lua "github.com/yuin/gopher-lua"
)

// Lo mínimo del juego para que los archivos carguen y el motor responda.
const stubs = `
local realprint = print
function print_ok(name) realprint("ok: " .. name) end
local noop = function() end
local frameMT = { __index = function() return noop end }
function CreateFrame() return setmetatable({}, frameMT) end
function hooksecurefunc() end
function geterrorhandler() return function(e) error(e) end end
function InCombatLockdown() return false end
function print() end
UISpecialFrames, SlashCmdList = {}, {}
C_Timer = { After = function(_, f) f() end, NewTicker = noop }
C_Map = {
  GetMapInfo = function(id) return { name = ({ [1440] = "Vallefresno", [1411] = "Durotar" })[id] or ("mapa " .. id) } end,
  GetBestMapForUnit = function() return 1440 end,
}
C_QuestLog = { GetNumQuestLogEntries = function() return 0 end, IsOnQuest = function() return false end }
function GetItemInfo(id) return "Ítem " .. id, "|cffffffff|Hitem:" .. id .. "::|h[Ítem " .. id .. "]|h|r" end
function GetItemStats() return { ITEM_MOD_AGILITY_SHORT = 5 } end
ITEM_MOD_AGILITY_SHORT = "Agilidad"
function date() return "00:00:00 " end
function time() return 1 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert

-- Índice de prueba con el formato que escribe orbe index
OrbeDeDalaran_Index = "\n" ..
  "n\t12696\tSenani Corazón Atronador\tsenani corazon atronador|senani thunderheart\n" ..
  "n\t3171\tThotar\tthotar\n" ..
  "q\t2\tLa garfa de Garrafilada\tla garfa de garrafilada|sharptalons claw\n" ..
  "n\t2406\tLeón de montaña\tleon de montana|mountain lion\n" ..
  "i\t3496\tSangre de león de montaña\tsangre de leon de montana|mountain lion blood\n"

-- Una Polestar.QuestDB de mentira con un registro real
Polestar = { QuestDB = {
  IsLoaded = function() return true end,
  GetNpc = function(id) if id == 12696 then return { id = id, name = "Senani Corazón Atronador",
    spawns = { { map = 1440, x = 73.7, y = 61.3 } } } end end,
  GetObject = function() return nil end,
  GetQuest = function() return nil end,
  GetQuestTitle = function() return "La garfa de Garrafilada" end,
  GetItem = function() return nil end,
  StartedByNpc = function() return { 2 } end,
  EntityName = function() return nil end,
}, Guides = { List = function() return {
  { id = "alianza", title = "{quest:20} (Alliance)", faction = "Alliance" },
  { id = "horda", title = "{quest:20} (Horde)", faction = "Horde" },
  { id = "bolsa", title = "Bolsa", reward = { { item = 999 } } },
  { id = "mago", title = "{quest:21}", classes = { "MAGE" } },
} end } }
function UnitClass() return "Cazador", "HUNTER" end
function UnitFactionGroup() return "Horde" end
function UnitLevel() return 31 end
function UnitName() return "Deme" end
function GetRealmName() return "Forever" end
function GetTime() return 0 end
`

const checks = `
ns.db = { minimap = {}, window = {}, history = {} }
local S, E = ns.Search, ns.Engine
local function check(name, got, want)
	if got ~= want then error(name .. ": " .. tostring(got) .. " ~= " .. tostring(want)) end
	print_ok(name)
end
check("normalizar", S.Normalize("¿Dónde está Senani Corazón Atronador?"), "donde esta senani corazon atronador")
check("apóstrofo", S.Normalize("Gri'lek the Wanderer"), "grilek the wanderer")
check("eñe", S.Normalize("Sangre de león de montaña"), "sangre de leon de montana")
check("dos puntos", S.Normalize("Wanted: Gath'Ilzogg"), "wanted gathilzogg")
check("intención dónde", E.Intent(S.Normalize("¿dónde está Senani?")), "where")
check("intención suelta", E.Intent(S.Normalize("¿quién suelta la lengua de oso?")), "drop")
check("intención en inglés", E.Intent(S.Normalize("Where is Senani?")), "where")
check("intención en portugués", E.Intent(S.Normalize("Onde está Senani?")), "where")
check("suelta en inglés", E.Intent(S.Normalize("what drops bear tongue")), "drop")
check("ruta en inglés", E.Intent(S.Normalize("take me to Senani")), "route")
check("pregunta en inglés encuentra", (S.Find("where is Senani?", { n = 3 })[1] or {}).id, 12696)
check("pregunta en portugués encuentra", (S.Find("onde está Senani?", { n = 3 })[1] or {}).id, 12696)
local found = S.Find("¿dónde está Senani?", { n = 3 })
check("busca Senani", found[1] and found[1].id, 12696)
check("busca en inglés", (S.Find("sharptalon's claw", { q = 3 })[1] or {}).id, 2)
local sangre = S.Find("¿dónde consigo sangre de león de montaña?", { i = 3 })
check("todas las palabras", sangre[1] and sangre[1].id, 3496)
check("nombre exacto", sangre[1] and sangre[1].exact, true)
check("solo el que tiene más palabras", #sangre, 1)
local a = E.Answer("¿dónde está Senani?")
check("responde Senani", a and a.text:find("Vallefresno %(73.7, 61.3%)") ~= nil, true)
check("acción llevar", a and a.actions[1] and a.actions[1].kind, "npc")
local none = E.Answer("¿qué opinas del clima en Ventormenta?")
check("sin dato no inventa", none, nil)
check("pregunta abierta va al agente", E.Answer("¿qué debo hacer siendo cazador?"), nil)
local l = ns.Links.Parse("mira |cff1eff00|Hitem:2589::::::::|h[Paño de lino]|h|r y |cffffff00|Hquest:7:-1|h[Limpieza]|h|r")
local r = ns.Window.Render("Ve primero con Senani.\n## Plan\n- Habla con {pnj:12696} en {mapa:1440} (73.7, 61.3)\n- Haz {mision:2}: llevas 3/10\nNota: puede cambiar\nFuente: https://ejemplo")
check("respuesta directa en blanco", r:find("|cffffffffVe primero con Senani.|r", 1, true) ~= nil, true)
check("título dorado", r:find("|cffffd200— Plan —|r", 1, true) ~= nil, true)
check("viñeta violeta", r:find("|cffb48cff•|r Habla con", 1, true) ~= nil, true)
check("coordenadas celestes", r:find("|cff8ec5ff(73.7, 61.3)|r", 1, true) ~= nil, true)
check("progreso verde", r:find("|cff40ff403/10|r", 1, true) ~= nil, true)
check("nota gris con icono", r:find("InformationIcon:14:14|t |cff9d9d9dpuede cambiar|r", 1, true) ~= nil, true)
check("fuente con libro", r:find("INV_Misc_Book_09:14:14|t |cff9d9d9dhttps://ejemplo|r", 1, true) ~= nil, true)
check("icono de misión", r:find("AvailableQuestIcon:14:14|t|cffffff00|Hquest:2", 1, true) ~= nil, true)
check("pnj con ir", r:find("Senani Corazón Atronador", 1, true) ~= nil and r:find("|Horbe:go:npc:12696|h", 1, true) ~= nil, true)
check("misión enlazada", r:find("|Hquest:2:-1|h[La garfa de Garrafilada]|h", 1, true) ~= nil, true)
check("zona", r:find("Vallefresno", 1, true) ~= nil, true)
check("guía de Polestar de tu bando", ns.Guide.FindPolestar(20), "horda")
check("guía de Polestar por recompensa", ns.Guide.FindPolestar(nil, 999), "bolsa")
check("no la de otra clase", ns.Guide.FindPolestar(21), nil)
check("enlace ítem", l.items[1], 2589)
check("enlace misión", l.quests[1], 7)
check("texto plano", l.plain, "mira Paño de lino y Limpieza")
local ps = ns.Vitrina.GUIDES.mascotas.build()
check("guía de mascotas", #ps > 5 and ps[1].goals[1].t, "goto")
check("echeyakee con su misión", ps[3].goals[1].text:find("Sergra") ~= nil, true)
local ts = ns.Vitrina.GUIDES.transfiguracion.build()
check("transfiguración empieza con Mon'ye", ts[1].goals[1].x, 46)
check("conseguir ítems", ts[2].goals[3].t == "collect" and ts[2].goals[3].item, 6473)
local function names(list) local t = {} for _, s in ipairs(list) do t[#t + 1] = s.name end return table.concat(t, ",") end
local mage = names(ns.Vitrina.SetsFor("MAGE", "Alliance"))
check("mago ve Magister", mage:find("Magister") ~= nil and mage:find("Acechabestias") == nil, true)
check("Alianza ve Montañeses", mage:find("Montañeses: tela") ~= nil and mage:find("Rapiñadores") == nil, true)
check("guerrero ve placas", names(ns.Vitrina.SetsFor("WARRIOR", "Horde")):find("Rapiñadores: placas") ~= nil, true)
check("solo cazadores doman", #ns.Vitrina.PetsFor("MAGE", "Horde"), 0)
check("Echeyakee solo Horda", names(ns.Vitrina.PetsFor("HUNTER", "Alliance")):find("Echeyakee"), nil)
local herod
for _, s in ipairs(ns.Vitrina.SETS) do if s.name == "Herod" then herod = s end end
check("malla de cazador desde el 40", select(2, ns.Vitrina.CanWear(herod, "HUNTER", 31)), 40)
check("cuero de cazador ya", ns.Vitrina.CanWear(ns.Vitrina.SETS[1], "HUNTER", 31), true)
local looks, beasts = ns.Vitrina.Data()
check("todos los aspectos", #looks > 8000, true)
check("todas las bestias", #beasts > 300, true)
local cats = {} for _, c in ipairs(ns.Vitrina.CATS) do cats[c.label] = c end
local mail = false
for _, l in ipairs(ns.Vitrina.Filter(cats["Pecho"], { mine = true }, "HUNTER", 20, "Horde")) do if l.cls == 4 and l.sub == 3 then mail = true end end
check("cazador 20 sin malla", mail, false)
check("mago sin arcos", #ns.Vitrina.Filter(cats["A distancia"], { mine = true, sub = 202 }, "MAGE", 60, "Horde"), 0)
check("cazador con arcos", #ns.Vitrina.Filter(cats["A distancia"], { mine = true, sub = 202 }, "HUNTER", 60, "Horde") > 10, true)
check("lobos hasta el 20", #ns.Vitrina.Filter(cats["Todas las bestias"], { fam = 1, upto = true }, "HUNTER", 20, "Horde") > 3, true)
check("Echeyakee con modelo", ns.Vitrina.Beast(3475).model, 1934)
check("bestia de mazmorra", ns.Vitrina.Beast(4425).inst, "Horado Rajacieno")
check("bestia sin misión (lugar de cmangos)", ns.Vitrina.Beast(30).map, 1429)
check("las 17 familias", (function() local s, n = {}, 0; for _, b in ipairs(ns.Vitrina.Filter({ kind = "beast" }, {}, "HUNTER", 60, "Horde")) do if not s[b.fam] then s[b.fam] = true; n = n + 1 end end; return n end)(), 17)
check("todas las bestias", #ns.Vitrina.Filter({ kind = "beast" }, {}, "HUNTER", 60, "Horde"), 550)
check("estadísticas de lobo", ns.Vitrina.PetStats(1, 1500):find("1.5 s", 1, true) ~= nil and ns.Vitrina.PetStats(1):find("Aullido furioso", 1, true) ~= nil, true)
check("buscar Echeyakee",#ns.Vitrina.Filter(cats["Todas las bestias"], { text = "echeyakee" }, "HUNTER", 60, "Horde"), 1)
-- teclas: un libro de hechizos de juguete (Disparo Arcano con dos rangos)
local NAMES = { [75] = "Disparo automático", [3044] = "Disparo Arcano", [14281] = "Disparo Arcano", [2973] = "Golpe de raptor", [19434] = "Disparo apuntado" }
GetSpellInfo = function(id) return NAMES[id] end
local book = { { "Disparo automático", 75 }, { "Disparo Arcano", 3044 }, { "Disparo Arcano", 14281 }, { "Golpe de raptor", 2973 } }
GetNumSpellTabs = function() return 1 end
GetSpellTabInfo = function() return "General", nil, 0, #book end
GetSpellBookItemName = function(i) return book[i][1] end
GetSpellBookItemInfo = function(i) return "SPELL", book[i][2] end
local plan = ns.Bars.Plan("HUNTER")
check("arcano: el rango más alto", plan[2].spell, 14281)
check("tecla 2 al botón 2", plan[2].command, "ACTIONBUTTON2")
check("apuntado aún no", plan[5].spell, nil)
check("Shift en la barra izquierda", plan[13].slot .. plan[13].key, "61SHIFT-1")
check("sin plan para caballeros de la muerte", ns.Bars.Plan("DEATHKNIGHT"), nil)
for _, c in ipairs({ "WARRIOR", "ROGUE", "PRIEST", "MAGE", "WARLOCK", "SHAMAN", "PALADIN", "DRUID" }) do
	check("plan para " .. c, ns.Bars.Plan(c) ~= nil, true)
end
check("racial abajo a la derecha, tecla H", plan[36].slot .. plan[36].key, "60H")
check("mascota: Alt+1 ataca", plan[49].command .. plan[49].key .. tostring(plan[49].slot), "BONUSACTIONBUTTON1ALT-1nil")
check("mascota: Alt+0 pasivo", plan[58].key .. plan[58].name, "ALT-0Pasivo")
UnitRace = function() return "Tauren", "Tauren" end
local war = ns.Bars.Plan("WARRIOR")
check("racial de tu raza primero", war[36].base, 20549)
check("postura defensiva: casilla 85 con la tecla de la principal", war[61].slot .. war[61].key .. tostring(war[61].command), "851nil")
check("guerrero sin mascota", #war, 84)
check("druida con 3 formas", #ns.Bars.Plan("DRUID"), 84)
UnitRace = nil
local cursor, slotsNow, binds = nil, { [2] = { "item", 118 } }, {}
InCombatLockdown = function() return false end
ClearCursor = function() cursor = nil end
PickupSpell = function(id) cursor = { "spell", id } end
PickupItem = function(id) cursor = { "item", id } end
PickupAction = function(sl) cursor = slotsNow[sl]; slotsNow[sl] = nil end
PlaceAction = function(sl) local old = slotsNow[sl]; slotsNow[sl] = cursor; cursor = old end
GetActionInfo = function(sl) local a = slotsNow[sl]; if a then return a[1], a[2] end end
GetBindingAction = function(k) return binds[k] or (k == "A" and "TURNLEFT" or "") end
SetBinding = function(k, c) binds[k] = c end
SaveBindings = function() end
local okb, placed = ns.Bars.Apply()
check("ordenar", okb and placed, 3)
check("arcano en la casilla 2", slotsNow[2][2], 14281)
check("Q al botón 6", binds.Q, "ACTIONBUTTON6")
check("A: de lado", binds.A, "STRAFELEFT")
check("Alt+1: atacar con la mascota", binds["ALT-1"], "BONUSACTIONBUTTON1")
ns.Bars.Apply()
ns.Bars.Undo()
check("deshacer devuelve la poción (aunque ordenaste dos veces)", slotsNow[2][2], 118)
check("A vuelve a girar", binds.A, "TURNLEFT")
check("Q sin tecla otra vez", binds.Q, nil)
ns.Bars.Swap("HUNTER", 2, 6)
check("intercambiar: Q ahora tira Arcano", ns.Bars.Plan("HUNTER")[6].spell, 14281)
check("la tecla se queda en su lugar", ns.Bars.Plan("HUNTER")[6].key, "Q")
ns.Bars.SetKey("HUNTER", 2, "Q")
check("tecla repetida: se cambian", ns.Bars.Plan("HUNTER")[2].key .. ns.Bars.Plan("HUNTER")[6].key, "Q2")
ns.Bars.Reset()
check("volver a lo recomendado", ns.Bars.Plan("HUNTER")[2].spell, 14281)
check("48 botones y 10 de mascota", #ns.Bars.Plan("HUNTER"), 58)
check("la mascota no se intercambia", ns.Bars.Swap("HUNTER", 1, 49), false)
check("postura: la tecla se cambia en la principal", ns.Bars.SetKey("WARRIOR", 61, "Y"), false)
ns.Bars.Reset()
ns.Bars.ChooseSet("mouse")
check("teclado y mouse: rueda en el 6", ns.Bars.Plan("HUNTER")[6].key, "BUTTON3")
check("sin A/D de lado", ns.Bars.UseMove(), false)
ns.Bars.ChooseSet("numbers")
check("números: Mayús abajo izq.", ns.Bars.Plan("HUNTER")[13].key, "SHIFT-1")
check("números: Ctrl abajo der.", ns.Bars.Plan("HUNTER")[36].key, "CTRL-=")
ns.Bars.SetKey("HUNTER", 1, "SHIFT-MOUSEWHEELUP")
check("rueda como tecla", ns.Bars.KeyName(ns.Bars.Plan("HUNTER")[1].key), "Mayús+Rueda arriba")
check("tecla menos", ns.Bars.KeyName("SHIFT--"), "Mayús+-")
ns.Bars.ChooseSet("wasd")
check("vuelve a WASD", ns.Bars.Plan("HUNTER")[6].key .. tostring(ns.Bars.UseMove()), "Qtrue")
-- talentos: un árbol de juguete de Polestar (2 nodos en la rama 1, uno con flecha, uno en fila 2 con requisito)
ns.db.talents = {}
local TT = ns.Talents
Polestar.L = {}
Polestar.Talents = {
	Data = function() return {
		specs = { "Beast Mastery", "Marksmanship", "Survival" },
		nodes = {
			[1] = { id = 1, max = 5, spell = 100, spec = 1, row = 1, col = 2, name = "Aspects" },
			[2] = { id = 2, max = 1, spell = 101, spec = 1, row = 2, col = 2, name = "Bestial" },
			[3] = { id = 3, max = 2, spell = 102, spec = 2, row = 1, col = 1, name = "Aim" },
		},
		edges = { { 1, 2 } },
		builds = { { key = "bm", spec = 1, split = "6/0/0", picks = { { order = 1, node = 1, rank = 1 } } } },
	} end,
	-- lo esencial del Replay de verdad: rango siguiente, máximo, y la flecha 1 -> 2 (1 al máximo)
	Replay = function(data, build)
		local errs, ranks = {}, {}
		for _, p in ipairs(build.picks) do
			local n = data.nodes[p.node]
			if not n then errs[#errs + 1] = build.key .. " #" .. p.order .. " (?): not in the tree"
			elseif p.rank ~= (ranks[p.node] or 0) + 1 or p.rank > n.max then errs[#errs + 1] = build.key .. " #" .. p.order .. " (x): rank"
			elseif p.node == 2 and (ranks[1] or 0) < 5 then errs[#errs + 1] = build.key .. " #" .. p.order .. " (x): needs Aspects" end
			ranks[p.node] = p.rank
		end
		return errs
	end,
	State = function(build, ranks)
		local s = { nodeNext = {}, unspent = 1 }
		for _, p in ipairs(build.picks) do
			if (ranks[p.node] or 0) < p.rank then s.next = s.next or p; s.nodeNext[p.node] = s.nodeNext[p.node] or p end
		end
		return s
	end,
}
local g = TT.NewGuide("Mía")
check("guía nueva es la activa", TT.Active(), g)
check("sumar punto", TT.AddPoint(g, 1), true)
check("flecha sin requisito", select(2, TT.AddPoint(g, 2)), "primero necesitas el talento que apunta a este")
for _ = 1, 4 do TT.AddPoint(g, 1) end
check("al máximo", select(2, TT.AddPoint(g, 1)), "ya está al máximo")
check("con requisito sí", TT.AddPoint(g, 2), true)
check("no se quita lo que otro necesita", select(2, TT.RemovePoint(g, 1)), "otros talentos de la guía dependen de este: quítalos primero")
check("se quita la punta", TT.RemovePoint(g, 2), true)
check("ahora sí se quita", TT.RemovePoint(g, 1), true)
check("quedan 4", #g.picks, 4)
check("rangos desde ids", TT.FromIds({ 3, 1, 3 })[3][2], 2)
check("importa de Polestar", TT.ImportPolestar(), 1)
check("no importa dos veces", TT.ImportPolestar(), 0)
-- la respuesta del orbe: corta en el primer punto imposible
TT.Show("texto", "talents:1,1,2,3")
local og = TT.Shown()
check("guía del orbe", og.source, "orbe")
check("cortada antes del imposible", #og.picks, 2)
check("y es la activa", TT.Active(), og)
TT.Show("solo texto", nil)
check("sin puntos no crea guía", TT.Shown(), og)
check("varias guías guardadas", #TT.Mine().guides, 3)
-- la pestaña y las marcas en la ventana del juego, con marcos que aceptan todo
local any
any = setmetatable({}, { __call = function() return any end, __index = function() return any end })
local M = {}
local MT = { __index = function(_, k) return M[k] or any end }
local function nf() return setmetatable({ _shown = true }, MT) end
function M:SetScript(k, f) rawset(self, "_s_" .. k, f) end
function M:IsShown() return self._shown end
function M:Show() self._shown = true end
function M:Hide() self._shown = false end
function M:SetShown(v) self._shown = v and true or false end
function M:SetText(t) self._text = t end
function M:GetWidth() return 420 end
function M:GetHeight() return 330 end
function M:GetFrameLevel() return 1 end
function M:GetStringHeight() return 10 end
function M:GetStringWidth() return 40 end
function M:IsInspecting() return false end
function M:GetParent() return nf() end
M.CreateTexture, M.CreateFontString, M.CreateLine = nf, nf, nf
local oldCF = CreateFrame
CreateFrame, GameTooltip = nf, nf()
Polestar.Talents.Read = function() return { nodes = { [11] = { active = 1, current = 1, max = 5 } }, granted = 2 } end
Polestar.Talents.Validate = function() return { back = { [11] = 1 }, names = {} } end
local tab = TT.Build(nf())
TT.Refresh()
check("pestaña de talentos se arma", tab ~= nil, true)
local button = nf()
function button:GetNodeID() return 11 end
PlayerSpellsFrame = { TalentsFrame = nf() }
function PlayerSpellsFrame.TalentsFrame:EnumerateAllTalentButtons()
	local done = false
	return function() if not done then done = true; return button end end
end
TT.Active().picks = { { 1, 1 }, { 1, 2 } }
TT.DrawOverlay()
local mk = TT.marks[button]
check("marca: punto #2 en la ventana del juego", mk and mk.num._text, 2)
check("anillo en el siguiente", mk.ring._shown, true)
local vt = ns.Vitrina.Build(nf())
vt._s_OnShow(vt)
check("vitrina abre con resultados", ns.Vitrina.ui.count._text ~= nil, true)
for _, b in ipairs(ns.Vitrina.ui.cats) do if b.cat.label == "Pecho" then b._s_OnClick(b) end end
check("pecho con resultados", tonumber(ns.Vitrina.ui.count._text:match("%d+")) > 100, true)
local bt = ns.Bars.Build(nf())
check("pestaña teclas se arma", bt ~= nil, true)
-- Ajustes: el estado de los agentes llega al final de la respuesta
ns.db.agent = ns.db.agent or { name = "chatgpt", model = "sonnet", muse = "normal" }
ns.db.float = ns.db.float or {}
local st = ns.Settings.Build(nf())
check("pestaña ajustes se arma", st ~= nil, true)
ns.Settings.Status("Listo: ahora te responde Claude (sonnet).\n##ESTADOS##\nclaude=true=listo\nchatgpt=false=falta la clave\nlocal=false=falta instalar Ollama")
check("estado de chatgpt", ns.db.agent.ready.chatgpt.ok, false)
check("qué le falta", ns.db.agent.ready.chatgpt.why, "falta la clave")
check("claude activo", ns.db.agent.ready.claude.ok, true)
check("el mensaje queda sin el bloque", ns.db.agent.status:find("ESTADOS") == nil and ns.db.agent.status:find("Listo") ~= nil, true)
ns.db.agent.status = "antes"
ns.Settings.Status("\n##ESTADOS##\nclaude=false=falta iniciar sesión en Claude")
check("solo estado no pisa el mensaje", ns.db.agent.status, "antes")
check("y actualiza", ns.db.agent.ready.claude.why, "falta iniciar sesión en Claude")
CreateFrame = oldCF
-- sin Polestar: las guías ponen una marca en el mapa del juego; las rutas avisan
local savedP, wp, tracked = Polestar, nil, false
Polestar = nil
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
C_Map.SetUserWaypoint = function(p) wp = p end
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) tracked = v end }
check("sin Polestar lo detecta", ns.Guide.HasPolestar(), false)
local ok, _, info = ns.Guide.Steps("x", function() return { { goals = { { t = "goto", text = "Cuevas", map = 1411, x = 50, y = 25 } } } } end)
check("marca en el mapa", ok and wp[1] == 1411 and wp[2] == 0.5 and wp[3] == 0.25 and tracked, true)
check("dice que marcó", info:find("Cuevas", 1, true) ~= nil, true)
local ok2, why2 = ns.Guide.To("npc", 1)
check("ruta sin Polestar avisa", ok2 == false and why2:find("Polestar", 1, true) ~= nil, true)
Polestar = savedP
-- idiomas: cada L["..."] tiene inglés y portugués, con los mismos %s/%d en el mismo orden
do
	local missing, BS = {}, string.char(92)
	local function specs(s) local o = {}; for p in s:gmatch("%%[%-%d%.]*[%a%%]") do o[#o + 1] = p end; return table.concat(o) end
	for _, f in ipairs(SOURCES) do
		local h = assert(io.open(ADDON_DIR .. "/" .. f, "rb"))
		local src = h:read("*a")
		h:close()
		for k in src:gmatch('L%["(.-[^' .. BS .. BS .. '])"%]') do
			k = k:gsub(BS .. "n", "\n"):gsub(BS .. '"', '"')
			local t = ns.LT[k]
			if not (t and t[1] and t[2]) then missing[#missing + 1] = k
			elseif specs(t[1]) ~= specs(k) or specs(t[2]) ~= specs(k) then missing[#missing + 1] = "formato: " .. k end
		end
	end
	check("todo traducido", table.concat(missing, " | "), "")
end
`

func main() {
	if len(os.Args) != 2 {
		fmt.Println("uso: luatest <carpeta del addon>")
		os.Exit(2)
	}
	addon := os.Args[1]
	L := lua.NewState()
	defer L.Close()
	must(L.DoString(stubs))
	must(L.DoString(`ns = {}`))
	// Cada archivo del addon recibe (ADDON, ns), como en el juego, en el orden del TOC.
	files := []string{"Data/Key.lua", "Data/Index.lua", "Locale.lua", "Locale_T.lua", "Core.lua", "Widgets.lua", "Links.lua", "Search.lua", "Engine.lua", "Guide.lua", "Bridge.lua", "Float.lua", "Talents.lua", "VitrinaData.lua", "Vitrina.lua", "Bars.lua", "Settings.lua", "Window.lua"}
	src := L.NewTable()
	for _, f := range files {
		src.Append(lua.LString(f))
	}
	L.SetGlobal("SOURCES", src)
	L.SetGlobal("ADDON_DIR", lua.LString(addon))
	for _, f := range files {
		fn, err := L.LoadFile(filepath.Join(addon, f))
		must(err)
		L.Push(fn)
		L.Push(lua.LString("OrbeDeDalaran"))
		L.Push(L.GetGlobal("ns"))
		must(L.PCall(2, 0, nil))
		fmt.Println("carga ok:", f)
	}
	must(L.DoString(checks))
	fmt.Println("todo bien")
}

func must(err error) {
	if err != nil {
		fmt.Println("FALLA:", err)
		os.Exit(1)
	}
}

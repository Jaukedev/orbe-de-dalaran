-- Pestaña Teclas: una distribución recomendada de barras y teclas para tu clase, con vista
-- previa (íconos y teclas), editable (intercambiar botones, cambiar teclas) y aplicable al juego.
-- Lo más usado va en 1-5 y Q E R F (al lado de WASD), lo de cada tanto con Shift, y A/D
-- pasan a moverte de lado (giras con el mouse): el arreglo que recomiendan casi todas las
-- guías de teclas. Guarda lo que tenías antes: «Deshacer» o /orbe teclas deshacer lo devuelve.
-- Solo fuera de combate (el juego no deja mover barras ni teclas en combate).

local _, ns = ...
local L = ns.L
local B = {}
ns.Bars = B
local W = ns.Widgets

-- Barras: comando de tecla del juego, primera casilla de acción y nombre.
B.BARS = {
	{ id = "MAIN", cmd = "ACTIONBUTTON", first = 1, name = L["Barra principal: lo de siempre"] },
	{ id = "LEFT", cmd = "MULTIACTIONBAR1BUTTON", first = 61, name = L["Abajo a la izquierda: lo de cada tanto (con Mayús)"] },
	{ id = "RIGHT", cmd = "MULTIACTIONBAR2BUTTON", first = 49, name = L["Abajo a la derecha: utilidades y, al final, tu racial"] },
	{ id = "SIDE", cmd = "MULTIACTIONBAR3BUTTON", first = 25, name = L["A la derecha: para clic, sin tecla"] },
}
-- Comandos de la mascota (barra de mascota del juego, 10 botones); sin casillas que llenar
local PET = { id = "PET", cmd = "BONUSACTIONBUTTON", pet = true, name = L["Tu mascota: comandos (Alt + número)"] }
B.PET_ACTIONS = {
	{ L["Atacar"], "Ability_GhoulFrenzy" }, { L["Seguir"], "Ability_Tracking" }, { L["Quieto"], "Spell_Nature_TimeStop" },
	{ L["Habilidad 1 de la mascota"] }, { L["Habilidad 2 de la mascota"] }, { L["Habilidad 3 de la mascota"] }, { L["Habilidad 4 de la mascota"] },
	{ L["Agresivo"], "Ability_Racial_BloodRage" }, { L["Defensivo"], "Ability_Defend" }, { L["Pasivo"], "Ability_Seal" },
}
local PET_ICON = { HUNTER = "Ability_Hunter_BeastTraining", WARLOCK = "Spell_Shadow_SummonImp" }

-- Raciales: la de tu raza primero; las demás por si acaso (vale la primera que sepas)
local RACE = { Scourge = 7744, Tauren = 20549, Dwarf = 20594, Gnome = 20589, NightElf = 20580, Human = 20600,
	Orc = 20572, Troll = 20554, BloodElf = 28730, Draenei = 28880 }
local RACIALS = { 7744, 20549, 20594, 20589, 20580, 20600, 20572, 20554, 26296, 26297, 28730, 28880 }
local function racials()
	local mine = RACE[UnitRace and select(2, UnitRace("player")) or ""]
	local out = { mine }
	for _, id in ipairs(RACIALS) do if id ~= mine then out[#out + 1] = id end end
	return out
end

-- Por clase: los hechizos de cada barra (id de rango 1; una tabla = alternativas, vale la
-- primera que sepas; 0 = vacío). El botón 12 de abajo a la derecha es siempre tu racial.
-- pages: barras que reemplazan a la principal en una postura o forma {casilla, nombre, hechizos};
-- usan las teclas de la principal. pet: muestra los comandos de mascota.
-- Las casillas son fijas aunque aún no tengas el hechizo: la memoria de los dedos no cambia
-- cuando lo aprendes (vuelve a aplicar).
local WAR_BATTLE = { 78, 772, { 12294, 23881, 23922 }, 7384, 5308, 100, 1715, 6343, 7386, 6673, 845, 694 }
local DRUID_CAT = { 1082, 1822, 1079, 22568, 5221, 5217, 16857, 8998, 1850, { 9634, 5487 }, 5215, 783 }
B.CLASSES = {
	HUNTER = { pet = true,
		main = { 75, 3044, 1978, 2643, 19434, 2973, 1495, 1130, 5116, 136, 5384, 2974 },
		left = { 3045, 3034, 3043, 1510, { 19577, 19386 }, 781, 19306, 19503, 1499, 13809, 19263, 13795 },
		right = { 13813, 19801, 13165, 13163, 5118, 13159, { 19574, 19506 }, 883, 2641, 982, 6991 },
		side = { 20043, 1515, 1462, 1002, 1513, 1543, 20736, 13161 } },
	WARRIOR = {
		main = WAR_BATTLE,
		left = { 2457, 71, 2458, 2687, 1160, 5246, 12323, 12809, 12975, 12328, 12292, 1161 },
		right = { 20230, 871, 1719, 676, 72, 6552, 355 },
		pages = {
			{ 73, L["Postura de batalla (reemplaza a la principal; mismas teclas)"], WAR_BATTLE },
			{ 85, L["Postura defensiva (mismas teclas)"], { 78, 7386, { 23922, 12294, 23881 }, 6572, 2565, 355, 72, 1160, 676, 6673, 845, 871 } },
			{ 97, L["Postura rabiosa (mismas teclas)"], { 78, 1680, { 23881, 12294, 23922 }, 5308, 1464, 20252, 1715, 6552, 7386, 6673, 845, 18499 } },
		} },
	ROGUE = {
		main = { 1752, 2098, 5171, 53, { 16511, 14278, 14251 }, 1776, 1766, 408, 1966, 1943, 5277, 2983 },
		left = { 1784, 1856, 2094, 8647, 13750, 13877, 14177, 14185, 14251, 14278, 14183, 703 },
		right = { 2836, 1842, 1804, 1725, 6770, 921 },
		pages = { { 73, L["En sigilo (reemplaza a la principal; mismas teclas)"], { 1833, 8676, 703, 6770, 921, 1725, 14183, 408, 14177, 53, 5277, 2983 } } } },
	PRIEST = {
		main = { 585, 589, 8092, 5019, 17, 139, 2061, { 2060, 2054, 2050 }, 8122, 586, 527, { 15407, 14914 } },
		left = { 588, 1243, 976, 14752, 8129, 15487, 15286, 15473, 14751, 10060, 596, { 552, 528 } },
		right = { 2006, 605, 9484, 453, 2096, 1706, 724, 14914 } },
	MAGE = {
		main = { 116, 133, 2136, 5143, 5019, 122, 1953, 2139, 118, 120, 1449, 2948 },
		left = { 10, 2120, 11366, 11958, 11426, 1463, 12051, 12043, 12042, 11129, 11113, 12472 },
		right = { 1459, { 6117, 7302, 168 }, 6143, 543, 475, 604, 1008, 130, 5504, 587, 759 },
		side = { 3567, 3563, 3566, 3561, 3562, 3565 } },
	WARLOCK = { pet = true,
		main = { 686, 172, 980, 348, 5019, 689, 1454, 5782, 6789, 1120, 755, 5676 },
		left = { 5484, 710, 6229, 18265, 17962, 17877, 18288, 702, 704, 1714, 1490, 17862 },
		right = { { 706, 687 }, 5697, 6201, 693, 5740, 1949, 5138, 18708, 6353, 18220, 6366 },
		side = { 688, 697, 712, 691, 1098, 698, 5500, 2362, { 23161, 5784 }, 19028 } },
	SHAMAN = {
		main = { 403, 8042, 8050, 8056, { 17364, 421 }, 331, 8004, 1064, 370, 324, 2645, 3599 },
		left = { 8071, 8075, 2484, 8143, 8177, 8512, 8835, 5394, 5675, 8190, 1535, 8166 },
		right = { { 8232, 8024, 8017 }, 8033, 5730, 8170, 526, 2870, 16190, 16166, 16188, 2008, 556 },
		side = { 8017, 8024, 546, 131, 6196, 421 } },
	PALADIN = {
		main = { { 20375, 21084 }, 20271, 21082, { 20473, 879 }, 853, 635, 19750, 26573, 24275, { 642, 498 }, { 4987, 1152 }, 879 },
		left = { 20165, 20166, 20164, 633, 1022, 1044, 20925, 20066, 25780, 2812, 2878, 19752 },
		right = { 19740, 19742, 20217, 1038, 20911, 465, 7294, 19746, 7328, { 23214, 13819 }, 19876 },
		side = { 19888, 19891, 20218 } },
	DRUID = {
		main = { 5176, 8921, { 5570, 2912 }, 2912, 770, 5185, 774, 8936, 339, { 9634, 5487 }, 768, 783 },
		left = { 1126, 467, 22812, 29166, 16689, 2637, 2908, { 2893, 8946 }, 2782, 16914, 740, 17116 },
		right = { 20484, 18562, 24858, 1066, 18960 },
		pages = {
			{ 73, L["Forma felina (reemplaza a la principal; mismas teclas)"], DRUID_CAT },
			{ 85, L["Felina en sigilo (mismas teclas)"], { 9005, 6785, 5221, 1822, 1082, 5217, 0, 0, 1850, 0, 5215, 0 } },
			{ 97, L["Forma de oso (mismas teclas)"], { 6807, 779, 99, 6795, 5211, 5229, 16857, 16979, 22842, 5209, 768, 783 } },
		} },
}

-- Las barras de tu clase en orden: las 4 de siempre, las de posturas o formas y la de mascota
function B.Bars(class)
	local d = B.CLASSES[class]
	if not d then return nil end
	local out = { unpack(B.BARS) }
	for n, pg in ipairs(d.pages or {}) do
		out[#out + 1] = { id = "PAGE" .. n, first = pg[1], name = pg[2], page = true, spells = pg[3] }
	end
	if d.pet then out[#out + 1] = PET end
	return out
end
B.MOVE = { A = "STRAFELEFT", D = "STRAFERIGHT" }

-- Distribuciones de teclas: los mismos hechizos en los mismos botones, otras teclas.
-- keys[índice] (1-12 principal, 13-24 abajo izq., 25-36 abajo der.); la derecha va sin tecla,
-- las posturas usan las de la principal y la mascota Alt+1..0. move = A/D de lado.
local NUM = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local function numbers()
	local k = {}
	for i = 1, 12 do k[i], k[12 + i], k[24 + i] = NUM[i], "SHIFT-" .. NUM[i], "CTRL-" .. NUM[i] end
	return k
end
B.KEYSETS = {
	{ id = "wasd", name = L["Junto a WASD (recomendada)"], move = true,
		desc = L["Lo más usado en 1-5 y Q E R F T G; lo de cada tanto con Mayús; tu racial en H. A/D te mueven de lado y giras con el mouse."],
		keys = { "1", "2", "3", "4", "5", "Q", "E", "R", "F", "T", "G", "Z",
			"SHIFT-1", "SHIFT-2", "SHIFT-3", "SHIFT-4", "SHIFT-5", "SHIFT-Q", "SHIFT-E", "SHIFT-R", "SHIFT-F", "SHIFT-T", "SHIFT-G", "X",
			"C", "V", "SHIFT-Z", "SHIFT-X", "SHIFT-C", "SHIFT-V", "6", "7", "8", "9", "0", "H" } },
	{ id = "mouse", name = L["Teclado y mouse"], move = false,
		desc = L["Lo principal en 1-5 y en el mouse: clic de la rueda y botones laterales (con Mayús, lo de cada tanto). Q/E siguen moviéndote de lado."],
		keys = { "1", "2", "3", "4", "5", "BUTTON3", "BUTTON4", "BUTTON5", "F", "R", "T", "G",
			"SHIFT-1", "SHIFT-2", "SHIFT-3", "SHIFT-4", "SHIFT-5", "SHIFT-BUTTON3", "SHIFT-BUTTON4", "SHIFT-BUTTON5", "SHIFT-F", "SHIFT-R", "SHIFT-T", "SHIFT-G",
			"C", "V", "X", "Z", "SHIFT-C", "SHIFT-V", "6", "7", "8", "9", "0", "SHIFT-X" } },
	{ id = "numbers", name = L["Números (como viene el juego)"], move = false, keys = numbers(),
		desc = L["1 a = en la principal, Mayús+número abajo a la izquierda y Ctrl+número abajo a la derecha. No cambia cómo te mueves."] },
}

function B.Set()
	for _, k in ipairs(B.KEYSETS) do if k.id == ns.db.barsSet then return k end end
	return B.KEYSETS[1]
end

-- Elegir otra distribución: empieza de cero con sus teclas (tus cambios se borran)
function B.ChooseSet(id)
	ns.db.barsSet = id
	ns.db.barsMove = B.Set().move
	B.Reset()
end

-- La API moderna primero (en Forever PickupSpell/GetSpellInfo sueltas ya no existen)
local function spellName(id)
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	return GetSpellInfo and (GetSpellInfo(id))
end
local function spellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture and GetSpellTexture(id)
end
local function pickupSpell(id) local fn = (C_Spell and C_Spell.PickupSpell) or PickupSpell; if fn then fn(id) end end
local function pickupItem(id) local fn = (C_Item and C_Item.PickupItem) or PickupItem; if fn then fn(id) end end

local function store()
	local who = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
	ns.db.bars = ns.db.bars or {}         -- copia de lo que había, para deshacer
	ns.db.barsLayout = ns.db.barsLayout or {} -- tu distribución editada
	return who
end

local function ids(v)
	if type(v) == "table" then return { unpack(v) } end
	return (v and v ~= 0) and { v } or {}
end

-- La distribución de tu clase: filas { bar, i, key, ids } (todas las barras de tu clase), la
-- tuya si la editaste. nil si no hay para tu clase.
function B.Layout(class)
	local who = store()
	local mine = ns.db.barsLayout[who]
	if mine and mine.v == 2 and mine.class == class then return mine end
	local d = B.CLASSES[class]
	if not d then return nil end
	local keys = B.Set().keys
	local lists = { MAIN = d.main, LEFT = d.left, RIGHT = d.right, SIDE = d.side }
	local out = { v = 2, class = class }
	for _, bar in ipairs(B.Bars(class)) do
		local list = bar.spells or lists[bar.id] or {}
		for i = 1, bar.pet and 10 or 12 do
			local n = #out + 1
			local key
			if bar.pet then key = "ALT-" .. (i % 10) elseif not bar.page then key = keys[n] end
			out[n] = { bar.id, i, key, (bar.id == "RIGHT" and i == 12) and racials() or ids(list[i]) }
		end
	end
	return out
end

-- Editar: se guarda como tuya desde el primer cambio.
local function editable(class)
	local who = store()
	ns.db.barsLayout[who] = B.Layout(class)
	return ns.db.barsLayout[who]
end

-- Intercambiar los hechizos de dos botones (las teclas se quedan en su lugar)
function B.Swap(class, a, b)
	local l = editable(class)
	if l[a][1] == "PET" or l[b][1] == "PET" then return false, L["los comandos de mascota no se mueven"] end
	l[a][4], l[b][4] = l[b][4], l[a][4]
	return true
end

-- Poner una tecla a un botón; si otro la tenía, se la cambia por la vieja de este.
function B.SetKey(class, row, key)
	local l = editable(class)
	if l[row][1]:find("^PAGE") then return false, L["en esta barra van las teclas de la principal: cámbiala ahí"] end
	for _, r in ipairs(l) do if key and r[3] == key and r ~= l[row] then r[3] = l[row][3] end end
	l[row][3] = key
	return true
end

function B.Reset()
	local who = store()
	ns.db.barsLayout[who] = nil
end

function B.UseMove()
	if ns.db.barsMove == nil then ns.db.barsMove = B.Set().move end
	return ns.db.barsMove
end

-- Los hechizos que sabes: nombre -> id del rango más alto (el libro va de menor a mayor rango).
function B.Known()
	local out = {}
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		for t = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local line = C_SpellBook.GetSpellBookSkillLineInfo(t)
			for i = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
				local it = C_SpellBook.GetSpellBookItemInfo(i, bank)
				if it and it.spellID and it.name and not it.isPassive then out[it.name] = it.spellID end
			end
		end
	else
		local book = BOOKTYPE_SPELL or "spell"
		for t = 1, GetNumSpellTabs() do
			local _, _, offset, n = GetSpellTabInfo(t)
			for i = offset + 1, offset + n do
				local name = GetSpellBookItemName(i, book)
				local _, id = GetSpellBookItemInfo(i, book)
				if name and id then out[name] = id end
			end
		end
	end
	return out
end

-- El plan: { { bar, slot, key, command, spell, base, name, pet }, ... } (spell nil = aún no lo
-- sabes; slot nil = comando de mascota; command nil = postura, usa las teclas de la principal)
function B.Plan(class)
	local layout = B.Layout(class)
	if not layout then return nil end
	local bars = {}
	for _, b in ipairs(B.Bars(class)) do bars[b.id] = b end
	local known, out = B.Known(), {}
	for _, row in ipairs(layout) do
		local bar, i, key, list = bars[row[1]], row[2], row[3], row[4]
		local p = { bar = bar.id, key = key, command = bar.cmd and (bar.cmd .. i) }
		if bar.pet then
			local a = B.PET_ACTIONS[i]
			p.name, p.pet = a[1], "Interface\\Icons\\" .. (a[2] or PET_ICON[class] or "Ability_Hunter_BeastTraining")
		else
			p.slot, p.base = bar.first + i - 1, list[1]
			p.name = p.base and spellName(p.base)
			if bar.page then p.key = layout[i][3] end -- la tecla del mismo botón de la principal
			for _, id in ipairs(list) do
				local name = spellName(id)
				if name and known[name] then p.spell, p.name = known[name], name; break end
			end
		end
		out[#out + 1] = p
	end
	return out
end

-- Lo que había en una casilla, para poder devolverlo
local function saveSlot(slot)
	local kind, id = GetActionInfo(slot)
	return kind and { kind, id } or false
end

local function putBack(slot, old)
	ClearCursor()
	if old and old[1] == "spell" then pickupSpell(old[2])
	elseif old and old[1] == "item" then pickupItem(old[2])
	elseif old and old[1] == "macro" then PickupMacro(old[2])
	else PickupAction(slot); ClearCursor(); return end
	PlaceAction(slot)
	ClearCursor()
end

-- Barras apagadas en las opciones del juego (no las prendemos desde el addon: tocar esas
-- opciones desde un addon "contamina" las barras de Blizzard y fallan al entrar en combate)
local FRAMES = { LEFT = "MultiBarBottomLeft", RIGHT = "MultiBarBottomRight", SIDE = "MultiBarRight" }
function B.HiddenBars()
	local out = {}
	for _, bar in ipairs(B.BARS) do
		local f = FRAMES[bar.id] and _G[FRAMES[bar.id]]
		if f and not f:IsShown() then out[#out + 1] = bar.name:match("^[^:]+") end
	end
	return out
end

-- -> true, hechizos puestos, hechizos que sabes | false, motivo
function B.Apply()
	if InCombatLockdown() then return false, L["no se puede en combate"] end
	if GetCursorInfo and GetCursorInfo() then return false, L["suelta primero lo que tienes en el cursor"] end
	local _, class = UnitClass("player")
	local plan = B.Plan(class)
	if not plan then return false, L["todavía no tengo una distribución para tu clase"] end
	local who = store()
	local db = ns.db.bars
	local fresh = not db[who]
	local backup = db[who] or { slots = {}, keys = {} } -- si ya había copia, se queda la original
	local function keepKey(k) if fresh and backup.keys[k] == nil then backup.keys[k] = GetBindingAction(k) or "" end end
	local placed, want = 0, 0
	for _, p in ipairs(plan) do
		if p.spell and p.slot then
			want = want + 1
			if fresh and backup.slots[p.slot] == nil then backup.slots[p.slot] = saveSlot(p.slot) end
			ClearCursor()
			pickupSpell(p.spell)
			PlaceAction(p.slot)
			ClearCursor() -- lo que estaba ahí se suelta (queda en la copia)
			if select(2, GetActionInfo(p.slot)) == p.spell then placed = placed + 1 end
		end
		if p.key and p.command then keepKey(p.key); SetBinding(p.key, p.command) end
	end
	if B.UseMove() then for k, cmd in pairs(B.MOVE) do keepKey(k); SetBinding(k, cmd) end end
	db[who] = backup
	SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
	return true, placed, want
end

function B.Undo()
	if InCombatLockdown() then return false, L["no se puede en combate"] end
	local who = store()
	local backup = ns.db.bars[who]
	if not backup then return false, L["no hay nada que deshacer"] end
	for slot, old in pairs(backup.slots) do putBack(slot, old) end
	for k, cmd in pairs(backup.keys) do
		if cmd == "" then SetBinding(k) else SetBinding(k, cmd) end
	end
	SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
	ns.db.bars[who] = nil
	return true
end

-- La pestaña -------------------------------------------------------------------------

local SIZE, GAP = 36, 4
local pane, cells, status, moveBtn, pickA, capture, catcher, setBtns, setDesc = nil, {}, nil, nil, nil, nil, nil, {}, nil

local function say(msg, bad) status:SetText((bad and "|cffff6060" or "|cffd9c2ff") .. msg .. "|r") end
local function myClass() return select(2, UnitClass("player")) end
-- Nombres de teclas: largo para leer, corto para la esquina del botón
local MOUSE = { BUTTON3 = L["Clic de la rueda"], BUTTON4 = L["Mouse 4"], BUTTON5 = L["Mouse 5"], MOUSEWHEELUP = L["Rueda arriba"], MOUSEWHEELDOWN = L["Rueda abajo"] }
local MOUSE_SHORT = { BUTTON3 = "M3", BUTTON4 = "M4", BUTTON5 = "M5", MOUSEWHEELUP = "RA", MOUSEWHEELDOWN = "RB" }
local function split(key) local base = key:match("([^%-]+)$") or "-"; return key:sub(1, #key - #base), base end
local function long(key)
	if not key then return L["sin tecla"] end
	local mods, base = split(key)
	return mods:gsub("SHIFT%-", "Mayús+"):gsub("CTRL%-", "Ctrl+"):gsub("ALT%-", "Alt+") .. (MOUSE[base] or base)
end
B.KeyName = long
local function short(key)
	if not key then return "" end
	local mods, base = split(key)
	return mods:gsub("SHIFT%-", "S-"):gsub("CTRL%-", "C-"):gsub("ALT%-", "A-") .. (MOUSE_SHORT[base] or base)
end

function B.Refresh()
	if not pane then return end
	local plan = B.Plan(myClass())
	for i, c in ipairs(cells) do
		local p = plan and plan[i]
		local icon = p and (p.pet or p.base and spellIcon(p.spell or p.base))
		c.icon:SetTexture(icon or "Interface\\Buttons\\UI-Quickslot2")
		c.icon:SetDesaturated(p and p.base and not p.spell or false)
		c.icon:SetAlpha(p and (p.pet and 1 or p.base and (p.spell and 1 or 0.45)) or 0.6)
		c.key:SetText(p and short(p.key) or "")
		c.sel:SetShown(pickA == i or capture == i)
		c.plan = p
	end
	moveBtn:SetLabel((B.UseMove() and "|cff40ff40[x]|r" or "[  ]") .. L[" A y D: moverte de lado"])
	local set = B.Set()
	for _, b in ipairs(setBtns) do b:SetLabel(b.set == set and (L["|cff40ff40» |r"] .. b.set.name) or b.set.name) end
	setDesc:SetText(set.desc)
	catcher:SetShown(capture ~= nil)
end

local function tip(c)
	local p = c.plan
	GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
	if p and p.pet then GameTooltip:SetText(p.name, 1, 1, 1); GameTooltip:AddLine(L["Comando de tu mascota (su barra aparece cuando la tienes)."], 0.8, 0.8, 0.8, true)
	elseif p and p.base and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(p.spell or p.base)
	else GameTooltip:SetText(L["Vacío"], 1, 1, 1) end
	if p and p.base and not p.spell then GameTooltip:AddLine(L["Aún no lo sabes: el lugar queda guardado para cuando lo aprendas."], 1, 0.6, 0.25, true) end
	GameTooltip:AddLine(L["Tecla: "] .. long(p and p.key), 1, 0.82, 0)
	if p and not p.pet then GameTooltip:AddLine(L["Clic: elegir y luego clic en otro para intercambiarlos"], 0.6, 0.8, 1, true) end
	if p and p.command then GameTooltip:AddLine(L["Clic derecho: cambiar su tecla"], 0.6, 0.8, 1, true)
	elseif p then GameTooltip:AddLine(L["Usa la tecla del mismo botón de la barra principal."], 0.6, 0.8, 1, true) end
	GameTooltip:Show()
end

local function onCell(i, button)
	local p = cells[i].plan
	if button == "RightButton" then
		if p and not p.command then say(L["En esta barra van las teclas de la principal: cámbiala ahí."], true)
		else capture, pickA = i, nil end
	elseif pickA and pickA ~= i then
		local ok, why = B.Swap(myClass(), pickA, i)
		pickA = nil
		say(ok and L["Intercambiados. Pulsa «Aplicar en el juego» cuando te guste."] or ("No: " .. why .. "."), not ok)
	elseif p and p.pet then
		say(L["Los comandos de mascota van fijos; con clic derecho le cambias la tecla."])
	else
		pickA = pickA ~= i and i or nil
		if pickA then say(L["Ahora clic en el botón con el que lo quieres intercambiar."]) end
	end
	B.Refresh()
end

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

-- Captura de la tecla nueva (la pestaña toma el teclado solo mientras esperas la tecla)
function B.KeyPressed(key)
	if not capture or MODIFIERS[key] then return false end
	if key == "ESCAPE" then say(L["Sin cambios."])
	else
		local full = key
		if key ~= "BACKSPACE" then
			if IsAltKeyDown and IsAltKeyDown() then full = "ALT-" .. full end
			if IsControlKeyDown and IsControlKeyDown() then full = "CTRL-" .. full end
			if IsShiftKeyDown and IsShiftKeyDown() then full = "SHIFT-" .. full end
		end
		B.SetKey(myClass(), capture, key ~= "BACKSPACE" and full or nil)
		say(key == "BACKSPACE" and L["Ese botón queda sin tecla."] or (L["Tecla puesta: "] .. long(full) .. "."))
	end
	capture = nil
	B.Refresh()
	return true
end

function B.Build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	pane = f
	local intro = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	intro:SetPoint("TOPLEFT", 12, -10)
	intro:SetPoint("TOPRIGHT", -12, -10)
	intro:SetJustifyH("LEFT")
	local _, className = UnitClass("player")
	intro:SetText((L["|cffffd200Barras y teclas para tu %s.|r Elige una distribución, mírala y cámbiala a tu gusto: "] ..
		L["clic para intercambiar dos botones, clic derecho para cambiar la tecla (también la rueda y los botones del mouse). "] ..
		L["Los grises aún no los sabes."]):format((className or "clase"):lower()))

	for k, set in ipairs(B.KEYSETS) do
		local b = W.OrbButton(f, set.name, 236, 24, function()
			B.ChooseSet(set.id); pickA, capture = nil, nil
			say(L["Distribución «"] .. set.name .. L["». Pulsa «Aplicar en el juego» para usarla."])
			B.Refresh()
		end)
		b:SetPoint("TOPLEFT", 12 + (k - 1) * 242, -48)
		b.set, b.tip = set, set.desc
		setBtns[k] = b
	end
	setDesc = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	setDesc:SetPoint("TOPLEFT", 14, -76)
	setDesc:SetPoint("TOPRIGHT", -14, -76)
	setDesc:SetJustifyH("LEFT")

	-- las barras de tu clase (con posturas o formas y mascota pueden ser 8): con desplazamiento
	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -92)
	scroll:SetPoint("BOTTOMRIGHT", -30, 68)
	local rows = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(rows)
	local y, index = -4, 0
	for _, bar in ipairs(B.Bars(myClass()) or B.BARS) do
		local label = rows:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		label:SetPoint("TOPLEFT", 14, y)
		label:SetText(bar.name)
		for i = 1, bar.pet and 10 or 12 do
			local c = CreateFrame("Button", nil, rows)
			c:SetSize(SIZE, SIZE)
			c:SetPoint("TOPLEFT", 14 + (i - 1) * (SIZE + GAP), y - 14)
			c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			c.bg = c:CreateTexture(nil, "BACKGROUND")
			c.bg:SetPoint("TOPLEFT", -2, 2)
			c.bg:SetPoint("BOTTOMRIGHT", 2, -2)
			c.bg:SetColorTexture(0.35, 0.25, 0.5, 0.8)
			c.icon = c:CreateTexture(nil, "ARTWORK")
			c.icon:SetAllPoints()
			c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			c.sel = c:CreateTexture(nil, "OVERLAY")
			c.sel:SetPoint("TOPLEFT", -6, 6)
			c.sel:SetPoint("BOTTOMRIGHT", 6, -6)
			c.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
			c.sel:SetBlendMode("ADD")
			c.key = c:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
			c.key:SetPoint("TOPRIGHT", -2, -3)
			c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
			index = index + 1
			local n = index
			c:SetScript("OnClick", function(_, btn) onCell(n, btn) end)
			c:SetScript("OnEnter", tip)
			c:SetScript("OnLeave", function() GameTooltip:Hide() end)
			cells[n] = c
		end
		y = y - SIZE - 24
	end
	rows:SetSize(14 + 12 * (SIZE + GAP), -y)

	local apply = W.OrbButton(f, L["Aplicar en el juego"], 170, 30, function()
		local ok, done, placed, want = pcall(B.Apply)
		if not ok then say(L["Algo falló: "] .. tostring(done), true)
		elseif not done then say(L["No pude: "] .. tostring(placed) .. ".", true)
		elseif placed < want then say((L["Puse %d de %d hechizos; los demás no entraron (¿barra bloqueada?). Las teclas sí quedaron."]):format(placed, want), true)
		else say((L["Listo: %d hechizos en su lugar y teclas guardadas. ¿No te gusta? «Deshacer»."]):format(placed)) end
		local off = ok and done and B.HiddenBars() or {}
		if #off > 0 then
			say((L["Hechizos y teclas puestos, pero tienes apagadas: %s. Préndelas en Opciones > Barras de acción."]):format(table.concat(off, ", ")), true)
		end
		B.Refresh()
	end)
	apply:SetPoint("BOTTOMLEFT", 12, 30)
	apply.tip = L["Pone cada hechizo en su botón y las teclas. Guarda lo que tenías para poder deshacerlo."]
	local undo = W.OrbButton(f, L["Deshacer"], 100, 30, function()
		local ok, why = B.Undo()
		say(ok and L["Barras y teclas como estaban antes."] or (L["No pude: "] .. tostring(why) .. "."), not ok)
	end)
	undo:SetPoint("LEFT", apply, "RIGHT", 6, 0)
	undo.tip = L["Devuelve las barras y teclas a como estaban antes de aplicar"]
	local reset = W.OrbButton(f, L["Quitar mis cambios"], 170, 30, function()
		B.Reset(); pickA, capture = nil, nil
		say(L["De vuelta a la distribución elegida, sin tus cambios (el juego no cambia hasta que apliques)."])
		B.Refresh()
	end)
	reset:SetPoint("LEFT", undo, "RIGHT", 6, 0)
	moveBtn = W.OrbButton(f, "", 190, 30, function() ns.db.barsMove = not B.UseMove(); B.Refresh() end)
	moveBtn:SetPoint("LEFT", reset, "RIGHT", 6, 0)
	moveBtn.tip = L["Lo más cómodo: A y D te mueven de lado y giras con el mouse. Las flechas siguen girando."]

	status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("BOTTOMLEFT", 14, 10)
	status:SetPoint("BOTTOMRIGHT", -14, 10)
	status:SetJustifyH("LEFT")

	-- Esperando la tecla nueva: una capa encima toma el teclado, los botones del mouse y la rueda
	catcher = CreateFrame("Button", nil, f)
	catcher:SetAllPoints()
	catcher:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
	local shade = catcher:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.75)
	local ask = catcher:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	ask:SetPoint("CENTER")
	ask:SetText(L["Pulsa la tecla nueva o un botón del mouse\n|cffd9c2ff(clic de la rueda, rueda arriba/abajo, botones laterales; con Mayús o Ctrl si quieres)|r\n\n|cff9d9d9dRetroceso: sin tecla · Esc: cancelar|r"])
	catcher:RegisterForClicks("AnyUp")
	catcher:EnableMouseWheel(true)
	catcher:EnableKeyboard(true)
	local BUTTONS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
	catcher:SetScript("OnClick", function(_, btn)
		if BUTTONS[btn] then B.KeyPressed(BUTTONS[btn])
		else capture = nil; say(L["Clic izquierdo y derecho no se usan: son para jugar. Prueba de nuevo con otra tecla."]); B.Refresh() end
	end)
	catcher:SetScript("OnMouseWheel", function(_, d) B.KeyPressed(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
	catcher:SetScript("OnKeyDown", function(self, key)
		local mine = B.KeyPressed(key)
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(not mine) end
	end)
	catcher:Hide()
	f:SetScript("OnShow", B.Refresh)
	f:SetScript("OnHide", function() pickA, capture = nil, nil end)
	if not B.Layout(myClass()) then say(L["Todavía no tengo una distribución para tu clase."], true) end
	B.Refresh()
	return f
end

ns.Command("teclas", function(rest)
	if rest == "deshacer" then
		local ok, why = B.Undo()
		ns.Print(ok and L["Barras y teclas como estaban antes."] or (L["No pude: %s."]):format(why))
		return
	end
	ns.Window.Show(); ns.Window.Tab(4)
end, L["tus barras y teclas recomendadas, con vista previa (deshacer: /orbe teclas deshacer)"])

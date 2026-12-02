-- Pestaña Teclas: una distribución recomendada de barras y teclas para tu clase, con vista
-- previa (íconos y teclas), editable (intercambiar botones, cambiar teclas) y aplicable al juego.
-- Lo más usado va en 1-5 y Q E R F (al lado de WASD), lo de cada tanto con Shift, y A/D
-- pasan a moverte de lado (giras con el mouse): el arreglo que recomiendan casi todas las
-- guías de teclas. Guarda lo que tenías antes: «Deshacer» o /orbe teclas deshacer lo devuelve.
-- Solo fuera de combate (el juego no deja mover barras ni teclas en combate).

local _, ns = ...
local B = {}
ns.Bars = B
local W = ns.Widgets

-- Barras: comando de tecla del juego, primera casilla de acción y nombre.
B.BARS = {
	{ id = "MAIN", cmd = "ACTIONBUTTON", first = 1, name = "Barra principal: lo de siempre" },
	{ id = "LEFT", cmd = "MULTIACTIONBAR1BUTTON", first = 61, name = "Abajo a la izquierda: lo de cada tanto (con Shift)" },
	{ id = "RIGHT", cmd = "MULTIACTIONBAR2BUTTON", first = 49, name = "Abajo a la derecha: trampas, aspectos y mascota" },
	{ id = "SIDE", cmd = "MULTIACTIONBAR3BUTTON", first = 25, name = "A la derecha: para clic, sin tecla" },
}
local BAR = {}
for i, b in ipairs(B.BARS) do BAR[b.id] = b; b.index = i end

-- Cada fila: barra, botón (1-12), tecla (nil = sin tecla) y hechizos (id de rango 1; el
-- primero que sepas). Las casillas son fijas aunque aún no tengas el hechizo: así la memoria
-- de los dedos no cambia cuando lo aprendes (vuelve a aplicar).
B.LAYOUTS = {
	HUNTER = {
		{ "MAIN", 1, "1", { 75 } },             -- Disparo automático
		{ "MAIN", 2, "2", { 3044 } },           -- Disparo Arcano
		{ "MAIN", 3, "3", { 1978 } },           -- Picadura de serpiente
		{ "MAIN", 4, "4", { 2643 } },           -- Disparo múltiple
		{ "MAIN", 5, "5", { 19434 } },          -- Disparo apuntado (talento)
		{ "MAIN", 6, "Q", { 2973 } },           -- Golpe de raptor
		{ "MAIN", 7, "E", { 1495 } },           -- Mordedura de mangosta
		{ "MAIN", 8, "R", { 1130 } },           -- Marca del cazador
		{ "MAIN", 9, "F", { 5116 } },           -- Disparo de conmoción
		{ "MAIN", 10, "T", { 136 } },           -- Aliviar mascota
		{ "MAIN", 11, "G", { 5384 } },          -- Fingir muerte
		{ "MAIN", 12, "Z", { 2974 } },          -- Cortar alas
		{ "LEFT", 1, "SHIFT-1", { 3045 } },     -- Fuego rápido
		{ "LEFT", 2, "SHIFT-2", { 3034 } },     -- Picadura de víbora
		{ "LEFT", 3, "SHIFT-3", { 3043 } },     -- Picadura de escórpido
		{ "LEFT", 4, "SHIFT-4", { 1510 } },     -- Descarga
		{ "LEFT", 5, "SHIFT-5", { 19577, 19386 } }, -- Intimidación o Picadura de dracoleón (talentos)
		{ "LEFT", 6, "SHIFT-Q", { 781 } },      -- Separación
		{ "LEFT", 7, "SHIFT-E", { 19306 } },    -- Contraataque (talento)
		{ "LEFT", 8, "SHIFT-R", { 19503 } },    -- Disparo de dispersión (talento)
		{ "LEFT", 9, "SHIFT-F", { 1499 } },     -- Trampa congelante
		{ "LEFT", 10, "SHIFT-T", { 13809 } },   -- Trampa de escarcha
		{ "LEFT", 11, "SHIFT-G", { 19263 } },   -- Disuasión (talento)
		{ "LEFT", 12, "X", { 13795 } },         -- Trampa de inmolación
		{ "RIGHT", 1, "C", { 13813 } },         -- Trampa explosiva
		{ "RIGHT", 2, "V", { 19801 } },         -- Disparo tranquilizante
		{ "RIGHT", 3, "SHIFT-Z", { 13165 } },   -- Aspecto del halcón
		{ "RIGHT", 4, "SHIFT-X", { 13163 } },   -- Aspecto del mono
		{ "RIGHT", 5, "SHIFT-C", { 5118 } },    -- Aspecto del guepardo
		{ "RIGHT", 6, "SHIFT-V", { 13159 } },   -- Aspecto de la manada
		{ "RIGHT", 7, "6", { 19574, 19506 } },  -- Cólera de las bestias o Aura de disparo certero (talentos)
		{ "RIGHT", 8, "7", { 883 } },           -- Llamar a mascota
		{ "RIGHT", 9, "8", { 2641 } },          -- Retirar mascota
		{ "RIGHT", 10, "9", { 982 } },          -- Revivir mascota
		{ "RIGHT", 11, "0", { 6991 } },         -- Alimentar mascota
		{ "RIGHT", 12, nil, { 20043 } },        -- Aspecto de lo salvaje
		{ "SIDE", 1, nil, { 1515 } },           -- Domesticar bestia
		{ "SIDE", 2, nil, { 1462 } },           -- Saber de bestias
		{ "SIDE", 3, nil, { 1002 } },           -- Ojos de la bestia
		{ "SIDE", 4, nil, { 1513 } },           -- Asustar bestia
		{ "SIDE", 5, nil, { 1543 } },           -- Bengala
		{ "SIDE", 6, nil, { 20736 } },          -- Disparo de distracción
		{ "SIDE", 7, nil, { 13161 } },          -- Aspecto de la bestia
	},
}
-- shortcut: solo cazador por ahora; para otra clase, agregar su tabla en B.LAYOUTS
B.MOVE = { A = "STRAFELEFT", D = "STRAFERIGHT" }

-- Distribuciones de teclas: los mismos hechizos en los mismos botones, otras teclas.
-- keys[índice] (1-12 principal, 13-24 abajo izq., 25-36 abajo der., 37-48 derecha);
-- sin keys = las de B.LAYOUTS. move = A/D de lado.
local NUM = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local function numbers()
	local k = {}
	for i = 1, 12 do k[i], k[12 + i], k[24 + i] = NUM[i], "SHIFT-" .. NUM[i], "CTRL-" .. NUM[i] end
	return k
end
B.KEYSETS = {
	{ id = "wasd", name = "Junto a WASD (recomendada)", move = true,
		desc = "Lo más usado en 1-5 y Q E R F T G; lo de cada tanto con Mayús. A/D te mueven de lado y giras con el mouse." },
	{ id = "mouse", name = "Teclado y mouse", move = false,
		desc = "Lo principal en 1-5 y en el mouse: clic de la rueda y botones laterales (con Mayús, lo de cada tanto). Q/E siguen moviéndote de lado.",
		keys = { "1", "2", "3", "4", "5", "BUTTON3", "BUTTON4", "BUTTON5", "F", "R", "T", "G",
			"SHIFT-1", "SHIFT-2", "SHIFT-3", "SHIFT-4", "SHIFT-5", "SHIFT-BUTTON3", "SHIFT-BUTTON4", "SHIFT-BUTTON5", "SHIFT-F", "SHIFT-R", "SHIFT-T", "SHIFT-G",
			"C", "V", "X", "Z", "SHIFT-C", "SHIFT-V", "6", "7", "8", "9", "0", "SHIFT-X" } },
	{ id = "numbers", name = "Números (como viene el juego)", move = false, keys = numbers(),
		desc = "1 a = en la principal, Mayús+número abajo a la izquierda y Ctrl+número abajo a la derecha. No cambia cómo te mueves." },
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

-- La distribución de tu clase: 48 filas { bar, i, key, ids } (las 4 barras completas), la
-- tuya si la editaste. nil si no hay para tu clase.
function B.Layout(class)
	local who = store()
	local mine = ns.db.barsLayout[who]
	if mine then return mine end
	local base = B.LAYOUTS[class]
	if not base then return nil end
	local at, keys = {}, B.Set().keys
	for _, r in ipairs(base) do at[r[1] .. r[2]] = r end
	local out = {}
	for _, bar in ipairs(B.BARS) do
		for i = 1, 12 do
			local r = at[bar.id .. i]
			local key = r and r[3]
			if keys then key = keys[#out + 1] end
			out[#out + 1] = { bar.id, i, key, r and { unpack(r[4]) } or {} }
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
	l[a][4], l[b][4] = l[b][4], l[a][4]
end

-- Poner una tecla a un botón; si otro la tenía, se la cambia por la vieja de este.
function B.SetKey(class, row, key)
	local l = editable(class)
	for _, r in ipairs(l) do if key and r[3] == key and r ~= l[row] then r[3] = l[row][3] end end
	l[row][3] = key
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

-- El plan: { { slot, key, command, spell, base, name }, ... } (spell nil = aún no lo sabes)
function B.Plan(class)
	local layout = B.Layout(class)
	if not layout then return nil end
	local known, out = B.Known(), {}
	for _, row in ipairs(layout) do
		local bar, i, key, ids = BAR[row[1]], row[2], row[3], row[4]
		local p = { slot = bar.first + i - 1, key = key, command = bar.cmd .. i, base = ids[1], name = ids[1] and spellName(ids[1]) }
		for _, id in ipairs(ids) do
			local name = spellName(id)
			if name and known[name] then p.spell, p.name = known[name], name; break end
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
	if InCombatLockdown() then return false, "no se puede en combate" end
	if GetCursorInfo and GetCursorInfo() then return false, "suelta primero lo que tienes en el cursor" end
	local _, class = UnitClass("player")
	local plan = B.Plan(class)
	if not plan then return false, "todavía no tengo una distribución para tu clase" end
	local who = store()
	local db = ns.db.bars
	local fresh = not db[who]
	local backup = db[who] or { slots = {}, keys = {} } -- si ya había copia, se queda la original
	local function keepKey(k) if fresh and backup.keys[k] == nil then backup.keys[k] = GetBindingAction(k) or "" end end
	local placed, want = 0, 0
	for _, p in ipairs(plan) do
		if p.spell then
			want = want + 1
			if fresh and backup.slots[p.slot] == nil then backup.slots[p.slot] = saveSlot(p.slot) end
			ClearCursor()
			pickupSpell(p.spell)
			PlaceAction(p.slot)
			ClearCursor() -- lo que estaba ahí se suelta (queda en la copia)
			if select(2, GetActionInfo(p.slot)) == p.spell then placed = placed + 1 end
		end
		if p.key then keepKey(p.key); SetBinding(p.key, p.command) end
	end
	if B.UseMove() then for k, cmd in pairs(B.MOVE) do keepKey(k); SetBinding(k, cmd) end end
	db[who] = backup
	SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
	return true, placed, want
end

function B.Undo()
	if InCombatLockdown() then return false, "no se puede en combate" end
	local who = store()
	local backup = ns.db.bars[who]
	if not backup then return false, "no hay nada que deshacer" end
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
local MOUSE = { BUTTON3 = "Clic de la rueda", BUTTON4 = "Mouse 4", BUTTON5 = "Mouse 5", MOUSEWHEELUP = "Rueda arriba", MOUSEWHEELDOWN = "Rueda abajo" }
local MOUSE_SHORT = { BUTTON3 = "M3", BUTTON4 = "M4", BUTTON5 = "M5", MOUSEWHEELUP = "RA", MOUSEWHEELDOWN = "RB" }
local function split(key) local base = key:match("([^%-]+)$") or "-"; return key:sub(1, #key - #base), base end
local function long(key)
	if not key then return "sin tecla" end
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
		local icon = p and p.base and spellIcon(p.spell or p.base)
		c.icon:SetTexture(icon or "Interface\\Buttons\\UI-Quickslot2")
		c.icon:SetDesaturated(p and p.base and not p.spell or false)
		c.icon:SetAlpha(p and p.base and (p.spell and 1 or 0.45) or 0.6)
		c.key:SetText(p and short(p.key) or "")
		c.sel:SetShown(pickA == i or capture == i)
		c.plan = p
	end
	moveBtn:SetLabel((B.UseMove() and "|cff40ff40[x]|r" or "[  ]") .. " A y D: moverte de lado")
	local set = B.Set()
	for _, b in ipairs(setBtns) do b:SetLabel(b.set == set and ("|cff40ff40» |r" .. b.set.name) or b.set.name) end
	setDesc:SetText(set.desc)
	catcher:SetShown(capture ~= nil)
end

local function tip(c)
	local p = c.plan
	GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
	if p and p.base and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(p.spell or p.base)
	else GameTooltip:SetText("Vacío", 1, 1, 1) end
	if p and p.base and not p.spell then GameTooltip:AddLine("Aún no lo sabes: el lugar queda guardado para cuando lo aprendas.", 1, 0.6, 0.25, true) end
	GameTooltip:AddLine("Tecla: " .. long(p and p.key), 1, 0.82, 0)
	GameTooltip:AddLine("Clic: elegir y luego clic en otro para intercambiarlos", 0.6, 0.8, 1, true)
	GameTooltip:AddLine("Clic derecho: cambiar su tecla", 0.6, 0.8, 1, true)
	GameTooltip:Show()
end

local function onCell(i, button)
	if button == "RightButton" then
		capture, pickA = i, nil
	elseif pickA and pickA ~= i then
		B.Swap(myClass(), pickA, i)
		pickA = nil
		say("Intercambiados. Pulsa «Aplicar en el juego» cuando te guste.")
	else
		pickA = pickA ~= i and i or nil
		if pickA then say("Ahora clic en el botón con el que lo quieres intercambiar.") end
	end
	B.Refresh()
end

local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

-- Captura de la tecla nueva (la pestaña toma el teclado solo mientras esperas la tecla)
function B.KeyPressed(key)
	if not capture or MODIFIERS[key] then return false end
	if key == "ESCAPE" then say("Sin cambios.")
	else
		local full = key
		if key ~= "BACKSPACE" then
			if IsAltKeyDown and IsAltKeyDown() then full = "ALT-" .. full end
			if IsControlKeyDown and IsControlKeyDown() then full = "CTRL-" .. full end
			if IsShiftKeyDown and IsShiftKeyDown() then full = "SHIFT-" .. full end
		end
		B.SetKey(myClass(), capture, key ~= "BACKSPACE" and full or nil)
		say(key == "BACKSPACE" and "Ese botón queda sin tecla." or ("Tecla puesta: " .. long(full) .. "."))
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
	intro:SetText(("|cffffd200Barras y teclas para tu %s.|r Elige una distribución, mírala y cámbiala a tu gusto: " ..
		"clic para intercambiar dos botones, clic derecho para cambiar la tecla (también la rueda y los botones del mouse). " ..
		"Los grises aún no los sabes."):format((className or "clase"):lower()))

	for k, set in ipairs(B.KEYSETS) do
		local b = W.OrbButton(f, set.name, 236, 24, function()
			B.ChooseSet(set.id); pickA, capture = nil, nil
			say("Distribución «" .. set.name .. "». Pulsa «Aplicar en el juego» para usarla.")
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

	local y = -96
	for b, bar in ipairs(B.BARS) do
		local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		label:SetPoint("TOPLEFT", 14, y)
		label:SetText(bar.name)
		for i = 1, 12 do
			local c = CreateFrame("Button", nil, f)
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
			local index = (b - 1) * 12 + i
			c:SetScript("OnClick", function(_, btn) onCell(index, btn) end)
			c:SetScript("OnEnter", tip)
			c:SetScript("OnLeave", function() GameTooltip:Hide() end)
			cells[index] = c
		end
		y = y - SIZE - 24
	end

	local apply = W.OrbButton(f, "Aplicar en el juego", 170, 30, function()
		local ok, done, placed, want = pcall(B.Apply)
		if not ok then say("Algo falló: " .. tostring(done), true)
		elseif not done then say("No pude: " .. tostring(placed) .. ".", true)
		elseif placed < want then say(("Puse %d de %d hechizos; los demás no entraron (¿barra bloqueada?). Las teclas sí quedaron."):format(placed, want), true)
		else say(("Listo: %d hechizos en su lugar y teclas guardadas. ¿No te gusta? «Deshacer»."):format(placed)) end
		local off = ok and done and B.HiddenBars() or {}
		if #off > 0 then
			say(("Hechizos y teclas puestos, pero tienes apagadas: %s. Préndelas en Opciones > Barras de acción."):format(table.concat(off, ", ")), true)
		end
		B.Refresh()
	end)
	apply:SetPoint("BOTTOMLEFT", 12, 30)
	apply.tip = "Pone cada hechizo en su botón y las teclas. Guarda lo que tenías para poder deshacerlo."
	local undo = W.OrbButton(f, "Deshacer", 100, 30, function()
		local ok, why = B.Undo()
		say(ok and "Barras y teclas como estaban antes." or ("No pude: " .. tostring(why) .. "."), not ok)
	end)
	undo:SetPoint("LEFT", apply, "RIGHT", 6, 0)
	undo.tip = "Devuelve las barras y teclas a como estaban antes de aplicar"
	local reset = W.OrbButton(f, "Quitar mis cambios", 170, 30, function()
		B.Reset(); pickA, capture = nil, nil
		say("De vuelta a la distribución elegida, sin tus cambios (el juego no cambia hasta que apliques).")
		B.Refresh()
	end)
	reset:SetPoint("LEFT", undo, "RIGHT", 6, 0)
	moveBtn = W.OrbButton(f, "", 190, 30, function() ns.db.barsMove = not B.UseMove(); B.Refresh() end)
	moveBtn:SetPoint("LEFT", reset, "RIGHT", 6, 0)
	moveBtn.tip = "Lo más cómodo: A y D te mueven de lado y giras con el mouse. Las flechas siguen girando."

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
	ask:SetText("Pulsa la tecla nueva o un botón del mouse\n|cffd9c2ff(clic de la rueda, rueda arriba/abajo, botones laterales; con Mayús o Ctrl si quieres)|r\n\n|cff9d9d9dRetroceso: sin tecla · Esc: cancelar|r")
	catcher:RegisterForClicks("AnyUp")
	catcher:EnableMouseWheel(true)
	catcher:EnableKeyboard(true)
	local BUTTONS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
	catcher:SetScript("OnClick", function(_, btn)
		if BUTTONS[btn] then B.KeyPressed(BUTTONS[btn])
		else capture = nil; say("Clic izquierdo y derecho no se usan: son para jugar. Prueba de nuevo con otra tecla."); B.Refresh() end
	end)
	catcher:SetScript("OnMouseWheel", function(_, d) B.KeyPressed(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
	catcher:SetScript("OnKeyDown", function(self, key)
		local mine = B.KeyPressed(key)
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(not mine) end
	end)
	catcher:Hide()
	f:SetScript("OnShow", B.Refresh)
	f:SetScript("OnHide", function() pickA, capture = nil, nil end)
	if not B.Layout(myClass()) then say("Todavía no tengo una distribución para tu clase (por ahora, cazador).", true) end
	B.Refresh()
	return f
end

ns.Command("teclas", function(rest)
	if rest == "deshacer" then
		local ok, why = B.Undo()
		ns.Print(ok and "Barras y teclas como estaban antes." or ("No pude: %s."):format(why))
		return
	end
	ns.Window.Show(); ns.Window.Tab(4)
end, "tus barras y teclas recomendadas, con vista previa (deshacer: /orbe teclas deshacer)")

-- El puente con el programa Orbe (orbe.exe), para lo que el motor local no sabe.
-- Un addon no tiene red ni archivos, así que todo pasa por archivos que el juego
-- ya escribe o lee. Técnica medida en Forever por wow-ai y claude-chat:
--
-- SALIDA: SendSystemMessage es local (no pasa por ningún servidor) y queda en
--   Logs\WoWChatLog.txt; print no. El juego solo escribe el registro cada ~48 KB,
--   así que tras cada pregunta va relleno oculto. Cada línea lleva la clave de
--   Data\Key.lua, que crea orbe.exe y nunca sale del PC: el resto del chat del
--   archivo no puede hacerse pasar por una pregunta.
-- ENTRADA: orbe.exe escribe la respuesta en las ranuras OrbeInbox01..60, addons
--   que se cargan bajo demanda (se leen del disco al cargarse; 60 por /reload), y
--   avisa poniendo sonido en la siguiente señal Signal\NNNN.wav, vacía hasta
--   entonces: un archivo vacío no suena. El juego prueba la señal cada segundo.

local _, ns = ...
local L = ns.L
local B = {}
ns.Bridge = B

local TAG = "ORBE"
local SLOTS = 60
local SIGNALS = 300 -- igual que en orbe.exe
local DIR = "Interface\\AddOns\\OrbeDeDalaran\\Signal\\"
local PAD_LINE = TAG .. " pad " .. string.rep("z", 900)
local PAD_LINES = 56 -- un poco más de 48 KB
local WAIT = 10 * 60 -- una pregunta deja de esperar respuesta tras 10 minutos
local TIMER = { 5, 10, 20, 30, 45, 60, 90, 120, 180, 300 } -- búsquedas sin señales

local gen, nextSlot, signals, watching, loginAt = nil, 1, false, 1, 0
local pending = {} -- id -> { at = time(), question = texto }
local lastId = 0
B.status = {}

local function note(fmt, ...)
	local s = date("%H:%M:%S ") .. fmt:format(...)
	table.insert(B.status, s)
	while #B.status > 12 do table.remove(B.status, 1) end
end

function B.Ready()
	return type(OrbeDeDalaranKey) == "string" and type(SendSystemMessage) == "function"
end

local function hide(_, _, msg)
	return type(msg) == "string" and msg:sub(1, #TAG + 1) == TAG .. " "
end

local function line(s)
	SendSystemMessage((s:gsub("[\r\n]+", " ")))
end

local function pad()
	for _ = 1, PAD_LINES do SendSystemMessage(PAD_LINE) end
end

-- Lo que el modelo necesita saber de ti: nivel, clase, zona, posición y misiones.
local function context(id, found, facts)
	local k = TAG .. " " .. OrbeDeDalaranKey .. " ctx " .. id .. " "
	local _, class = UnitClass("player")
	local _, race = UnitRace("player")
	line(k .. ("yo nivel %d %s %s %s"):format(UnitLevel("player") or 0, race or "?", class or "?", UnitFactionGroup("player") or "?"))
	line(k .. "idioma " .. (GetLocale and GetLocale() or "?"))
	local map = C_Map.GetBestMapForUnit("player")
	local pos = map and C_Map.GetPlayerMapPosition(map, "player")
	local info = map and C_Map.GetMapInfo(map)
	if info then
		local x, y = 0, 0
		if pos then x, y = pos:GetXY() end
		line(k .. ("zona %d %s %.1f %.1f"):format(map, info.name, (x or 0) * 100, (y or 0) * 100))
	end
	line(k .. ("oro %d"):format(math.floor((GetMoney() or 0) / 10000)))
	local xp, xpMax = UnitXP("player"), UnitXPMax("player")
	if xpMax and xpMax > 0 then line(k .. ("xp %d%% del nivel"):format(math.floor(xp / xpMax * 100))) end
	if ns.Talents and ns.Talents.Current then line(k .. "talentos " .. ns.Talents.Current()) end
	-- las misiones que ya completaste, de 50 en 50: "hechas 7,15,783,…"
	local done = C_QuestLog.GetAllCompletedQuestIDs and C_QuestLog.GetAllCompletedQuestIDs() or {}
	for i = 1, #done, 50 do
		line(k .. "hechas " .. table.concat(done, ",", i, math.min(i + 49, #done)))
	end
	-- tus bolsas: cuántas casillas tiene cada una, y lo que llevas ("item <id> <cantidad> <nombre>")
	local CC, sizes, have, names = C_Container, {}, {}, {}
	for bag = 0, 4 do
		local n = CC and CC.GetContainerNumSlots(bag) or 0
		if n > 0 then sizes[#sizes + 1] = n end
		for slot = 1, n do
			local info = CC.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				have[info.itemID] = (have[info.itemID] or 0) + (info.stackCount or 1)
				names[info.itemID] = info.itemName or names[info.itemID]
			end
		end
	end
	if #sizes > 0 then line(k .. "bolsas equipadas (casillas): " .. table.concat(sizes, ", ")) end
	local listed = 0
	for id, count in pairs(have) do
		listed = listed + 1
		if listed > 80 then break end
		line(k .. ("item %d %d %s"):format(id, count, names[id] or ""))
	end
	-- tu registro con el progreso de cada objetivo: "mision <id> <título> :: 3/10 Granjero; listo"
	for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
		local q = C_QuestLog.GetInfo(i)
		if q and not q.isHeader and q.questID then
			local progress = {}
			if C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID) then
				progress[1] = "lista para entregar"
			else
				for _, o in ipairs(C_QuestLog.GetQuestObjectives(q.questID) or {}) do
					if o.text and o.text ~= "" then progress[#progress + 1] = o.text .. (o.finished and " (hecho)" or "") end
				end
			end
			line(k .. ("mision %d %s :: %s"):format(q.questID, q.title or "?", table.concat(progress, "; ")))
		end
	end
	for _, c in ipairs(found or {}) do
		line(k .. ("candidato %s %d %s"):format(c.kind, c.id, c.name or ""))
	end
	for _, f in ipairs(facts or {}) do line(k .. "dato " .. f) end
	line(k .. "fin")
end

local function newId()
	lastId = math.max(lastId + 1, time())
	return tostring(lastId)
end

local function write(id, kind, fn)
	if not B.Ready() then return nil, L["falta abrir el programa Orbe (orbe.exe, en la carpeta Programa del addon)"] end
	local ok, err = pcall(function()
		if not LoggingChat() then LoggingChat(true) end
		fn()
		pad()
	end)
	if not ok then return nil, L["no pude escribir en el registro de chat: "] .. tostring(err) end
	pending[id] = { at = time(), kind = kind }
	B.armedAt, B.step = time(), 1
	return id
end

-- B.Send(pregunta, candidatos, datos, tipo) -> id, o nil y por qué.
-- tipo: "chat" (por defecto) o "talents"; la respuesta vuelve a esa pestaña.
function B.Send(question, found, facts, kind)
	question = (question or ""):gsub("[\r\n]+", " ")
	if question:match("^%s*$") then return nil, L["la pregunta está vacía"] end
	local id = newId()
	return write(id, kind or "chat", function()
		line(TAG .. " " .. OrbeDeDalaranKey .. " ask " .. id .. " " .. question)
		context(id, found, facts)
	end)
end

-- B.SendConfig({ agent = "claude", model = "sonnet" }): Ajustes, aplicados por orbe.exe.
function B.SendConfig(kv)
	local id, parts = newId(), {}
	for k, v in pairs(kv) do parts[#parts + 1] = k .. "=" .. v end
	return write(id, "cfg", function()
		line(TAG .. " " .. OrbeDeDalaranKey .. " cfg " .. id .. " " .. table.concat(parts, " "))
	end)
end

function B.IsPending(id) return pending[id] ~= nil end

function B.Waiting()
	local n, now = 0, time()
	for id, p in pairs(pending) do
		if now - p.at > WAIT then pending[id] = nil else n = n + 1 end
	end
	return n
end

-- Llamada desde el data.lua de una ranura, una vez por respuesta.
function OrbeDeDalaran_Reply(fromGen, id, text, actions)
	local p = pending[id]
	if fromGen ~= gen or not p then return end
	pending[id] = nil
	ns.OnReply(id, text, actions, p.kind)
end

local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
function B.Fetch(why)
	if not gen then return L["sin sesión"] end
	if nextSlot > SLOTS then return L["ranuras llenas: /reload para vaciarlas"] end
	local n = nextSlot
	nextSlot = n + 1 -- gastada pase lo que pase: no se puede cargar dos veces
	local ok, loaded, reason = pcall(loadAddOn, ("OrbeInbox%02d"):format(n))
	local r = ok and (loaded and "cargada" or (L["no cargó: "] .. tostring(reason))) or (L["error: "] .. tostring(loaded))
	note(L["ranura %d (%s): %s"], n, why or L["a mano"], r)
	return r
end

function B.FreeSlots() return SLOTS - nextSlot + 1 end

local function canPlay(path)
	local ok, willPlay, handle = pcall(PlaySoundFile, path, "Master")
	if ok and willPlay and handle then pcall(StopSound, handle) end
	return ok and willPlay and true or false
end

local function signalPath(n) return ("%s%04d.wav"):format(DIR, n) end

local function hello()
	if not B.Ready() then return false end
	return pcall(function()
		if not LoggingChat() then LoggingChat(true) end
		line(("%s %s hello %s %d"):format(TAG, OrbeDeDalaranKey, gen, signals and watching or 0))
		pad()
	end)
end

local function tick()
	if not gen or time() - loginAt < 5 then return end
	if signals and canPlay(signalPath(watching)) then
		local was = watching
		watching = watching % SIGNALS + 1
		ns.db.nextSignal = watching
		if B.Waiting() > 0 then B.Fetch("señal " .. was) end
		return
	end
	-- Sin señales (sonido apagado), buscar a intervalos mientras algo espera.
	local due = B.armedAt and TIMER[B.step or 1]
	if due and time() - B.armedAt >= due then
		B.step = B.step + 1
		if B.Waiting() > 0 then B.Fetch(("%ds"):format(due)) end
	end
end

ns.On("PLAYER_LOGIN", function()
	local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	pcall(add, "CHAT_MSG_SYSTEM", hide)
	loginAt = time()
	gen = ("%d%04d"):format(time(), math.random(0, 9999))
	if not B.Ready() then
		note("sin Data\\Key.lua: abre orbe.exe una vez y haz /reload")
		return
	end
	signals = not canPlay(DIR .. "empty.wav") and canPlay(DIR .. "valid.wav")
	watching = tonumber(ns.db.nextSignal) or 1
	if watching < 1 or watching > SIGNALS then watching = 1 end
	local ok = hello()
	note(L["sesión %s, saludo %s, señales %s"], gen, ok and "enviado" or L["NO enviado"],
		signals and (L["activas ("] .. watching .. ")") or L["apagadas: ¿está el sonido activo?"])
	C_Timer.NewTicker(1, tick)
end)

ns.Command("estado", function()
	ns.Print(L["Puente: %s. Ranuras libres: %d de %d. Esperando: %d."], B.Ready() and "listo" or L["sin configurar"],
		B.FreeSlots(), SLOTS, B.Waiting())
	for _, s in ipairs(B.status) do ns.Print("  %s", s) end
end, L["estado del puente con el programa Orbe"])

ns.Command("buscar", function() ns.Print(L["Búsqueda: %s"], B.Fetch(L["a mano"])) end,
	L["buscar la respuesta del programa ahora"])

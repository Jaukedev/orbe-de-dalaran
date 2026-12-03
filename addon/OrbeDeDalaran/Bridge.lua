-- El puente con el programa Orbe (orbe.exe), para lo que el motor local no sabe.
-- Un addon no tiene red ni archivos, así que todo pasa por archivos que el juego
-- ya escribe o lee, con los mismos patrones que Blizzard tolera hace años en
-- Warcraft Logs y WeakAuras Companion. Nada en vivo ni nada que juegue por ti:
--
-- SALIDA: SendSystemMessage es local (no pasa por ningún servidor) y queda en
--   Logs\WoWChatLog.txt; print no. El juego solo escribe el registro cada ~48 KB,
--   así que tras cada pregunta va relleno oculto. Cada línea lleva la clave de
--   Data\Key.lua, que crea orbe.exe y nunca sale del PC: el resto del chat del
--   archivo no puede hacerse pasar por una pregunta.
-- ENTRADA: orbe.exe escribe las respuestas en Data\Inbox.lua y avisa desde la
--   bandeja de Windows. El juego lo lee al recargar (/reload o «Recargar» en el
--   orbe); lo que esperabas queda guardado en ns.db.pending para reconocerlo.

local _, ns = ...
local B = {}
ns.Bridge = B

local TAG = "ORBE"
local PAD_LINE = TAG .. " pad " .. string.rep("z", 900)
local PAD_LINES = 56 -- un poco más de 48 KB
local WAIT = 30 * 60 -- una pregunta deja de esperar respuesta tras 30 minutos
local lastId = 0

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
	if not B.Ready() then return nil, "el programa Orbe no está configurado (falta Data\\Key.lua)" end
	local ok, err = pcall(function()
		if not LoggingChat() then LoggingChat(true) end
		fn()
		pad()
	end)
	if not ok then return nil, "no pude escribir en el registro de chat: " .. tostring(err) end
	ns.db.pending[id] = { at = time(), kind = kind }
	return id
end

-- B.Send(pregunta, candidatos, datos, tipo) -> id, o nil y por qué.
-- tipo: "chat" (por defecto) o "talents"; la respuesta vuelve a esa pestaña.
function B.Send(question, found, facts, kind)
	question = (question or ""):gsub("[\r\n]+", " ")
	if question:match("^%s*$") then return nil, "la pregunta está vacía" end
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

function B.IsPending(id) return ns.db.pending[id] ~= nil end

function B.Waiting()
	local n, now = 0, time()
	for id, p in pairs(ns.db.pending) do
		if now - (p.at or 0) > WAIT then ns.db.pending[id] = nil else n = n + 1 end
	end
	return n
end

-- Al cargar: entregar las respuestas de Data\Inbox.lua que esperabas.
function B.Deliver(inbox)
	local done = 0
	for _, r in ipairs(inbox or {}) do
		local p = r.id and ns.db.pending[r.id]
		if p then
			ns.db.pending[r.id] = nil
			done = done + 1
			ns.OnReply(r.id, r.text or "", r.actions or "", p.kind)
		end
	end
	return done
end

-- Recargar para leer la respuesta (un clic tuyo; el juego no deja hacerlo en combate)
function B.Reload()
	if InCombatLockdown() then ns.Print("Recarga al salir de combate."); return end
	ReloadUI()
end

ns.On("PLAYER_LOGIN", function()
	local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	pcall(add, "CHAT_MSG_SYSTEM", hide)
	B.Waiting() -- olvida las muy viejas
	C_Timer.After(1, function() B.Deliver(OrbeDeDalaran_Inbox) end)
end)

ns.Command("estado", function()
	ns.Print("Puente: %s. Esperando respuesta: %d (llega al recargar: /reload).",
		B.Ready() and "listo" or "sin configurar: abre orbe.exe una vez y haz /reload", B.Waiting())
end, "estado del puente con el programa Orbe")

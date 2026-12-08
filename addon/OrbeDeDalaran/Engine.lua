-- El motor determinista: responde dentro del juego, al instante y sin inventar,
-- con los datos de Polestar_QuestDB (ubicaciones, misiones, quién suelta qué) y
-- del propio juego (estadísticas de ítems, tu registro de misiones).
--
-- Devuelve { text = "...", actions = { {kind, id, label}, ... }, facts = {...} }
-- o nil cuando no sabe; entonces Bridge.lua le pasa la pregunta al modelo.

local _, ns = ...
local L = ns.L
local E = {}
ns.Engine = E
local Links, S = ns.Links, ns.Search

-- La base de datos de Polestar, cargada cuando hace falta ------------------

local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
function E.DB()
	local Q = Polestar and Polestar.QuestDB
	if not Q then return nil, L["Polestar no está instalado"] end
	if Q.IsLoaded() then return Q end
	if InCombatLockdown() then return nil, L["en combate; pregunta de nuevo al salir"] end
	local ok = pcall(Q.Load)
	if not Q.IsLoaded() then pcall(loadAddOn, Q.ADDON or "Polestar_QuestDB") end
	if Q.IsLoaded() then return Q end
	return nil, L["no pude cargar Polestar_QuestDB"]
end

-- Texto -----------------------------------------------------------------------

local function zoneName(map)
	local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
	return info and info.name or (L["mapa "] .. tostring(map))
end

local function coords(s)
	if not s then return "" end
	return ("(%.1f, %.1f)%s"):format(s.x or 0, s.y or 0, s.f == "e" and L[" aprox."] or "")
end

-- "Bosque de Fresno (73.7, 61.3)", y cuántos lugares más hay
local function where(spawns, max)
	if not spawns or #spawns == 0 then return nil end
	max = max or 2
	local parts, maps = {}, {}
	for _, s in ipairs(spawns) do
		if not maps[s.map] then
			maps[s.map] = true
			if #parts < max then parts[#parts + 1] = zoneName(s.map) .. " " .. coords(s) end
		end
	end
	local extra = #spawns > 1 and (L[" — %d lugares"]):format(#spawns) or ""
	return table.concat(parts, "; ") .. extra
end

local function playerMap()
	return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end

-- Ordena los lugares: primero los de tu zona actual.
local function nearFirst(spawns)
	local here = playerMap()
	if not here or not spawns then return spawns end
	table.sort(spawns, function(a, b)
		if (a.map == here) ~= (b.map == here) then return a.map == here end
		return false
	end)
	return spawns
end

-- Respuestas por tipo --------------------------------------------------------

function E.Npc(id, verb)
	local Q = E.DB()
	local npc = Q and Q.GetNpc(id)
	if not npc then return nil end
	local loc = where(nearFirst(npc.spawns), 3)
	local lines = { ("%s%s|r"):format("|cffffd200", npc.name) .. (loc and (L[" está en "] .. loc) or L[": no tengo su ubicación"]) .. "." }
	local starts = Q.StartedByNpc and Q.StartedByNpc(id)
	if type(starts) == "table" and #starts > 0 then
		local names = {}
		for i = 1, math.min(#starts, 4) do
			local qid = type(starts[i]) == "table" and starts[i].id or starts[i]
			names[#names + 1] = Links.Quest(qid, Q.GetQuestTitle(qid))
		end
		lines[#lines + 1] = L["Da misiones: "] .. table.concat(names, ", ") .. (#starts > 4 and "…" or "")
	end
	return {
		text = table.concat(lines, "\n"),
		actions = loc and { { kind = "npc", id = id, label = L["Llevarme con "] .. npc.name } } or {},
		facts = { "npc " .. id .. " " .. npc.name .. (loc and (" en " .. loc) or "") },
	}
end

function E.Object(id)
	local Q = E.DB()
	local o = Q and Q.GetObject(id)
	if not o then return nil end
	local loc = where(nearFirst(o.spawns), 3)
	return {
		text = (L["|cffffd200%s|r %s."]):format(o.name, loc and (L["está en "] .. loc) or L[": no tengo su ubicación"]),
		actions = loc and { { kind = "object", id = id, label = L["Llevarme a "] .. o.name } } or {},
		facts = { "objeto " .. id .. " " .. o.name .. (loc and (" en " .. loc) or "") },
	}
end

local KIND_VERB = { kill = L["Matar"], item = L["Conseguir"], object = L["Usar"], event = L["Explorar"], talk = L["Hablar con"] }

local function objectiveText(Q, o)
	if o.kind == "kill" then
		return ("%s %d %s"):format(KIND_VERB.kill, o.count or 1, Q.EntityName(o.id) or ("PNJ " .. tostring(o.id)))
	elseif o.kind == "item" then
		local item = Q.GetItem(o.id)
		local from = item and item.droppers[1]
		local name = Links.Item(o.id, item and item.name)
		local tail = from and (L[" (lo suelta %s, %d%%)"]):format(from.name or "?", math.floor((from.chance or 0) + 0.5)) or ""
		return ("%s %d %s%s"):format(KIND_VERB.item, o.count or 1, name, tail)
	elseif o.kind == "object" then
		local obj = Q.GetObject(o.id)
		return ("%s %s"):format(KIND_VERB.object, obj and obj.name or L["un objeto"])
	elseif o.kind == "talk" then
		return ("%s %s"):format(KIND_VERB.talk, Q.EntityName(o.id) or "alguien")
	end
	return KIND_VERB.event .. " " .. (o.map and (zoneName(o.map) .. " " .. coords(o)) or L["la zona"])
end

-- Progreso en tu registro, si la tienes.
local function logProgress(qid)
	if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
	local isOn = C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(qid)
	if not isOn then return nil end
	local out = {}
	for _, o in ipairs(C_QuestLog.GetQuestObjectives(qid) or {}) do
		if o.text then out[#out + 1] = (o.finished and "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " or "· ") .. o.text end
	end
	return out
end

function E.Quest(qid)
	local Q = E.DB()
	local q = Q and Q.GetQuest(qid)
	if not q then return nil end
	local lines = { ("%s [%s]"):format(Links.Quest(qid, q.title), q.level or "?") }
	local giver = q.start.npc[1] and Q.GetNpc(q.start.npc[1])
	if giver then
		lines[#lines + 1] = L["Te la da "] .. giver.name .. (where(nearFirst(giver.spawns), 1) and (L[", en "] .. where(giver.spawns, 1)) or "") .. "."
	end
	local progress = logProgress(qid)
	if progress and #progress > 0 then
		lines[#lines + 1] = L["Tu progreso:"]
		for _, l in ipairs(progress) do lines[#lines + 1] = "  " .. l end
	elseif #q.objectives > 0 then
		lines[#lines + 1] = L["Qué pide:"]
		for _, o in ipairs(q.objectives) do lines[#lines + 1] = "  · " .. objectiveText(Q, o) end
	end
	local ender = q.finish.npc[1] and Q.GetNpc(q.finish.npc[1])
	if ender and ender.id ~= (giver and giver.id) then
		lines[#lines + 1] = L["Se entrega a "] .. ender.name .. (where(ender.spawns, 1) and (L[", en "] .. where(ender.spawns, 1)) or "") .. "."
	end
	return {
		text = table.concat(lines, "\n"),
		actions = { { kind = "quest", id = qid, label = L["Llevarme con Polestar"] } },
		facts = { "mision " .. qid .. " " .. q.title .. " nivel " .. tostring(q.level) },
	}
end

local function itemStats(id)
	local getStats = (C_Item and C_Item.GetItemStats) or GetItemStats
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local _, link = getInfo(id)
	if not (getStats and link) then return nil end
	local ok, stats = pcall(getStats, link)
	if not ok or type(stats) ~= "table" then return nil end
	local parts = {}
	for key, v in pairs(stats) do
		local label = _G[key]
		if type(label) == "string" and type(v) == "number" then parts[#parts + 1] = ("+%d %s"):format(v, label) end
	end
	table.sort(parts)
	return #parts > 0 and table.concat(parts, ", ") or nil
end

function E.Item(id, wantStats)
	local Q = E.DB()
	local item = Q and Q.GetItem(id)
	local lines = { Links.Item(id, item and item.name) }
	local stats = itemStats(id)
	if stats then lines[#lines + 1] = L["Estadísticas: "] .. stats end
	local actions = {}
	if item then
		if #item.droppers > 0 then
			local list = {}
			for i = 1, math.min(#item.droppers, 3) do
				local d = item.droppers[i]
				local npc = Q.GetNpc(d.id)
				local loc = npc and where(nearFirst(npc.spawns), 1)
				list[#list + 1] = ("%s %d%%%s"):format(d.name or "?", math.floor((d.chance or 0) + 0.5), loc and (" (" .. loc .. ")") or "")
			end
			lines[#lines + 1] = L["Lo sueltan: "] .. table.concat(list, "; ") .. "."
		end
		if #item.objects > 0 then
			lines[#lines + 1] = L["Sale de: "] .. (item.objects[1].name or L["un objeto"]) .. (#item.objects > 1 and L[" y otros"] or "") .. "."
		end
		if #item.vendors > 0 then
			local v = item.vendors[1]
			local npc = Q.GetNpc(v.id)
			lines[#lines + 1] = L["Lo vende "] .. (v.name or "?") .. (npc and where(nearFirst(npc.spawns), 1) and (L[" en "] .. where(npc.spawns, 1)) or "") .. "."
		end
		if #item.droppers + #item.objects + #item.vendors > 0 then
			actions[1] = { kind = "item", id = id, label = L["Llevarme a conseguirlo"] }
		end
	end
	if #lines == 1 then return nil end -- solo el enlace no responde nada: mejor que lo piense el agente
	return { text = table.concat(lines, "\n"), actions = actions, facts = { "item " .. id .. " " .. ((item and item.name) or "") } }
end

-- Tu misión actual: la seleccionada en el registro, o la primera.
function E.CurrentQuest()
	if not C_QuestLog then return nil end
	local sel = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
	if sel and sel > 0 then return sel end
	for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
		local info = C_QuestLog.GetInfo(i)
		if info and not info.isHeader and info.questID then return info.questID end
	end
end

-- Qué se pregunta --------------------------------------------------------------

local INTENTS = {
	-- español, inglés y portugués (ya normalizados: sin tildes ni signos)
	{ "route", { "llevame", "guiame", "llevar", "ruta", "como llego", "ir a ", "take me", "guide me", "how do i get to", "route",
		"me leve", "me leva", "rota", "como chego" } },
	{ "drop", { "suelta", "dropea", "drop", "consigo", "conseguir", "obtengo", "obtener", "sale de", "obtain", "comes from",
		"vem de", "obter" } },
	{ "sell", { "vende", "comprar", "compro", "sell", "buy", "compra" } },
	{ "stats", { "stats", "estadisticas", "sirve", "vale la pena", "atributos", "worth", "vale a pena" } },
	{ "where", { "donde", "ubicacion", "encuentro", "encontrar", "where", "find", "onde", "achar" } },
	{ "quest", { "mision", "que pide", "que da", "recompensa", "objetivo", "quest", "reward", "missao" } },
}

function E.Intent(norm)
	for _, it in ipairs(INTENTS) do
		for _, k in ipairs(it[2]) do
			if norm:find(k, 1, true) then return it[1] end
		end
	end
	return "info"
end

local PREFER = {
	where = { n = 3, o = 2 }, route = { n = 2, q = 2, o = 1 },
	drop = { i = 3 }, sell = { i = 3 }, stats = { i = 3 }, quest = { q = 3 }, info = {},
}

local function answerFor(kind, id, intent)
	if kind == "q" then return E.Quest(id) end
	if kind == "n" then return E.Npc(id) end
	if kind == "o" then return E.Object(id) end
	if kind == "i" then return E.Item(id, intent == "stats") end
end

-- E.Answer(pregunta) -> respuesta, candidatos encontrados (para el modelo)
function E.Answer(question)
	local Q, why = E.DB()
	local links = Links.Parse(question)
	local norm = S.Normalize(links.plain)
	local intent = E.Intent(norm)

	-- 1. Lo que pegaste con Shift+clic manda. Solo el enlace: responde el motor.
	--    Enlace más una pregunta ("¿dónde se entregan estos?"): la piensa el
	--    agente, con el enlace como dato.
	local pasted = links.quests[1] and { kind = "q", id = links.quests[1] } or (links.items[1] and { kind = "i", id = links.items[1] })
	if pasted then
		pasted.name = links.plain
		local rest = question:gsub("|c%x%x%x%x%x%x%x%x|H.-|h.-|h|r", ""):gsub("|H.-|h.-|h", "")
		if #S.Words(rest) > 0 and ns.Bridge.Ready() and ns.db.bridge then
			return nil, { pasted }, intent
		end
		local a = answerFor(pasted.kind, pasted.id, intent)
		return a, not a and { pasted } or nil, intent -- sin respuesta local, el agente lo recibe como dato
	end

	if norm:find("mi mision", 1, true) or norm:find("mision actual", 1, true) then
		local qid = E.CurrentQuest()
		if qid then return answerFor("q", qid, intent), nil, intent end
	end

	if not Q then return { text = L["No puedo leer los datos: "] .. tostring(why) .. "." }, nil, intent end

	-- 2. Buscar por nombre.
	local found = S.Find(links.plain, PREFER[intent], 6)
	local best = found[1]
	-- El motor responde solo con un nombre exacto o una única coincidencia
	-- ("Senani"); lo demás ("¿qué hago siendo cazador?") lo piensa el agente.
	if not best or (not best.exact and #found > 1) then
		return nil, found, intent
	end
	-- Una pregunta que dice mucho más que el nombre ("¿dónde DESOLLAR BESTIAS que
	-- suelten cuero ligero en ESTE MAPA?") no se responde con la ficha del ítem:
	-- la piensa el agente, con el ítem como dato.
	local nameWords = {}
	for _, w in ipairs(S.Words(best.name)) do nameWords[w] = true end
	local extra = 0
	for _, w in ipairs(S.Words(links.plain)) do
		if not nameWords[w] then extra = extra + 1 end
	end
	if extra >= 2 and ns.Bridge.Ready() and ns.db.bridge then
		return nil, found, intent
	end
	local a = answerFor(best.kind, best.id, intent)
	if a and #found > 1 then
		local others = {}
		for i = 2, math.min(#found, 4) do
			local c = found[i]
			others[#others + 1] = Links.Orbe(("ask:%s:%d"):format(c.kind, c.id), c.name)
		end
		a.text = a.text .. L["\n|cff888888¿Buscabas otra cosa? "] .. table.concat(others, " ") .. "|r"
	end
	return a, found, intent
end

-- Responder sobre una cosa concreta (clic en un enlace de "¿buscabas otra cosa?").
function E.AnswerFor(kind, id) return answerFor(kind, id, "info") end

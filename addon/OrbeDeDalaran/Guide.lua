-- "Llevarme con Polestar": convierte una respuesta en una guía de Polestar, con su
-- flecha, su GPS y su planificador de viaje. Solo usa la API pública de Polestar
-- (docs/API.md, versión 1):
--   * un destino (un NPC, una misión, un ítem, un objeto): las guías de búsqueda
--     que Polestar ya sabe armar, Polestar.Lookup.BuildGuide(kind, id);
--   * una ruta de varias misiones: un planificador propio, "orbe", con pasos
--     armados desde Polestar_QuestDB. Nunca con coordenadas que diga el modelo.

local _, ns = ...
local L = ns.L
local G = {}
ns.Guide = G

local function api()
	local API = Polestar and Polestar.API
	if not (API and API.version == 1 and Polestar.Lookup and Polestar.Engine) then
		return nil, L["para esta ruta hace falta el addon Polestar"]
	end
	return API
end

local function open(guide)
	local ok, why = Polestar.RegisterGuide(guide)
	if not ok then return false, why end
	-- En una pestaña NUEVA de Polestar, para no reemplazar tu guía de subida de
	-- nivel. Engine.OpenTab no está en la API pública (docs/API.md); si un día
	-- cambia, queda SetGuide, que sí lo está (abre en la pestaña activa).
	C_Timer.After(0, function() -- fuera de cualquier aviso de Polestar, como pide su API
		local E = Polestar.Engine
		if not (E.OpenTab and pcall(E.OpenTab, guide.id, true)) then E.SetGuide(guide.id) end
	end)
	return true
end

-- Un destino: kind = "npc" | "quest" | "item" | "object"
function G.To(kind, id)
	local API, why = api()
	if not API then return false, why end
	local guide, reason = Polestar.Lookup.BuildGuide(kind, id)
	if not guide then return false, L["Polestar no pudo armar la ruta ("] .. tostring(reason) .. ")" end
	return open(guide)
end

-- Rutas de varias misiones ------------------------------------------------------

local plans = {}   -- id del plan -> lista de misiones
local planCount = 0

local function firstSpawn(Q, npcId)
	local npc = npcId and Q.GetNpc(npcId)
	local s = npc and npc.spawns[1]
	return npc, s
end

local function placed(goal, s)
	if s then goal.map, goal.x, goal.y, goal.f = s.map, s.x, s.y, s.f end
	return goal
end

-- Los pasos que faltan, en tres tandas para no ir y volver: aceptar todas,
-- completarlas en el orden dado y entregarlas.
local function steps(questIds)
	local Q = ns.Engine.DB()
	if not Q then return nil end
	local C = Polestar.Compat
	local accepts, works, turnins = {}, {}, {}
	for _, qid in ipairs(questIds) do
		local q = Q.GetQuest(qid)
		if not q and not C.IsQuestCompleted(qid) then
			-- misión nueva de Forever que la base de Polestar no tiene: al menos su paso, con su nombre
			local title = (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid))
				or Q.GetQuestTitle(qid) or (L["misión "] .. qid)
			works[#works + 1] = { title = title, goals = { { t = "complete", quest = qid, title = title } } }
		end
		if q and not C.IsQuestCompleted(qid) then
			if not C.IsOnQuest(qid) then
				local npc, s = firstSpawn(Q, q.start.npc[1])
				accepts[#accepts + 1] = { title = q.title, goals = { placed({
					t = "accept", quest = qid, title = q.title, npc = npc and npc.id, npcName = npc and npc.name,
				}, s) } }
			end
			if #q.objectives > 0 and not C.IsQuestReadyForTurnIn(qid) then
				works[#works + 1] = { title = q.title, goals = { { t = "complete", quest = qid, title = q.title } } }
			end
			local npc, s = firstSpawn(Q, q.finish.npc[1])
			turnins[#turnins + 1] = { title = q.title, goals = { placed({
				t = "turnin", quest = qid, title = q.title, npc = npc and npc.id, npcName = npc and npc.name,
			}, s) } }
		end
	end
	local out = {}
	for _, list in ipairs({ accepts, works, turnins }) do
		for _, step in ipairs(list) do out[#out + 1] = step end
	end
	return out
end

local function planner(id)
	local list = plans[tonumber(id)]
	if not list then return nil, L["plan desconocido"] end
	local s = list.build and list.build() or steps(list.quests)
	if not s or #s == 0 then return nil, L["ya completaste todas las misiones de esa ruta"] end
	return { title = L["Orbe: "] .. list.title, steps = s, category = "Leveling" }
end

local registered
local function register()
	if registered then return true end
	if not api() then return false end
	Polestar.Lookup.RegisterPlanner("orbe", planner)
	registered = true
	return true
end

-- G.Route({ 123, 456 }, "Laderas de Trabalomas")
function G.Route(questIds, title)
	local API, why = api()
	if not API then return false, why end
	register()
	planCount = planCount + 1
	plans[planCount] = { quests = questIds, title = title or "ruta" }
	local guide, reason = Polestar.Lookup.BuildGuide("orbe", planCount)
	if not guide then return false, reason end
	return open(guide)
end

function G.HasPolestar() return api() ~= nil end

-- Sin Polestar: una marca en el mapa del juego, con su flecha (map = uiMapID, x/y en %).
function G.Waypoint(map, x, y)
	if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
		return false, L["este cliente no permite marcas en el mapa"]
	end
	local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
	if not ok then return false, L["no pude poner la marca en ese mapa"] end
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
	return true
end

-- G.Steps("Mascotas", fn): una guía con pasos ya armados (ir a, nota, conseguir).
-- Sin Polestar, marca en el mapa el primer "ir a" de la guía.
function G.Steps(title, build)
	local API, why = api()
	if not API then
		for _, step in ipairs(build() or {}) do
			for _, g in ipairs(step.goals or {}) do
				if g.t == "goto" and g.map then
					local ok, err = G.Waypoint(g.map, g.x, g.y)
					return ok, err, ok and (L["Marqué en tu mapa: "] .. (g.text or title) .. L[" (con Polestar tendrías la guía completa)."]) or nil
				end
			end
		end
		return false, why
	end
	register()
	planCount = planCount + 1
	plans[planCount] = { build = build, title = title }
	local guide, reason = Polestar.Lookup.BuildGuide("orbe", planCount)
	if not guide then return false, reason end
	return open(guide)
end

-- Las misiones de tu registro en una zona (por nombre de zona o la actual).
function G.LogQuests(zoneMap)
	local out = {}
	if not C_QuestLog then return out end
	local Q = ns.Engine.DB()
	for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries() or 0) do
		local info = C_QuestLog.GetInfo(i)
		if info and not info.isHeader and info.questID then
			local q = Q and Q.GetQuest(info.questID)
			if not zoneMap or (q and q.zone == zoneMap) then out[#out + 1] = info.questID end
		end
	end
	return out
end

-- ¿Ya hay una guía de Polestar para esto? Una de tu bando y clase cuya
-- recompensa o ítems sean `itemId`, o cuyo título o palabras clave nombren la
-- misión `questId` (en tu idioma o en inglés). -> id y título, o nil.
-- Polestar.Guides.List() no está en su API pública: si falla, no hay guía.
function G.FindPolestar(questId, itemId)
	local Gs = Polestar and Polestar.Guides
	if not (Gs and Gs.List) then return nil end
	local ok, list = pcall(Gs.List)
	if not ok or type(list) ~= "table" then return nil end
	local S, Q = ns.Search, ns.Engine.DB()
	local names = {}
	if questId and Q then
		local rec = Q.QuestRecord and Q.QuestRecord(questId)
		for _, n in ipairs({ Q.GetQuestTitle(questId), rec and rec[1] }) do
			if type(n) == "string" then names[S.Normalize(n)] = true end
		end
	end
	local _, cls = UnitClass("player")
	local faction = UnitFactionGroup("player")
	local function has(list, v)
		for _, x in ipairs(type(list) == "table" and list or {}) do
			if x == v or (type(x) == "table" and x.item == v) then return true end
		end
	end
	for _, h in ipairs(list) do
		if type(h) == "table" and h.id and (not h.faction or h.faction == faction)
			and (type(h.classes) ~= "table" or has(h.classes, cls)) then
			if itemId and (has(h.reward, itemId) or has(h.collects, itemId)) then return h.id, h.title end
			if questId then
				if type(h.title) == "string" and h.title:find("{quest:" .. questId .. "}", 1, true) then return h.id, h.title end
				for _, k in ipairs(type(h.keywords) == "table" and h.keywords or {}) do
					if type(k) == "string" and names[S.Normalize(k)] then return h.id, h.title end
				end
			end
		end
	end
end

local function openExisting(id)
	C_Timer.After(0, function()
		local E = Polestar.Engine
		if not (E.OpenTab and pcall(E.OpenTab, id, true)) then E.SetGuide(id) end
	end)
end

-- Un "acción" de una respuesta: { kind, id } o { kind = "route", quests, title }.
-- Si Polestar ya tiene una guía para eso, abre esa (en una pestaña nueva); si
-- no, arma la del orbe. Devuelve ok, por qué no, y qué hizo (para la ventana).
function G.Do(action)
	if action.kind == "guide" then -- "guide:mascotas" / "guide:transfiguracion"
		local ok, why, info = ns.Vitrina.OpenGuide(action.name)
		return ok, why, info or (ok and L["Abrí la guía en otra pestaña de Polestar."] or nil)
	end
	local final = action.kind == "route" and action.quests[#action.quests] or (action.kind == "quest" and action.id)
	local pid = G.FindPolestar(final, action.kind == "item" and action.id)
	if pid then
		openExisting(pid)
		return true, nil, L["Polestar ya tenía una guía para esto: la abrí en otra pestaña."]
	end
	if action.kind == "route" then
		local ok, why = G.Route(action.quests, action.title)
		return ok, why, ok and L["Abrí la guía del orbe en otra pestaña de Polestar, desde donde vas."] or nil
	end
	return G.To(action.kind, action.id)
end

-- /orbe ruta: tus misiones de esta zona, en una ruta de Polestar.
ns.Command("ruta", function()
	local map = C_Map.GetBestMapForUnit("player")
	local list = G.LogQuests(map)
	if #list == 0 then list = G.LogQuests(nil) end
	if #list == 0 then return ns.Print(L["No tienes misiones en el registro."]) end
	local info = C_Map.GetMapInfo(map)
	local ok, why = G.Route(list, info and info.name)
	if not ok then ns.Print(L["No pude armar la ruta: %s"], tostring(why)) end
end, L["tus misiones de esta zona como ruta de Polestar"])

-- Pestaña Talentos: guías de talentos guardadas (varias por personaje), dibujadas
-- como el árbol del juego y editables con clics. Una guía es una lista ordenada de
-- puntos; la "activa" se marca en la ventana de talentos del juego (número del
-- punto y un anillo en el siguiente). La build la puede armar el agente (busca
-- guías actuales de WoW Forever), copiarse de Polestar o hacerse a mano.
-- Los puntos los pones tú: el orbe solo marca.
--
-- El árbol (nodos, filas, columnas, flechas, requisitos) es el de Polestar
-- (Polestar.Talents.Data: Polestar/Talents/Builds.lua); su Replay valida cada punto
-- y su Read/Validate lee tus rangos del juego.

local _, ns = ...
local L = ns.L
local T = {}
ns.Talents = T
local W = ns.Widgets

-- shortcut: 51 puntos = nivel 60; si Forever sube el nivel máximo, leerlo del juego
T.MAX_POINTS = 51

local function charKey()
	return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

local function mine()
	local all = ns.db.talents
	local k = charKey()
	all[k] = all[k] or { goal = "nivel", rules = "pvp", style = "facil", extra = "", build = "" }
	local m = all[k]
	m.guides = m.guides or {}
	if m.view and not m.guides[m.view] then m.view = #m.guides > 0 and 1 or nil end
	if m.active and not m.guides[m.active] then m.active = nil end
	return m
end
T.Mine = mine

local function P() return Polestar and Polestar.Talents end

-- El árbol de tu clase, de Polestar. nil si no está.
function T.Tree()
	local p = P()
	return p and p.Data and p.Data() or nil
end

-- Los talentos que ya tienes, para el agente (sin depender de Polestar).
-- -> gastados, libres, { "Nombre 2/5", ... }  o nil si el cliente no lo dice
function T.Read()
	local ok, spent, free, picks = pcall(function()
		local config = C_ClassTalents.GetActiveConfigID()
		local info = config and C_Traits.GetConfigInfo(config)
		local tree = info and info.treeIDs and info.treeIDs[1]
		if not tree then return nil end
		local spent, picks = 0, {}
		for _, id in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
			local n = C_Traits.GetNodeInfo(config, id)
			local rank = n and n.activeRank or 0
			if rank > 0 then
				local entry = (n.activeEntry and n.activeEntry.entryID) or (n.entryIDs and n.entryIDs[1])
				local e = entry and C_Traits.GetEntryInfo(config, entry)
				local d = e and e.definitionID and C_Traits.GetDefinitionInfo(e.definitionID)
				local name = d and ((d.overrideName and d.overrideName ~= "" and d.overrideName)
					or (d.spellID and C_Spell.GetSpellName(d.spellID)))
				spent = spent + rank
				picks[#picks + 1] = ("%s %d/%d"):format(name or "?", rank, n.maxRanks or rank)
			end
		end
		local free = 0
		for _, c in ipairs(C_Traits.GetTreeCurrencyInfo(config, tree, false) or {}) do
			free = free + (c.quantity or 0)
		end
		return spent, free, picks
	end)
	if ok and spent then return spent, free, picks end
end

function T.Current()
	local spent, free, picks = T.Read()
	if not spent then return L["no pude leer los talentos"] end
	return (L["%d puntos gastados%s; %d sin gastar"]):format(spent,
		#picks > 0 and (" (" .. table.concat(picks, ", ") .. ")") or "", free)
end

-- Tu árbol en el juego, con los IDs de Polestar:
-- { data, live, valid, active = { nodo = rango }, staged = { nodo = rango } } o nil
function T.Live()
	local p, data = P(), T.Tree()
	if not (data and p.Read and p.Validate) then return nil end
	local ok, live = pcall(p.Read, data)
	if not ok or not live then return nil end
	local valid = p.Validate(data, live)
	local out = { data = data, live = live, valid = valid, active = {}, staged = {} }
	for liveID, n in pairs(live.nodes) do
		local id = valid.back[liveID]
		if id then
			if (n.active or 0) > 0 then out.active[id] = n.active end
			if (n.current or 0) > 0 then out.staged[id] = n.current end
		end
	end
	return out
end

-- Nombre de un talento en el idioma del juego
function T.Name(id, valid)
	local p, data = P(), T.Tree()
	if not data or not data.nodes[id] then return "?" end
	if p.NodeName then
		local ok, name = pcall(p.NodeName, data, id, valid)
		if ok and name then return name end
	end
	return data.nodes[id].name
end

local function specName(data, s)
	local name = data.specs and data.specs[s] or (L["Rama "] .. s)
	local L = Polestar and Polestar.L
	return (L and rawget(L, name)) or name
end

---------------------------------------------------------------------------
-- Guías: { name, picks = { { nodo, rango }, ... }, notes, source }
---------------------------------------------------------------------------

-- Al formato de Polestar: { key, picks = { { order, node, rank } } }
local function asBuild(g)
	local picks = {}
	for i, p in ipairs(g.picks) do picks[i] = { order = i, node = p[1], rank = p[2] } end
	return { key = g.name, picks = picks }
end

-- Por qué no se puede (en español), del error en inglés de Polestar.Replay
local function why(err)
	if not err then return nil end
	if err:find("points in the tree") then return L["te faltan puntos en esa rama para llegar a esa fila"] end
	if err:find("needs ") then return L["primero necesitas el talento que apunta a este"] end
	if err:find("not in the tree") then return L["ese talento ya no está en el árbol"] end
	return L["ese orden de puntos no es válido"]
end

-- Errores de la guía (vacío = válida)
function T.Check(g)
	local p, data = P(), T.Tree()
	if not (data and p.Replay) then return {} end
	return p.Replay(data, asBuild(g))
end

function T.Planned(g)
	local ranks = {}
	for _, p in ipairs(g.picks) do ranks[p[1]] = math.max(ranks[p[1]] or 0, p[2]) end
	return ranks
end

-- Sumar un punto al final. -> true | false, motivo
function T.AddPoint(g, node)
	local data = T.Tree()
	local n = data and data.nodes[node]
	if not n then return false, L["ese talento no está en tu árbol"] end
	if #g.picks >= T.MAX_POINTS then return false, (L["la guía ya tiene los %d puntos"]):format(T.MAX_POINTS) end
	local rank = (T.Planned(g)[node] or 0) + 1
	if rank > n.max then return false, L["ya está al máximo"] end
	g.picks[#g.picks + 1] = { node, rank }
	local errs = T.Check(g)
	if #errs > 0 then
		g.picks[#g.picks] = nil
		return false, why(errs[1])
	end
	return true
end

-- Quitar el último rango de ese talento. -> true | false, motivo
function T.RemovePoint(g, node)
	local at
	for i = #g.picks, 1, -1 do if g.picks[i][1] == node then at = i; break end end
	if not at then return false, L["ese talento no está en la guía"] end
	local removed = table.remove(g.picks, at)
	if #T.Check(g) > 0 then
		table.insert(g.picks, at, removed)
		return false, L["otros talentos de la guía dependen de este: quítalos primero"]
	end
	return true
end

-- IDs en orden, uno por punto -> picks con su rango
function T.FromIds(ids)
	local picks, ranks = {}, {}
	for _, id in ipairs(ids) do
		ranks[id] = (ranks[id] or 0) + 1
		picks[#picks + 1] = { id, ranks[id] }
	end
	return picks
end

function T.NewGuide(name, picks, notes, source)
	local m = mine()
	local g = { name = name, picks = picks or {}, notes = notes or "", source = source or L["a mano"] }
	m.guides[#m.guides + 1] = g
	m.view = #m.guides
	if not m.active then m.active = m.view end
	return g
end

function T.Shown() local m = mine(); return m.view and m.guides[m.view] end
function T.Active() local m = mine(); return m.active and m.guides[m.active] end

-- Las builds que trae Polestar para tu clase, como guías nuevas (sin repetir)
function T.ImportPolestar()
	local data = T.Tree()
	if not data then return 0 end
	local have, n = {}, 0
	for _, g in ipairs(mine().guides) do have[g.name] = true end
	for _, b in ipairs(data.builds or {}) do
		local name = L["Polestar: "] .. specName(data, b.spec)
		if not have[name] then
			local picks = {}
			for i, p in ipairs(b.picks) do picks[i] = { p.node, p.rank } end
			T.NewGuide(name, picks, (b.split and (L["Reparto final "] .. b.split) or ""), "Polestar")
			n = n + 1
		end
	end
	return n
end

-- Progreso de una guía contra unos rangos (IDs de Polestar)
function T.Progress(g, ranks, live)
	local p = P()
	if not (p and p.State) then return nil end
	return p.State(asBuild(g), ranks or {}, UnitLevel("player") or 1, live and live.live and live.live.granted)
end

---------------------------------------------------------------------------
-- La pestaña
---------------------------------------------------------------------------

local pane, treeView, askView, text, nameLabel, nameEdit, status, editBtn, useBtn, delBtn
local bar, banner, legend, emptyView, askBtn, guideList, showView
local nodeUI, lines, headers, guideRows = {}, {}, {}, {}
local editing = false
local confirmDelete = 0

local function say(msg, bad)
	if status then status:SetText((bad and "|cffff6060" or "|cffd9c2ff") .. msg .. "|r") end
end

local function iconOf(spell)
	if not spell then return 134400 end
	local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell)
	return tex or (GetSpellTexture and GetSpellTexture(spell)) or 134400
end

local GOALS = { nivel = L["subir de nivel rápido"], mazmorras = L["mazmorras y bandas"], jcj = "JcJ" }
local RULES = { pvp = L["reino JcJ (te pueden atacar mientras subes)"], pve = L["reino JcE"] }
local STYLES = { facil = L["fácil y seguro"], dano = L["máximo daño"] }

-- El árbol para el agente: IDs y nombres, para que devuelva la build punto por punto
local function treeFacts()
	local data = T.Tree()
	if not data then return {} end
	local ids = {}
	for id in pairs(data.nodes) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b)
		local x, y = data.nodes[a], data.nodes[b]
		if x.spec ~= y.spec then return x.spec < y.spec end
		if x.row ~= y.row then return x.row < y.row end
		return x.col < y.col
	end)
	local out, chunk = {}, {}
	for _, id in ipairs(ids) do
		local n = data.nodes[id]
		chunk[#chunk + 1] = ("%d %s (máx %d, %s fila %d)"):format(id, T.Name(id), n.max, specName(data, n.spec), n.row)
		if #chunk == 5 then out[#out + 1] = "árbol: " .. table.concat(chunk, "; "); chunk = {} end
	end
	if #chunk > 0 then out[#out + 1] = "árbol: " .. table.concat(chunk, "; ") end
	return out
end

local function request()
	local m = mine()
	local _, class = UnitClass("player")
	local facts = {
		"pedido talentos",
		("talentos actuales: %s"):format(T.Current()),
		("pref objetivo: %s; reglas: %s; estilo: %s%s"):format(GOALS[m.goal], RULES[m.rules], STYLES[m.style],
			m.extra ~= "" and ("; además: " .. m.extra) or ""),
	}
	for _, f in ipairs(treeFacts()) do facts[#facts + 1] = f end
	local q = (L["Recomiéndame una build de talentos para mi %s nivel %d"]):format(
		UnitClass("player") or class or "personaje", UnitLevel("player") or 0)
	local id, err = ns.Bridge.Send(q, nil, facts, "talents")
	if id then
		text:SetText(L["|cffd9c2ffEl orbe consulta las estrellas… (puede tardar un poco: busca guías actuales)|r"])
		ns.Float.SetState("thinking")
	else
		text:SetText("|cffff6060" .. tostring(err) .. "|r")
	end
end

local function setText(s)
	text:SetText(s)
	text:GetParent():SetHeight(text:GetStringHeight() + 10)
end

-- Vista "Pedir al orbe": tus preferencias y el texto de la última recomendación
local function buildAsk(f)
	local v = CreateFrame("Frame", nil, f)
	v:SetPoint("TOPLEFT", 0, -28)
	v:SetPoint("BOTTOMRIGHT")
	local m = mine()
	local function row(region, y, right)
		region:SetPoint("TOPLEFT", v, "TOPLEFT", 12, y)
		region:SetPoint("TOPRIGHT", v, "TOPRIGHT", right or -12, y)
	end
	local goal = W.Choice(v, L["Objetivo"], { { "nivel", L["Subir de nivel"] }, { "mazmorras", L["Mazmorras"] }, { "jcj", "JcJ" } },
		function() return mine().goal end, function(x) mine().goal = x end)
	row(goal, -4)
	local rules = W.Choice(v, L["Reglas del reino"], { { "pvp", "JcJ" }, { "pve", "JcE" } },
		function() return mine().rules end, function(x) mine().rules = x end)
	row(rules, -48)
	local style = W.Choice(v, L["Estilo"], { { "facil", L["Fácil y seguro"] }, { "dano", L["Máximo daño"] } },
		function() return mine().style end, function(x) mine().style = x end)
	row(style, -92)

	local extra = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
	extra:SetHeight(22)
	extra:SetPoint("TOPLEFT", v, "TOPLEFT", 18, -154)
	extra:SetPoint("TOPRIGHT", v, "TOPRIGHT", -156, -154)
	extra:SetAutoFocus(false)
	extra:SetMaxLetters(120)
	extra:SetText(m.extra or "")
	extra:SetScript("OnTextChanged", function(self) mine().extra = self:GetText() end)
	extra:SetScript("OnEscapePressed", extra.ClearFocus)
	extra:SetScript("OnEnterPressed", function(self) self:ClearFocus(); request() end)
	local hint = extra:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("BOTTOMLEFT", extra, "TOPLEFT", -4, 2)
	hint:SetText(L["Algo más (opcional): \"juego con un amigo sacerdote\"…"])

	local ask = W.OrbButton(v, L["Recomendar build"], 136, 26, request)
	ask:SetPoint("TOPRIGHT", v, "TOPRIGHT", -12, -152)

	local scroll = CreateFrame("ScrollFrame", nil, v, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", v, "TOPLEFT", 12, -188)
	scroll:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -30, 10)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("TOPLEFT")
	text:SetJustifyH("LEFT")
	text:SetJustifyV("TOP")
	scroll:SetScript("OnSizeChanged", function(_, w)
		content:SetWidth(w)
		text:SetWidth(w - 4)
		content:SetHeight(text:GetStringHeight() + 10)
	end)
	text:SetText(m.build ~= "" and m.build or
		L["|cff9d9d9dElige tus preferencias y pulsa Recomendar build. El orbe te arma una guía nueva y te la muestra en el árbol.|r"])
	return v
end

-- Árbol ------------------------------------------------------------------

local function tooltip(self, id)
	local data = T.Tree()
	local n = data.nodes[id]
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if n.spell and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(n.spell) else GameTooltip:SetText(T.Name(id), 1, 1, 1) end
	local g = T.Shown()
	if g then
		local orders = {}
		for i, p in ipairs(g.picks) do if p[1] == id then orders[#orders + 1] = "#" .. i end end
		if #orders > 0 then
			GameTooltip:AddLine((L["Guía «%s»: %d/%d, puntos %s"]):format(g.name, T.Planned(g)[id], n.max,
				table.concat(orders, ", ")), 0.85, 0.76, 1, true)
		else
			GameTooltip:AddLine((L["Guía «%s»: no lo usa"]):format(g.name), 0.6, 0.6, 0.6, true)
		end
	end
	if editing then GameTooltip:AddLine(L["Clic: sumar un punto · Clic derecho: quitar"], 0.25, 1, 0.25, true) end
	GameTooltip:Show()
end

local function onNode(id, button)
	if not editing then return say(L["Para cambiar la guía pulsa «Editar puntos»."]) end
	local g = T.Shown()
	if not g then return say(L["crea o elige una guía primero"], true) end
	local ok, err
	if button == "RightButton" then ok, err = T.RemovePoint(g, id) else ok, err = T.AddPoint(g, id) end
	if not ok then say(L["No se puede: "] .. err, true) end
	T.Refresh(not ok)
end

local function nodeButton(id, n)
	local b = CreateFrame("Button", nil, treeView)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.border = b:CreateTexture(nil, "BACKGROUND")
	b.border:SetPoint("TOPLEFT", -2, 2)
	b.border:SetPoint("BOTTOMRIGHT", 2, -2)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexture(iconOf(n.spell))
	b.rank = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.rank:SetPoint("BOTTOMRIGHT", 4, -3)
	b.order = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.order:SetPoint("TOPLEFT", -3, 3)
	b:SetScript("OnClick", function(_, btn) onNode(id, btn) end)
	b:SetScript("OnEnter", function(self) tooltip(self, id) end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- Posiciones según el tamaño de la pestaña: 3 ramas de 4 columnas
local function layout()
	local data = T.Tree()
	if not (data and treeView) then return end
	local w, h = treeView:GetWidth() or 400, treeView:GetHeight() or 300
	local rows = 1
	for _, n in pairs(data.nodes) do rows = math.max(rows, n.row) end
	local gap, head = 10, 16
	local cell = math.floor(math.min((w - 2 * gap) / 12, (h - head) / rows))
	local size = math.max(14, math.floor(cell * 0.74))
	local left = math.floor((w - (12 * cell + 2 * gap)) / 2)
	for s = 1, 3 do
		local hd = headers[s]
		hd:ClearAllPoints()
		hd:SetPoint("TOPLEFT", treeView, "TOPLEFT", left + (s - 1) * (4 * cell + gap), 0)
		hd:SetWidth(4 * cell)
	end
	for id, n in pairs(data.nodes) do
		local b = nodeUI[id]
		b:SetSize(size, size)
		b:ClearAllPoints()
		b:SetPoint("CENTER", treeView, "TOPLEFT",
			left + (n.spec - 1) * (4 * cell + gap) + (n.col - 0.5) * cell,
			-(head + (n.row - 0.5) * cell))
	end
end

local function buildTree(f)
	treeView = CreateFrame("Frame", nil, f)
	treeView:SetPoint("TOPLEFT", 0, -86)
	treeView:SetPoint("BOTTOMRIGHT", 0, 40)
	local data = T.Tree()
	if not data then
		local t = treeView:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		t:SetPoint("TOPLEFT", 8, -8)
		t:SetPoint("TOPRIGHT", -8, -8)
		t:SetJustifyH("LEFT")
		t:SetText(L["Para dibujar el árbol necesito el addon Polestar (trae el árbol de talentos de Forever). "] ..
			L["Igual puedes pedirle una build al orbe en «Pedir al orbe»."])
		return
	end
	for s = 1, 3 do
		local hd = treeView:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		hd:SetJustifyH("CENTER")
		headers[s] = hd
	end
	for _, e in ipairs(data.edges or {}) do
		local a, b = data.nodes[e[1]], data.nodes[e[2]]
		if a and b then
			lines[#lines + 1] = { from = e[1], to = e[2], line = treeView:CreateLine(nil, "BACKGROUND") }
		end
	end
	for id, n in pairs(data.nodes) do nodeUI[id] = nodeButton(id, n) end
	for _, l in ipairs(lines) do
		l.line:SetThickness(2)
		l.line:SetStartPoint("BOTTOM", nodeUI[l.from])
		l.line:SetEndPoint("TOP", nodeUI[l.to])
	end
	treeView:SetScript("OnSizeChanged", layout)
	layout()
end

local function drawTree(quiet)
	local data = T.Tree()
	if not (data and treeView) then return end
	local g = T.Shown()
	local live = T.Live()
	local learned = live and live.active or {}
	local planned = g and T.Planned(g) or {}
	local st = g and T.Progress(g, learned, live)
	local first = {}
	if g then for i, p in ipairs(g.picks) do first[p[1]] = first[p[1]] or i end end
	local perSpec = { 0, 0, 0 }
	for id, n in pairs(data.nodes) do
		local b = nodeUI[id]
		local have, plan = learned[id] or 0, planned[id] or 0
		perSpec[n.spec] = perSpec[n.spec] + plan
		local isNext = st and st.next and st.next.node == id
		if isNext then b.border:SetColorTexture(0.75, 0.45, 1)
		elseif have > 0 and have >= plan then b.border:SetColorTexture(0.25, 0.9, 0.25)
		elseif plan > 0 then b.border:SetColorTexture(1, 0.82, 0)
		else b.border:SetColorTexture(0.2, 0.2, 0.2) end
		b.icon:SetDesaturated(plan == 0 and have == 0)
		b.icon:SetAlpha((plan > 0 or have > 0) and 1 or 0.55)
		local shownRank = math.max(have, plan)
		b.rank:SetText(shownRank > 0 and (have .. "/" .. (plan > 0 and plan or n.max)) or "")
		local nxt = st and st.nodeNext[id]
		b.order:SetText(nxt and ("|cffffd200" .. nxt.order .. "|r") or (plan > 0 and "|TInterface\\RaidFrame\\ReadyCheck-Ready:10|t" or ""))
		if not st and first[id] then b.order:SetText("|cffffd200" .. first[id] .. "|r") end
	end
	for s = 1, 3 do headers[s]:SetText((L["%s |cffffd200%d|r"]):format(specName(data, s), perSpec[s])) end
	for _, l in ipairs(lines) do
		if (planned[l.from] or 0) > 0 and (planned[l.to] or 0) > 0 then l.line:SetColorTexture(1, 0.82, 0, 0.9)
		else l.line:SetColorTexture(0.4, 0.4, 0.4, 0.6) end
	end
	if quiet then return end
	if not g then return end
	local a, b, c = perSpec[1], perSpec[2], perSpec[3]
	local msg = (L["%d/%d puntos (%d/%d/%d)"]):format(#g.picks, T.MAX_POINTS, a, b, c)
	if editing then
		msg = msg .. L[" · Clic: sumar · Clic derecho: quitar"]
	elseif st and st.next then
		msg = msg .. (L[" · Próximo: %s %d/%d (punto #%d)"]):format(T.Name(st.next.node, live and live.valid),
			st.next.rank, data.nodes[st.next.node].max, st.next.order)
		if st.unspent > 0 then msg = msg .. (L[" · |cff40ff40%d sin gastar|r"]):format(st.unspent) end
	elseif st and st.status == "complete" then
		msg = msg .. L[" · ¡guía completa!"]
	end
	say(msg)
end

-- Lista "Mis guías" a la izquierda: una fila por guía, la que está en uso con un visto verde.
local function drawList()
	local m = mine()
	for i = 1, math.max(#m.guides, #guideRows) do
		local r, g = guideRows[i], m.guides[i]
		if not r and g then
			r = CreateFrame("Button", nil, guideList)
			r:SetHeight(32)
			r:SetPoint("TOPLEFT", 0, -(i - 1) * 34)
			r:SetPoint("RIGHT", guideList, "RIGHT")
			r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			r.bg = r:CreateTexture(nil, "BACKGROUND")
			r.bg:SetAllPoints()
			r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			r.name:SetPoint("TOPLEFT", 6, -3)
			r.name:SetPoint("RIGHT", -4, 0)
			r.name:SetJustifyH("LEFT")
			r.name:SetWordWrap(false)
			r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			r.sub:SetPoint("BOTTOMLEFT", 6, 3)
			r.index = i
			r:SetScript("OnClick", function(self)
				mine().view = self.index
				editing = false
				showView("tree")
			end)
			guideRows[i] = r
		end
		if r then
			r:SetShown(g and true or false)
			if g then
				local on = m.active == i
				r.bg:SetColorTexture(0.55, 0.35, 0.9, m.view == i and 0.35 or 0.08)
				r.name:SetText((on and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. g.name)
				r.sub:SetText((L["%d/%d puntos%s"]):format(#g.picks, T.MAX_POINTS, on and L[" · |cff40ff40en uso|r"] or ""))
			end
		end
	end
end

local function shown(region, v) if region then region:SetShown(v and true or false) end end

-- Vuelve a pintar la pestaña (y las marcas en la ventana del juego)
function T.Refresh(keepStatus)
	if pane then
		local m = mine()
		local g = T.Shown()
		local asking = m.tab == "ask"
		drawList()
		shown(askView, asking)
		shown(emptyView, not g and not asking)
		shown(bar, g and not asking)
		shown(treeView, g and not asking)
		shown(status, g and not asking)
		shown(legend, g and not asking)
		askBtn.text:SetText(asking and L["|cff40ff40Pedir al orbe|r"] or L["Pedir al orbe"])
		if g then
			local on = m.active == m.view
			nameLabel:SetText(g.name)
			useBtn.text:SetText(on and L["En uso en el juego"] or L["Usar en el juego"])
			useBtn:SetEnabled(not on)
			editBtn.text:SetText(editing and L["Terminar edición"] or L["Editar puntos"])
			delBtn.text:SetText(GetTime() - confirmDelete < 4 and L["¿Seguro?"] or L["Borrar"])
			if editing then
				banner:SetText(L["|cff40ff40EDITANDO|r  Clic en un talento: suma un punto · Clic derecho: quita uno · «Terminar edición» al acabar."])
				banner.bg:SetColorTexture(0.1, 0.4, 0.1, 0.4)
			elseif on then
				banner:SetText(L["Se marca en tu ventana de talentos (tecla N): el número es el orden y el anillo violeta, el siguiente punto."])
				banner.bg:SetColorTexture(0.3, 0.2, 0.45, 0.35)
			else
				banner:SetText(L["Solo la estás mirando. Pulsa «Usar en el juego» para que se marque en tu ventana de talentos."])
				banner.bg:SetColorTexture(0.25, 0.25, 0.25, 0.35)
			end
			if treeView and not asking then drawTree(keepStatus) end
		end
	end
	T.DrawOverlay()
end

showView = function(which)
	mine().tab = which
	T.Refresh()
end

local function importPolestar()
	local n = T.ImportPolestar()
	local m = mine()
	if n > 0 and not T.Shown() then m.view = #m.guides end
	showView("tree")
	say(n > 0 and (L["Agregué %d guías de Polestar: están en «Mis guías»."]):format(n)
		or L["Ya tienes las guías de Polestar (o no trae para tu clase)."], n == 0)
end

local function newGuide()
	T.NewGuide((L["Guía %d"]):format(#mine().guides + 1))
	editing = true
	showView("tree")
end

function T.Build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	pane = f
	local function btn(p, label, w, fn, tip, h)
		local b = W.OrbButton(p, label, w, h or 22, fn)
		b.tip = tip
		return b
	end

	-- Izquierda: mis guías y cómo conseguir una nueva
	local side = CreateFrame("Frame", nil, f)
	side:SetPoint("TOPLEFT", 6, -6)
	side:SetPoint("BOTTOMLEFT", 6, 6)
	side:SetWidth(170)
	local hd = side:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	hd:SetPoint("TOPLEFT", 4, -2)
	hd:SetText(L["Mis guías"])
	btn(side, L["+ Nueva guía"], 170, newGuide, L["Una guía vacía para armarla tú, punto por punto, en el árbol"]):SetPoint("BOTTOMLEFT", 0, 54)
	askBtn = btn(side, L["Pedir al orbe"], 170, function() showView("ask") end,
		L["El orbe busca guías actuales y te arma una según lo que quieras hacer"])
	askBtn:SetPoint("BOTTOMLEFT", 0, 28)
	btn(side, L["Traer de Polestar"], 170, importPolestar, L["Copia a «Mis guías» las builds que trae Polestar para tu clase"]):SetPoint("BOTTOMLEFT", 0, 2)
	guideList = CreateFrame("Frame", nil, side)
	guideList:SetPoint("TOPLEFT", 0, -22)
	guideList:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", 0, 84)
	-- shortcut: las guías que no caben quedan cortadas; con más de ~10, agregar desplazamiento
	if guideList.SetClipsChildren then guideList:SetClipsChildren(true) end

	-- Derecha: la guía elegida
	local main = CreateFrame("Frame", nil, f)
	main:SetPoint("TOPLEFT", side, "TOPRIGHT", 12, 0)
	main:SetPoint("BOTTOMRIGHT", -6, 6)

	bar = CreateFrame("Frame", nil, main)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(80)
	delBtn = btn(bar, L["Borrar"], 64, function()
		local m = mine()
		if not T.Shown() then return end
		if GetTime() - confirmDelete > 4 then confirmDelete = GetTime(); return T.Refresh() end
		confirmDelete = 0
		table.remove(m.guides, m.view)
		if m.active == m.view then m.active = nil elseif m.active and m.active > m.view then m.active = m.active - 1 end
		m.view = #m.guides > 0 and math.min(m.view, #m.guides) or nil
		editing = false
		T.Refresh()
	end, L["Borra esta guía (pulsa dos veces)"])
	delBtn:SetPoint("TOPRIGHT", 0, 0)
	local copy = btn(bar, L["Copiar"], 64, function()
		local g = T.Shown()
		if not g then return end
		local picks = {}
		for i, p in ipairs(g.picks) do picks[i] = { p[1], p[2] } end
		T.NewGuide(g.name .. L[" (copia)"], picks, g.notes, g.source)
		T.Refresh()
	end, L["Una copia para cambiarla sin tocar la original"])
	copy:SetPoint("RIGHT", delBtn, "LEFT", -4, 0)
	local ren = btn(bar, L["Renombrar"], 84, function()
		local g = T.Shown()
		if not g then return end
		nameLabel:Hide()
		nameEdit:SetText(g.name)
		nameEdit:Show()
		nameEdit:HighlightText()
	end)
	ren:SetPoint("RIGHT", copy, "LEFT", -4, 0)

	nameLabel = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	nameLabel:SetPoint("LEFT", bar, "TOPLEFT", 2, -11)
	nameLabel:SetPoint("RIGHT", ren, "LEFT", -8, 0)
	nameLabel:SetJustifyH("LEFT")
	nameLabel:SetWordWrap(false)
	nameEdit = CreateFrame("EditBox", nil, bar, "InputBoxTemplate")
	nameEdit:SetHeight(20)
	nameEdit:SetPoint("LEFT", bar, "TOPLEFT", 6, -11)
	nameEdit:SetPoint("RIGHT", ren, "LEFT", -8, 0)
	nameEdit:SetAutoFocus(true)
	nameEdit:SetMaxLetters(40)
	nameEdit:Hide()
	nameEdit:SetScript("OnEnterPressed", function(self)
		local g, s = T.Shown(), self:GetText():match("^%s*(.-)%s*$")
		if g and s ~= "" then g.name = s end
		self:Hide()
		nameLabel:Show()
		T.Refresh()
	end)
	nameEdit:SetScript("OnEscapePressed", function(self) self:Hide(); nameLabel:Show() end)

	useBtn = btn(bar, L["Usar en el juego"], 150, function()
		mine().active = mine().view
		T.Refresh(true)
		say(L["Listo: abre tus talentos (N) y verás el orden marcado."])
	end, L["Marca esta guía en la ventana de talentos del juego. Solo una guía se usa a la vez."], 26)
	useBtn:SetPoint("TOPLEFT", 0, -26)
	editBtn = btn(bar, L["Editar puntos"], 150, function()
		editing = not editing
		T.Refresh()
	end, L["Cambia la guía con clics en el árbol"], 26)
	editBtn:SetPoint("LEFT", useBtn, "RIGHT", 6, 0)

	banner = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	banner:SetPoint("TOPLEFT", 4, -58)
	banner:SetPoint("TOPRIGHT", -4, -58)
	banner:SetHeight(20)
	banner:SetJustifyH("LEFT")
	banner.bg = bar:CreateTexture(nil, "BACKGROUND")
	banner.bg:SetPoint("TOPLEFT", banner, "TOPLEFT", -4, 2)
	banner.bg:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", 4, -2)

	legend = main:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	legend:SetPoint("BOTTOMLEFT", 4, 22)
	legend:SetPoint("BOTTOMRIGHT", -4, 22)
	legend:SetJustifyH("LEFT")
	legend:SetText(L["Bordes: |cffbf73ffvioleta|r el próximo punto · |cff40e640verde|r ya lo tienes · |cffffd100dorado|r en la guía · "] ..
		L["gris sin usar · número = orden"])
	status = main:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("BOTTOMLEFT", 4, 4)
	status:SetPoint("BOTTOMRIGHT", -4, 4)
	status:SetJustifyH("LEFT")
	status:SetWordWrap(false)

	-- Sin guías: tres caminos, grandes
	emptyView = CreateFrame("Frame", nil, main)
	emptyView:SetAllPoints()
	local et = emptyView:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	et:SetPoint("TOP", 0, -50)
	et:SetWidth(380)
	et:SetText(L["|cffffd200Aún no tienes guías de talentos.|r\n\nUna guía es el orden en que gastas tus puntos. "] ..
		L["El orbe la marca en tu ventana de talentos para que sepas cuál toca. ¿Cómo quieres empezar?"])
	local e1 = btn(emptyView, L["Pedir al orbe una build"], 260, function() showView("ask") end, nil, 30)
	e1:SetPoint("TOP", et, "BOTTOM", 0, -24)
	local e2 = btn(emptyView, L["Usar las de Polestar"], 260, importPolestar, nil, 30)
	e2:SetPoint("TOP", e1, "BOTTOM", 0, -10)
	local e3 = btn(emptyView, L["Crear una a mano"], 260, newGuide, nil, 30)
	e3:SetPoint("TOP", e2, "BOTTOM", 0, -10)

	buildTree(main)
	askView = buildAsk(main)
	btn(askView, L["« Volver a mis guías"], 150, function() showView("tree") end):SetPoint("BOTTOMLEFT", askView, "TOPLEFT", 0, 4)
	f:SetScript("OnShow", function() T.Refresh() end)
	showView(mine().tab == "ask" and "ask" or "tree")
	return f
end

-- La build que mandó el agente: el texto, y si trae puntos, una guía nueva en el árbol.
-- actions: "talents:104960,104960,104961,..." (un ID por punto, en orden)
function T.Show(build, actions)
	local m = mine()
	m.build = build
	if text then setText(build) end
	local list = (actions or ""):match("^talents:([%d,]+)$")
	if not list then return end
	local ids = {}
	for id in list:gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
	local g = T.NewGuide((L["Del orbe (nivel %d)"]):format(UnitLevel("player") or 0), T.FromIds(ids), build, "orbe")
	local errs = T.Check(g)
	-- quedarse con lo válido: hasta el primer punto imposible
	if #errs > 0 then
		local bad = tonumber(errs[1]:match("#(%d+)")) or (#g.picks + 1)
		for i = #g.picks, bad, -1 do g.picks[i] = nil end
	end
	m.active = m.view
	editing = false
	if pane then showView("tree") end
	if #errs > 0 then say((L["Guía nueva: %d puntos (corté desde el #%d: %s)."]):format(#g.picks, #g.picks + 1, why(errs[1])), true)
	else say((L["Guía nueva del orbe: %d puntos, ya es tu guía activa."]):format(#g.picks)) end
	T.Refresh(true)
end

---------------------------------------------------------------------------
-- Marcas en la ventana de talentos del juego (PlayerSpellsFrame.TalentsFrame).
-- Solo agregados encima (HookScript y marcos propios): nada de Blizzard se reemplaza.
---------------------------------------------------------------------------

local marks, hooked = {}, setmetatable({}, { __mode = "k" })
T.marks = marks

local function gameFrame() return PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame end

local function mark(f, button)
	local m = marks[button]
	if m then return m end
	m = CreateFrame("Frame", nil, f)
	m:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
	m:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -4)
	m:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
	m.ring = m:CreateTexture(nil, "OVERLAY")
	m.ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	m.ring:SetBlendMode("ADD")
	m.ring:SetVertexColor(0.75, 0.45, 1)
	m.ring:SetPoint("CENTER")
	m.ring:SetSize(button:GetWidth() * 1.9, button:GetHeight() * 1.9)
	m.bg = m:CreateTexture(nil, "OVERLAY")
	m.bg:SetColorTexture(0.1, 0.02, 0.18, 0.85)
	m.bg:SetSize(18, 13)
	m.bg:SetPoint("TOPRIGHT", m, "TOPRIGHT", 2, 2)
	m.num = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	m.num:SetPoint("CENTER", m.bg, "CENTER")
	marks[button] = m
	return m
end

local function hideMarks() for _, m in pairs(marks) do m:Hide() end end

local function tooltipLine(button)
	local g, live = T.Active(), T.Live()
	if not (g and live and GameTooltip:GetOwner() == button) then return end
	local id = live.valid.back[button:GetNodeID()]
	local st = id and T.Progress(g, live.staged, live)
	local pick = st and st.nodeNext[id]
	if pick then
		GameTooltip:AddLine((L["Orbe: punto #%d, rango %d (guía «%s»)%s"]):format(pick.order, pick.rank, g.name,
			st.next == pick and L[" — el siguiente"] or ""), 0.75, 0.45, 1, true)
		GameTooltip:Show()
	end
end

function T.DrawOverlay()
	local f = gameFrame()
	if not (f and f.EnumerateAllTalentButtons) then return end
	if InCombatLockdown() or not f:IsShown() or (f.IsInspecting and f:IsInspecting()) then return hideMarks() end
	local g, live = T.Active(), T.Live()
	if not (g and live) then return hideMarks() end
	local st = T.Progress(g, live.staged, live)
	if not st then return hideMarks() end
	local seen = {}
	for button in f:EnumerateAllTalentButtons() do
		local liveID = button.GetNodeID and button:GetNodeID()
		local id = liveID and live.valid.back[liveID]
		if not hooked[button] and button.HookScript then
			button:HookScript("OnEnter", tooltipLine)
			hooked[button] = true
		end
		local pick = id and st.nodeNext[id]
		if pick then
			local m = mark(f, button)
			m.num:SetText(pick.order)
			m.ring:SetShown(st.next == pick)
			m:Show()
			seen[m] = true
		end
	end
	for _, m in pairs(marks) do if not seen[m] then m:Hide() end end
end

local attached = false
local function attach()
	local f = gameFrame()
	if attached or not f then return end
	attached = true
	f:HookScript("OnShow", function() C_Timer.After(0, T.DrawOverlay) end)
	if EventRegistry and EventRegistry.RegisterCallback then
		local function q() C_Timer.After(0, T.DrawOverlay) end
		EventRegistry:RegisterCallback("TalentFrameBase.ButtonsUpdated", q, T)
		EventRegistry:RegisterCallback("TalentFrameBase.ConfigUpdated", q, T)
	end
end

ns.On("ADDON_LOADED", function(name) if name == "Blizzard_PlayerSpells" then attach() end end)
ns.On("PLAYER_LOGIN", attach)
for _, ev in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_REGEN_ENABLED" }) do
	ns.On(ev, function() if ns.db then T.Refresh(true) end end)
end
ns.On("PLAYER_REGEN_DISABLED", hideMarks)

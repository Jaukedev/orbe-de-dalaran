-- La ventana del orbe: el marco de siempre de WoW, con el orbe como retrato,
-- la conversación arriba y la pregunta abajo, con botones de orbe.

local _, ns = ...
local L = ns.L
local Win = {}
ns.Window = Win
local W, Links = ns.Widgets, ns.Links

local frame, log, box, askBtn, goBtn, orbGlow, pulse, panes
local lastActions = {}

local GOLD, GREY, YOU = "|cffffd200", "|cff9d9d9d", "|cff8ec5ff"

local function save()
	local p, _, _, x, y = frame:GetPoint()
	local w = ns.db.window
	w.point, w.x, w.y = p, x, y
	w.w, w.h = frame:GetSize()
end

local build

-- Escribe en la conversación y en el historial guardado.
local function say(text, keep)
	if not log then build() end -- p. ej. una respuesta que llega con el orbe minimizado desde el inicio
	for l in (text .. "\n"):gmatch("(.-)\n") do log:AddMessage(l) end
	if keep ~= false then
		local h = ns.db.history
		h[#h + 1] = text
		while #h > ns.HISTORY_KEPT do table.remove(h, 1) end
	end
end
Win.Say = say

local function setThinking(on)
	if on then pulse:Play() else pulse:Stop(); orbGlow:SetAlpha(0) end
	ns.Float.SetState(on and "thinking" or "idle")
end

local function setActions(actions)
	lastActions = actions or {}
	goBtn:SetEnabled(#lastActions > 0)
	goBtn.tip = lastActions[1] and lastActions[1].label or L["Pregunta por un lugar, un PNJ o una misión para poder llevarte."]
end

local function actionLinks(actions)
	local out = {}
	for i, a in ipairs(actions or {}) do
		out[#out + 1] = Links.Orbe("go:" .. i, a.label or L["Llevarme"])
	end
	return #out > 0 and ("  " .. table.concat(out, " ")) or ""
end

-- Iconos y colores de las respuestas -------------------------------------------

local function tex(path, size) return ("|T%s:%d:%d|t"):format(path, size or 14, size or 14) end
local ICON = {
	orb = tex(ns.MEDIA .. "Orb", 16),
	quest = tex("Interface\\GossipFrame\\AvailableQuestIcon"),
	npc = tex("Interface\\GossipFrame\\GossipGossipIcon"),
	map = tex("Interface\\Icons\\INV_Misc_Map_01"),
	object = tex("Interface\\Icons\\INV_Misc_Gear_01"),
	source = tex("Interface\\Icons\\INV_Misc_Book_09"),
	note = tex("Interface\\FriendsFrame\\InformationIcon"),
}
local C = { text = "|cffffffff", head = "|cffffd200", bullet = "|cffb48cff", coord = "|cff8ec5ff", done = "|cff40ff40", dim = "|cff9d9d9d" }
Win.ICON = ICON

-- Las respuestas vienen con marcas: {mapa:1440}, {mision:513}, {pnj:12696},
-- {item:3496}, {objeto:31}, "## Título", "- lista", "Nota:", "Fuente:". Aquí se
-- vuelven nombres en tu idioma con su icono, enlaces del juego (descripción al
-- pasar el ratón), un [ir] que abre la ruta en Polestar, y colores por tipo.
function Win.Render(text)
	local Q = ns.Engine.DB()
	local function go(kind, id) return " " .. Links.Orbe(("go:%s:%d"):format(kind, id), "ir") end
	text = tostring(text)
	text = text:gsub("{mapa:(%d+)}", function(id)
		local info = C_Map.GetMapInfo(tonumber(id))
		return ICON.map .. " " .. C.text .. (info and info.name or L["esa zona"]) .. "|r"
	end)
	text = text:gsub("{mision:(%d+)}", function(id)
		id = tonumber(id)
		local title = (Q and Q.GetQuestTitle(id)) or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id))
		return ICON.quest .. Links.Quest(id, title) .. go("quest", id)
	end)
	text = text:gsub("{pnj:(%d+)}", function(id)
		id = tonumber(id)
		local npc = Q and Q.GetNpc(id)
		return ICON.npc .. " " .. C.head .. (npc and npc.name or "PNJ") .. "|r" .. go("npc", id)
	end)
	text = text:gsub("{objeto:(%d+)}", function(id)
		id = tonumber(id)
		local o = Q and Q.GetObject(id)
		return ICON.object .. " " .. C.head .. (o and o.name or "objeto") .. "|r" .. go("object", id)
	end)
	text = text:gsub("{item:(%d+)}", function(id)
		id = tonumber(id)
		local item = Q and Q.GetItem(id)
		local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
		local icon = getIcon and getIcon(id)
		return (icon and (tex(icon) .. " ") or "") .. Links.Item(id, item and item.name)
	end)
	-- coordenadas en celeste, progreso "3/10" en verde
	text = text:gsub("%((%-?%d+%.?%d*), (%-?%d+%.?%d*)%)", C.coord .. "(%1, %2)|r")
	text = text:gsub("(%d+)/(%d+)", C.done .. "%1/%2|r")

	local out, first = {}, true
	for l in (text .. "\n"):gmatch("(.-)\n") do
		local h = l:match("^%s*##%s*(.+)$")
		local li = l:match("^%s*[-*]%s+(.+)$") or l:match("^%s*•%s*(.+)$") or l:match("^%s*·%s*(.+)$")
		local note = l:match("^%s*Nota:%s*(.+)$")
		local src = l:match("^%s*Fuentes?:%s*(.+)$")
		if h then
			out[#out + 1] = " " -- aire antes de cada sección
			out[#out + 1] = C.head .. "— " .. h .. " —|r"
		elseif li then
			out[#out + 1] = "   " .. C.bullet .. "•|r " .. li
		elseif note then
			out[#out + 1] = ICON.note .. " " .. C.dim .. note .. "|r"
		elseif src then
			out[#out + 1] = ICON.source .. " " .. C.dim .. src .. "|r"
		elseif l:match("%S") and first then
			out[#out + 1] = C.text .. l .. "|r" -- la respuesta directa, en blanco
		else
			out[#out + 1] = l
		end
		if l:match("%S") then first = false end
	end
	return table.concat(out, "\n")
end

-- Una respuesta (del motor o del programa) en la ventana.
local function show(answer)
	if not frame then build() end
	setThinking(false)
	if not frame:IsShown() then ns.Float.AddUnread() end -- llegó con la ventana minimizada
	say(" \n" .. ICON.orb .. " " .. Win.Render(answer.text) .. actionLinks(answer.actions))
	setActions(answer.actions)
	if ns.db.autoGuide and answer.actions and answer.actions[1] then ns.Guide.Do(answer.actions[1]) end
end
Win.ShowAnswer = show

-- Preguntar ---------------------------------------------------------------------

function ns.Ask(question)
	question = (question or ""):match("^%s*(.-)%s*$")
	if question == "" then return end
	Win.Show()
	-- tu pregunta bien distinta de las respuestas: una raya celeste, el icono de tu clase y texto claro
	local _, cls = UnitClass("player")
	local icon = cls and ("|TInterface\\Icons\\ClassIcon_" .. cls:sub(1, 1) .. cls:sub(2):lower() .. ":16:16|t ") or ""
	local rule = "|TInterface\\Buttons\\WHITE8X8:2:340:0:0:8:8:0:8:0:8:90:160:255|t"
	say(" \n" .. rule .. "\n" .. icon .. YOU .. L["Tú:|r |cffd6ecff"] .. question .. "|r")
	local answer, found, intent = ns.Engine.Answer(question)
	if answer then return show(answer) end
	-- El motor no lo sabe: al modelo, con lo que encontró como pistas.
	if ns.db.bridge and ns.Bridge.Ready() then
		local id, why = ns.Bridge.Send(Links.Parse(question).plain, found)
		if id then
			setThinking(true)
			say(GREY .. L["El orbe se nubla mientras piensa…|r"], false)
			-- la primera respuesta tarda más (el modelo despierta); a los 60 s algo pasa
			C_Timer.After(60, function()
				if ns.Bridge.IsPending(id) then
					say(GREY .. L["Sigo esperando… El programa Orbe arranca solo con Windows; si reiniciaste "] ..
						L["hace poco, espera un momento. Si no, ábrelo desde el escritorio: responde lo que "] ..
						L["preguntaste en los últimos 10 minutos.|r"], false)
					ns.Float.SetState("waiting")
				end
			end)
			return
		end
		say(GREY .. L["No pude preguntarle al modelo: "] .. tostring(why) .. "|r", false)
	end
	if found and found[1] then
		local opts = {}
		for i = 1, math.min(#found, 5) do
			local c = found[i]
			opts[#opts + 1] = Links.Orbe(("ask:%s:%d"):format(c.kind, c.id), c.name .. " (" .. ns.Search.KIND_NAME[c.kind] .. ")")
		end
		show({ text = L["No estoy seguro de qué buscas. ¿Es alguno de estos? "] .. table.concat(opts, " ") })
	else
		show({ text = L["No lo sé. Prueba con el nombre de una misión, un PNJ o un objeto, o pégalo con Shift+clic."] })
	end
end

-- Respuesta del programa Orbe (Bridge.lua). actions: "npc:123,quest:456" o "route:1,2,3|Título"
function ns.OnReply(_, text, actions, kind)
	if not frame then build() end
	if kind == "cfg" then return ns.Settings.Status(text) end
	if kind == "talents" then
		ns.Talents.Show(Win.Render(text), actions)
		ns.Float.SetState("idle")
		if not frame:IsShown() then ns.Float.AddUnread() end
		return
	end
	local list = {}
	for part in (actions or ""):gmatch("[^,;]+") do
		local kind, id = part:match("^(%a+):(%d+)$")
		if kind then list[#list + 1] = { kind = kind, id = tonumber(id), label = L["Llevarme"] } end
	end
	local route, title = (actions or ""):match("^route:([%d, ]+)|?(.*)$")
	if route then
		local qs = {}
		for id in route:gmatch("%d+") do qs[#qs + 1] = tonumber(id) end
		list = { { kind = "route", quests = qs, title = title ~= "" and title or L["ruta del orbe"], label = L["Seguir la ruta con Polestar"] } }
	end
	local guide = (actions or ""):match("^guide:(%a+)$")
	if guide and ns.Vitrina.GUIDES[guide] then
		list = { { kind = "guide", name = guide, label = L["Abrir la guía de "] .. ns.Vitrina.GUIDES[guide].title:lower() .. L[" en Polestar"] } }
	end
	if not ns.Guide.HasPolestar() then -- sin Polestar solo las guías (marca en el mapa); el resto no tiene ruta
		local keep = {}
		for _, a in ipairs(list) do
			if a.kind == "guide" then a.label = L["Marcar en el mapa: "] .. ns.Vitrina.GUIDES[a.name].title:lower(); keep[#keep + 1] = a end
		end
		list = keep
	end
	-- nombres de verdad en los botones
	local Q = ns.Engine.DB()
	for _, a in ipairs(list) do
		if Q and a.kind == "npc" then local n = Q.GetNpc(a.id); a.label = n and (L["Llevarme con "] .. n.name) or a.label end
		if Q and a.kind == "quest" then a.label = L["Llevarme: "] .. (Q.GetQuestTitle(a.id) or L["misión"]) end
	end
	show({ text = text, actions = list })
	if ns.Voice then ns.Voice(text) end
end

-- Abrir la ruta de una acción, y decir qué se hizo (guía de Polestar o del orbe).
local function doAction(act)
	local ok, why, info = ns.Guide.Do(act)
	if not ok then
		say(GREY .. L["No pude abrir la ruta: "] .. tostring(why) .. "|r", false)
	elseif info then
		say(GREY .. info .. "|r", false)
	end
end

-- Clic en un enlace de la conversación.
local function onLink(_, link, text, button)
	local kind, a, b = link:match("^orbe:(%a+):?([^:]*):?(.*)$")
	if kind == "go" then
		-- "go:2" = la acción 2 de la última respuesta; "go:npc:12696" = un [ir] dentro del texto
		local act = tonumber(a) and lastActions[tonumber(a)] or (tonumber(b) and { kind = a, id = tonumber(b) })
		if act then doAction(act) end
	elseif kind == "ask" then
		local ans = ns.Engine.AnswerFor(a, tonumber(b))
		if ans then show(ans) end
	elseif not kind then
		SetItemRef(link, text, button)
	end
end

-- La ventana -------------------------------------------------------------------

function build()
	local f = CreateFrame("Frame", "OrbeDeDalaranFrame", UIParent, "ButtonFrameTemplate")
	frame = f
	local w = ns.db.window
	w.w, w.h = math.max(w.w, 440), math.max(w.h, 440) -- la pestaña Talentos necesita este espacio
	f:SetSize(w.w, w.h)
	f:SetPoint(w.point, UIParent, w.point, w.x, w.y)
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:SetResizable(true)
	if f.SetResizeBounds then f:SetResizeBounds(340, 260, 900, 800) end
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function() f:StopMovingOrSizing(); save() end)
	-- minimizada, queda el orbe flotante; abierta, el flotante se va y lo pendiente se da por leído
	f:SetScript("OnHide", function() ns.db.window.shown = false; ns.Float.Show() end)
	f:SetScript("OnShow", function() ns.db.window.shown = true; ns.Float.Hide(); ns.Float.ClearUnread() end)
	tinsert(UISpecialFrames, "OrbeDeDalaranFrame") -- Escape la cierra

	if f.SetTitle then f:SetTitle(L["Orbe de Dalaran"]) end
	if f.SetPortraitToAsset then
		f:SetPortraitToAsset(ns.MEDIA .. "Orb")
	elseif f.portrait then
		f.portrait:SetTexture(ns.MEDIA .. "Orb")
	end
	if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(f) end

	-- el orbe del retrato brilla mientras piensa
	local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
	orbGlow = (portrait and portrait:GetParent() or f):CreateTexture(nil, "OVERLAY")
	orbGlow:SetTexture(ns.MEDIA .. "Orb")
	orbGlow:SetBlendMode("ADD")
	orbGlow:SetAllPoints(portrait or f)
	orbGlow:SetAlpha(0)
	pulse = W.Pulse(orbGlow)

	-- clic en el orbe del retrato: minimizar al orbe flotante
	local mini = CreateFrame("Button", nil, f)
	mini:SetAllPoints(portrait or f.TitleContainer or f)
	mini:SetFrameLevel(f:GetFrameLevel() + 20)
	local miniHL = mini:CreateTexture(nil, "HIGHLIGHT")
	miniHL:SetTexture(ns.MEDIA .. "Orb")
	miniHL:SetBlendMode("ADD")
	miniHL:SetAlpha(0.4)
	miniHL:SetAllPoints()
	mini:SetScript("OnClick", function() f:Hide() end)
	mini:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Minimizar al orbe flotante"], 1, 1, 1)
		GameTooltip:Show()
	end)
	mini:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- pestañas abajo, como en las ventanas de WoW: Orbe (chat), Talentos, Vitrina, Ajustes
	local root = f.Inset or f
	local chat = CreateFrame("Frame", nil, root)
	chat:SetAllPoints()
	-- una pestaña que falla al armarse muestra el error en vez de quedar en blanco
	local function pane(name, fn)
		local ok, p = pcall(fn, root)
		if ok then return p end
		ns.Print(L["|cffff6060la pestaña %s falló:|r %s"], name, tostring(p))
		local e = CreateFrame("Frame", nil, root)
		e:SetAllPoints()
		local t = e:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
		t:SetPoint("TOPLEFT", 12, -12)
		t:SetPoint("TOPRIGHT", -12, -12)
		t:SetJustifyH("LEFT")
		t:SetText(L["Esta pestaña falló al abrirse. Mándale una captura a quien hizo el orbe:\n"] .. tostring(p))
		return e
	end
	panes = { chat, pane(L["Talentos"], ns.Talents.Build), pane(L["Vitrina"], ns.Vitrina.Build), pane(L["Teclas"], ns.Bars.Build), pane(L["Ajustes"], ns.Settings.Build) }
	local tabs = {}
	for i, name in ipairs({ L["Orbe"], L["Talentos"], L["Vitrina"], L["Teclas"], L["Ajustes"] }) do
		local ok, t = pcall(CreateFrame, "Button", "OrbeDeDalaranFrameTab" .. i, f, "PanelTabButtonTemplate")
		if not ok then t = W.OrbButton(f, name, 80, 24) end -- cliente sin la plantilla de pestañas
		t:SetID(i)
		if t.SetText then t:SetText(name) end
		if i == 1 then t:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2) else t:SetPoint("LEFT", tabs[i - 1], "RIGHT", 3, 0) end
		if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0) end
		t:HookScript("OnClick", function() Win.Tab(i) end)
		tabs[i] = t
	end
	f.Tabs = tabs
	if PanelTemplates_SetNumTabs then PanelTemplates_SetNumTabs(f, #tabs) end
	local inset = chat
	-- la conversación
	log = CreateFrame("ScrollingMessageFrame", nil, inset)
	log:SetPoint("TOPLEFT", 8, -8)
	log:SetPoint("BOTTOMRIGHT", -8, 44)
	log:SetFontObject(ChatFontNormal)
	log:SetJustifyH("LEFT")
	log:SetFading(false)
	log:SetMaxLines(400)
	log:SetHyperlinksEnabled(true)
	log:SetScript("OnHyperlinkClick", onLink)
	log:SetScript("OnHyperlinkEnter", function(self, link)
		if link:match("^item:") or link:match("^quest:") then
			GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
			pcall(GameTooltip.SetHyperlink, GameTooltip, link)
			GameTooltip:Show()
		end
	end)
	log:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
	log:EnableMouseWheel(true)
	log:SetScript("OnMouseWheel", function(self, d)
		if d > 0 then self:ScrollUp() else self:ScrollDown() end
	end)

	-- la pregunta
	box = CreateFrame("EditBox", "OrbeDeDalaranInput", inset, "InputBoxTemplate")
	box:SetHeight(24)
	box:SetPoint("BOTTOMLEFT", 14, 12)
	box:SetPoint("BOTTOMRIGHT", -232, 12)
	box:SetAutoFocus(false)
	box:SetMaxLetters(240)
	box:SetScript("OnEnterPressed", function(self)
		local q = self:GetText()
		self:SetText("")
		ns.Ask(q)
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	Links.SetBox(box)

	askBtn = W.OrbButton(inset, L["Preguntar"], 80, 26, function()
		local q = box:GetText()
		box:SetText("")
		ns.Ask(q)
	end)
	askBtn:SetPoint("LEFT", box, "RIGHT", 6, 0)
	askBtn.tip = L["Pregunta al orbe. Puedes pegar ítems y misiones con Shift+clic."]

	local mine = W.OrbButton(inset, L["Mi misión"], 80, 26, function()
		local qid = ns.Engine.CurrentQuest()
		if not qid then return say(GREY .. L["No tienes misiones en el registro.|r"], false) end
		say(YOU .. L["Tú:|r ¿qué hago en mi misión actual?"])
		local a = ns.Engine.Quest(qid)
		if a then show(a) end
	end)
	mine:SetPoint("LEFT", askBtn, "RIGHT", 4, 0)
	mine.tip = L["La misión que tienes seleccionada en el registro."]

	goBtn = W.OrbButton(inset, L["Llévame"], 62, 26, function()
		if lastActions[1] then doAction(lastActions[1]) end
	end)
	goBtn:SetPoint("LEFT", mine, "RIGHT", 4, 0)
	setActions({})

	-- esquina para cambiar el tamaño
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); save() end)

	-- lo que se habló antes del /reload
	for _, h in ipairs(ns.db.history) do say(h, false) end
	if #ns.db.history == 0 then
		say(GOLD .. L["Orbe:|r Pregúntame por una misión, un PNJ o un objeto: "] ..
			L["\"¿dónde está Senani?\", \"¿qué suelta Sangre de león de montaña?\". "] ..
			L["Pega cosas con Shift+clic o pulsa Mi misión."])
	end
	-- la primera vez, Ajustes: elegir el agente, Polestar y los juegos
	Win.Tab(ns.db.setupSeen and 1 or 5)
	ns.db.setupSeen = true
	f:Hide()
end

-- Cambiar de pestaña: 1 Orbe, 2 Talentos, 3 Vitrina, 4 Teclas, 5 Ajustes.
function Win.Tab(i)
	if not frame then build() end
	if PanelTemplates_SetTab then pcall(PanelTemplates_SetTab, frame, i) end
	-- Talentos y Vitrina necesitan espacio: la ventana crece sola (no se achica)
	if i >= 2 then
		local w, h = frame:GetSize()
		local minH = i == 5 and 600 or 520 -- Ajustes: los primeros pasos van abajo
		if w < 760 or h < minH then
			frame:SetSize(math.max(w, 760), math.max(h, minH))
			save()
		end
	end
	for k, p in ipairs(panes) do p:SetShown(k == i) end
end

function Win.Show() if not frame then build() end frame:Show() end
function Win.Hide() if frame then frame:Hide() end end
function Win.Toggle()
	if not frame then build() end
	frame:SetShown(not frame:IsShown())
end

ns.On("PLAYER_LOGIN", function()
	W.MinimapButton(function() Win.Toggle() end)
	if ns.db.window.shown then Win.Show() else ns.Float.Show() end
end)

-- Atajos ----------------------------------------------------------------------

-- Tu objetivo actual: quién es y dónde está (por su nombre).
ns.Command("objetivo", function()
	local name = UnitExists("target") and UnitName("target")
	if not name then return ns.Print(L["No tienes a nadie seleccionado."]) end
	Win.Show()
	ns.Ask(L["¿dónde está "] .. name .. "?")
end, L["pregunta por tu objetivo actual"])

-- El ítem que muestra la descripción emergente (pasa el ratón por encima y escribe el comando).
ns.Command("cursor", function()
	local _, link = GameTooltip:GetItem()
	if not link then return ns.Print(L["Pasa el ratón sobre un ítem y vuelve a escribir /orbe cursor."]) end
	Win.Show()
	ns.Ask(link)
end, L["pregunta por el ítem bajo el cursor"])

ns.Command("mision", function()
	local qid = ns.Engine.CurrentQuest()
	if not qid then return ns.Print(L["No tienes misiones en el registro."]) end
	Win.Show()
	local a = ns.Engine.Quest(qid)
	if a then show(a) end
end, L["qué hacer en tu misión actual"])

-- Para teclas (Opciones > Teclado > AddOns): Bindings.xml llama a estas.
function OrbeDeDalaran_Toggle() Win.Toggle() end
function OrbeDeDalaran_AskTarget() SlashCmdList.ORBEDEDALARAN("objetivo") end
function OrbeDeDalaran_AskCursor() SlashCmdList.ORBEDEDALARAN("cursor") end

ns.Command("talentos", function() Win.Show(); Win.Tab(2) end, L["build de talentos recomendada"])
ns.Command("ajustes", function() Win.Show(); Win.Tab(5) end, L["elegir quién responde (Claude, local, otro)"])

ns.Command("limpiar", function()
	wipe(ns.db.history)
	if log then log:Clear() end
end, L["borra la conversación"])

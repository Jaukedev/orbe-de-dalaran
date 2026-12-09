-- Pestaña Ajustes: quién responde lo que el motor local no sabe, y unas opciones.
-- Al elegir un agente se ve al momento si está activo (orbe.exe manda el estado de todos
-- en cada respuesta de Ajustes) y, si no, "Activar" le pide a orbe.exe que abra lo que
-- falta: el instalador, la página de la clave, el Bloc de notas o la descarga del modelo.
-- Las claves de API nunca pasan por el juego (su registro de chat queda en disco).
-- "Guardar y probar": orbe.exe guarda la elección en orbe.json y prueba el agente.

local _, ns = ...
local L = ns.L
local St = {}
ns.Settings = St
local W = ns.Widgets

local status, refresh

local HELP = {
	claude = L["|cffffd200Claude|r usa tu suscripción (Claude Code con la sesión iniciada). Entiende de verdad, "] ..
		L["recuerda la conversación y busca en la web. No puede tocar tu PC."],
	chatgpt = L["|cffffd200ChatGPT|r por la API de OpenAI: se paga por uso (centavos por pregunta), aparte de la "] ..
		L["suscripción de ChatGPT. Busca en la web. Activar abre la página para crear tu clave."],
	muse = L["|cffffd200Muse Spark|r, de Meta, por su API de pago (cada pregunta cuesta centavos de dólar). "] ..
		L["Busca en la web. Necesitas una clave de dev.meta.ai (en vista previa, pensada para EE. UU.).\n"] ..
		L["|cff9d9d9dEconómico: mucho más barato, pero Meta usa tus preguntas para entrenar.|r"],
	api = L["|cffffd200Otra API|r compatible con OpenAI (OpenRouter, DeepSeek, Groq…). Activar abre "] ..
		"Programa\\orbe.json (la dirección y el modelo van en \"api\") y el archivo de la clave.",
	["local"] = L["|cffffd200Local|r no usa internet ni cuenta, pero entiende poco. Sirve para preguntas "] ..
		L["simples sobre PNJ, misiones y objetos. Activar instala Ollama y baja el modelo (unos 2 GB)."],
}
local KEYED = { chatgpt = true, muse = true, api = true }

local function check(parent, text, get, set)
	local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	b:SetSize(24, 24)
	local label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", b, "RIGHT", 2, 0)
	label:SetText(text)
	b:SetHitRectInsets(0, -label:GetStringWidth() - 4, 0, 0)
	b:SetChecked(get())
	b:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	return b
end

local function send(kv, waiting)
	local id, why = ns.Bridge.SendConfig(kv)
	St.Status(id and ("|cffd9c2ff" .. waiting .. "|r") or ("|cffff6060" .. tostring(why) .. "|r"))
	return id
end

function St.Build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	local db = ns.db.agent
	db.gpt = db.gpt or "equilibrado"
	db.ready = db.ready or {}

	-- posiciones fijas desde arriba: nada depende del alto de un texto
	local function row(region, y)
		region:SetPoint("TOPLEFT", f, "TOPLEFT", 12, y)
		region:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, y)
	end

	local claudeModel = W.Choice(f, L["Modelo de Claude"], {
		{ "haiku", L["Rápido"] }, { "sonnet", L["Equilibrado"] }, { "opus", L["Máximo"] },
	}, function() return db.model end, function(v) db.model = v end)
	row(claudeModel, -60)

	local gptModel = W.Choice(f, L["Modelo de ChatGPT"], {
		{ "rapido", L["Rápido"] }, { "equilibrado", L["Equilibrado"] }, { "maximo", L["Máximo"] },
	}, function() return db.gpt end, function(v) db.gpt = v end)
	row(gptModel, -60)

	local museModel = W.Choice(f, L["Modelo de Muse"], {
		{ "normal", L["Normal"] }, { "economico", L["Económico"] },
	}, function() return db.muse end, function(v) db.muse = v end)
	row(museModel, -60)

	-- ¿está activo? y el botón para activarlo
	local activate = W.OrbButton(f, L["Activar"], 110, 24, function()
		send({ activar = db.name }, L["Abriendo lo que falta…"])
	end)
	activate:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -108)
	local ready = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	ready:SetPoint("LEFT", activate, "RIGHT", 10, 0)
	ready:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	ready:SetJustifyH("LEFT")

	local help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row(help, -142)
	help:SetJustifyH("LEFT")

	function refresh()
		local n = db.name
		claudeModel:SetShown(n == "claude")
		gptModel:SetShown(n == "chatgpt")
		museModel:SetShown(n == "muse")
		help:SetText(HELP[n] or "Agente propio de Programa\\orbe.json (\"custom\").")
		local r = db.ready[n]
		if n == "custom" then
			ready:SetText(""); activate:Hide()
		elseif not ns.Bridge.Ready() then -- sin el programa nadie contesta: no quedarse en "Revisando…"
			ready:SetText(L["|cffff9040Falta abrir el programa Orbe (paso 1, abajo).|r"]); activate:Hide()
		elseif not r then
			ready:SetText(L["|cff9d9d9dRevisando…|r"]); activate:Hide()
		elseif r.ok then
			ready:SetText(L["|cff40ff40Activo|r"])
			activate:SetLabel(L["Cambiar clave"])
			activate:SetShown(KEYED[n] or false)
		else
			ready:SetText(L["|cffff6060No activo:|r "] .. r.why)
			activate:SetLabel(L["Activar"])
			activate:Show()
		end
	end

	local agent = W.Choice(f, L["Quién te responde"], {
		{ "claude", "Claude" }, { "chatgpt", "ChatGPT" }, { "muse", L["Muse (Meta)"] }, { "api", L["Otra API"] }, { "local", L["Local"] },
	}, function() return db.name end, function(v) db.name = v; refresh() end)
	row(agent, -12)

	local save = W.OrbButton(f, L["Guardar y probar"], 140, 26, function()
		send({ agent = db.name, model = db.model, muse = db.muse, gpt = db.gpt }, L["Probando… (puede tardar unos segundos)"])
	end)
	save:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -200)
	local recheck = W.OrbButton(f, L["Revisar"], 90, 26, function()
		send({ revisar = "1" }, L["Revisando…"])
	end)
	recheck:SetPoint("LEFT", save, "RIGHT", 8, 0)

	status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row(status, -234)
	status:SetJustifyH("LEFT")
	status:SetText(db.status or "")

	db.ready = {} -- lo de la sesión anterior pudo cambiar: se pregunta de nuevo
	refresh()
	if ns.Bridge.Ready() then send({ revisar = "1" }, L["Revisando los agentes…"]) end

	-- Opciones del orbe
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row(title, -290)
	title:SetText(L["Opciones"])
	local opts = {
		{ L["Abrir la ruta en Polestar sola, sin pulsar el botón"],
			function() return ns.db.autoGuide end, function(v) ns.db.autoGuide = v end },
		{ L["Mostrar el orbe flotante al minimizar la ventana"],
			function() return not ns.db.float.off end, function(v)
				ns.db.float.off = not v
				if not v and ns.Float then ns.Float.Hide() end -- encendido aparece al minimizar
			end },
		{ L["Preguntarle al agente lo que el orbe no sabe"],
			function() return ns.db.bridge end, function(v) ns.db.bridge = v end },
		-- shortcut: la marca vive en el addon, no se lee de orbe.json; basta mientras solo se cambie desde aquí
		{ L["Abrir el programa Orbe solo al prender Windows"],
			function() return ns.db.autostart ~= false end, function(v)
				ns.db.autostart = v
				send({ autoarranque = v and "1" or "0" }, L["Revisando…"])
			end },
	}
	for i, o in ipairs(opts) do
		check(f, o[1], o[2], o[3]):SetPoint("TOPLEFT", f, "TOPLEFT", 8, -308 - (i - 1) * 26)
	end

	-- Primeros pasos: lo que falta para usar todo (la primera vez el orbe abre aquí)
	local steps = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row(steps, -410)
	steps:SetText(L["Primeros pasos"])
	local function stepLine(y)
		local s = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row(s, y)
		s:SetJustifyH("LEFT")
		return s
	end
	local programLine, agentLine, polestarLine = stepLine(-428), stepLine(-446), stepLine(-464)
	local gamesLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	gamesLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -488)
	gamesLabel:SetText(L["4. Juegos para los vuelos:"])
	-- íconos del juego: la fuente de WoW no trae ✓ ni ✗
	local OK, NO = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t ", "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t "
	local games, prev = {}, gamesLabel
	for _, g in ipairs(St.GAMES) do
		local b = W.OrbButton(f, g.name, 150, 22, function()
			send({ instalar = g.id }, L["Bajando %s…"]:format(g.name))
		end)
		b:SetPoint("LEFT", prev, "RIGHT", 8, 0)
		games[#games + 1], prev = { g = g, b = b }, b
	end
	local function stepsRefresh()
		local r, bridge = db.ready[db.name], ns.Bridge.Ready()
		programLine:SetText(L["1. Programa Orbe: "] .. (bridge and (OK .. L["abierto"])
			or (NO .. L["abre orbe.exe (carpeta Programa del addon) y reinicia el juego"])))
		agentLine:SetText(L["2. Agente: "] .. (r and r.ok and (OK .. L["listo"]) or (NO .. L["elígelo arriba y pulsa Activar"])))
		polestarLine:SetText(L["3. Polestar: "] .. (ns.Guide.HasPolestar() and (OK .. L["instalado"])
			or (NO .. L["instálalo desde CurseForge (busca «Polestar»): trae las rutas y el árbol de talentos"])))
		for _, x in ipairs(games) do
			local have = St.Installed(x.g.addon)
			x.b:SetLabel((have and OK or "") .. x.g.name)
			x.b:SetEnabled(bridge and not have) -- lo baja orbe.exe: sin el programa no hay quién
		end
	end
	local oldRefresh = refresh
	function refresh() oldRefresh(); stepsRefresh() end
	stepsRefresh()
	return f
end

-- Los juegos que orbe.exe sabe bajar de sus releases de GitHub (ver companion/setup.go).
St.GAMES = {
	{ id = "asedio", addon = "AsedioArcano", name = L["Asedio Arcano"] },
	{ id = "criptas", addon = "CriptasDeKarazhan", name = L["Criptas de Karazhan"] },
}

-- ¿Está el addon en la carpeta AddOns? (aunque esté desactivado)
function St.Installed(addon)
	local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
	if not info then return false end
	local ok, name, _, _, _, reason = pcall(info, addon)
	return ok and name ~= nil and reason ~= "MISSING"
end

-- Lo que contesta orbe.exe: el mensaje (verde si quedó listo, rojo si algo falló) y,
-- tras "##ESTADOS##", una línea "agente=true|false=qué falta" por agente.
function St.Status(text)
	local msg, block = text:match("^(.-)\n?##ESTADOS##\n(.*)$")
	if block then
		local db = ns.db.agent
		db.ready = db.ready or {}
		for name, ok, why in block:gmatch("([%w_]+)=(%a+)=([^\n]*)") do
			db.ready[name] = { ok = ok == "true", why = why }
		end
		text = msg
		if refresh then refresh() end
		if text == "" then return end -- solo era el estado
	end
	if not text:find("|c", 1, true) then
		local ok = text:find("^Listo") or text:find("^Abrí")
		text = (ok and "|cff40ff40" or "|cffff6060") .. text .. "|r"
	end
	ns.db.agent.status = text
	if status then status:SetText(text) end
end

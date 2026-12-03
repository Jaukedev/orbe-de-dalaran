-- Pestaña Ajustes: quién responde lo que el motor local no sabe, y unas opciones.
-- Elegir, pulsar "Guardar y probar" y leer el resultado: orbe.exe guarda la
-- elección en orbe.json y prueba el agente al momento. Las claves de API nunca
-- pasan por el juego (su registro de chat queda en disco): "Poner clave" le pide
-- a orbe.exe que abra el .txt de la clave en el Bloc de notas.

local _, ns = ...
local St = {}
ns.Settings = St
local W = ns.Widgets

local status

local HELP = {
	claude = "|cffffd200Claude|r usa tu suscripción (Claude Code con la sesión iniciada). Entiende de verdad, " ..
		"recuerda la conversación y busca en la web. No puede tocar tu PC.",
	muse = "|cffffd200Muse Spark|r, de Meta, por su API de pago (cada pregunta cuesta centavos de dólar). " ..
		"Busca en la web. Necesitas una clave de dev.meta.ai (en vista previa, pensada para EE. UU.).\n" ..
		"|cff9d9d9dEconómico: mucho más barato, pero Meta usa tus preguntas para entrenar.|r",
	api = "|cffffd200Otra API|r compatible con OpenAI (OpenRouter, DeepSeek, Groq…). Pon la dirección y el " ..
		"modelo en Programa\orbe.json, en \"api\", y la clave con Poner clave.",
	["local"] = "|cffffd200Local|r no usa internet ni cuenta, pero entiende poco. Sirve para preguntas " ..
		"simples sobre PNJ, misiones y objetos.",
}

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
end

function St.Build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	local db = ns.db.agent

	-- posiciones fijas desde arriba: nada depende del alto de un texto
	local function row(region, y)
		region:SetPoint("TOPLEFT", f, "TOPLEFT", 12, y)
		region:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, y)
	end

	local claudeModel = W.Choice(f, "Modelo de Claude", {
		{ "haiku", "Rápido" }, { "sonnet", "Equilibrado" }, { "opus", "Máximo" },
	}, function() return db.model end, function(v) db.model = v end)
	row(claudeModel, -60)

	local museModel = W.Choice(f, "Modelo de Muse", {
		{ "normal", "Normal" }, { "economico", "Económico" },
	}, function() return db.muse end, function(v) db.muse = v end)
	row(museModel, -60)

	local key = W.OrbButton(f, "Poner clave", 110, 24, function()
		send({ agent = db.name, abrir = "clave" }, "Abriendo el Bloc de notas…")
	end)
	key:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -108)

	local help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row(help, -142)
	help:SetJustifyH("LEFT")

	local function refresh()
		local n = db.name
		claudeModel:SetShown(n == "claude")
		museModel:SetShown(n == "muse")
		key:SetShown(n == "muse" or n == "api")
		help:SetText(HELP[n] or "Agente propio de Programa\orbe.json (\"custom\").")
	end

	local agent = W.Choice(f, "Quién te responde", {
		{ "claude", "Claude" }, { "muse", "Muse (Meta)" }, { "api", "Otra API" }, { "local", "Local" },
	}, function() return db.name end, function(v) db.name = v; refresh() end)
	row(agent, -12)
	refresh()

	local save = W.OrbButton(f, "Guardar y probar", 140, 26, function()
		send({ agent = db.name, model = db.model, muse = db.muse },
			"Probando… Cuando el orbe de la bandeja de Windows avise, escribe /reload para ver el resultado.")
	end)
	save:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -200)

	status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row(status, -234)
	status:SetJustifyH("LEFT")
	status:SetText(db.status or "")

	-- Opciones del orbe
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row(title, -290)
	title:SetText("Opciones")
	local opts = {
		{ "Abrir la ruta en Polestar sola, sin pulsar el botón",
			function() return ns.db.autoGuide end, function(v) ns.db.autoGuide = v end },
		{ "Mostrar el orbe flotante al minimizar la ventana",
			function() return not ns.db.float.off end, function(v)
				ns.db.float.off = not v
				if not v and ns.Float then ns.Float.Hide() end -- encendido aparece al minimizar
			end },
		{ "Preguntarle al agente lo que el orbe no sabe",
			function() return ns.db.bridge end, function(v) ns.db.bridge = v end },
	}
	for i, o in ipairs(opts) do
		check(f, o[1], o[2], o[3]):SetPoint("TOPLEFT", f, "TOPLEFT", 8, -308 - (i - 1) * 26)
	end
	return f
end

-- Lo que contesta orbe.exe: verde si quedó listo, rojo si algo falló.
function St.Status(text)
	if not text:find("|c", 1, true) then
		local ok = text:find("^Listo") or text:find("^Abrí")
		text = (ok and "|cff40ff40" or "|cffff6060") .. text .. "|r"
	end
	ns.db.agent.status = text
	if status then status:SetText(text) end
end

-- Orbe de Dalaran: núcleo. Espacio de nombres, ajustes guardados, eventos y comandos.
--
-- El orbe solo LEE el juego (registro de misiones, bolsas, nivel, zona y los
-- enlaces que pegas). No automatiza nada, no juega por ti y no envía nada al
-- servidor: las preguntas para el modelo salen por el registro de chat local
-- (Bridge.lua) y las respuestas vuelven en Data\Inbox.lua, que el juego lee al recargar.

local ADDON, ns = ...
OrbeDeDalaran = ns -- global, para depurar con /dump OrbeDeDalaran

ns.VERSION = "1.0.2"

-- Nombres de las teclas (Bindings.xml) en Opciones > Teclado
BINDING_HEADER_ORBEDEDALARAN = "Orbe de Dalaran"
BINDING_NAME_ORBEDEDALARAN_TOGGLE = "Abrir o cerrar el orbe"
BINDING_NAME_ORBEDEDALARAN_TARGET = "Preguntar por mi objetivo"
BINDING_NAME_ORBEDEDALARAN_CURSOR = "Preguntar por el ítem bajo el cursor"
ns.COLOR = "|cffb48cff"
ns.MEDIA = "Interface\\AddOns\\OrbeDeDalaran\\Media\\"

local DEFAULTS = {
	window = { point = "CENTER", x = 260, y = 0, w = 420, h = 360, shown = true },
	float = { point = "TOPLEFT", x = 70, y = -140, off = false },
	agent = { name = "claude", model = "sonnet", muse = "normal", status = "" }, -- pestaña Ajustes
	talents = {},        -- pestaña Talentos, por personaje: preferencias y la última build
	minimap = { angle = 200, hide = false },
	history = {},        -- últimas preguntas y respuestas, para volver a verlas tras /reload
	pending = {},        -- preguntas al programa que esperan respuesta (sobreviven al /reload)
	bridge = true,       -- mandar al programa Orbe lo que el motor local no sabe
	autoGuide = false,   -- abrir la ruta de Polestar sin pulsar el botón
}
ns.HISTORY_KEPT = 60

local function fill(t, d)
	for k, v in pairs(d) do
		if t[k] == nil then
			t[k] = type(v) == "table" and fill({}, v) or v
		elseif type(v) == "table" and type(t[k]) == "table" and next(v) ~= nil and #v == 0 then
			fill(t[k], v)
		end
	end
	return t
end

function ns.Print(fmt, ...)
	local msg = select("#", ...) > 0 and fmt:format(...) or fmt
	print(ns.COLOR .. "Orbe|r " .. msg)
end

-- Eventos: ns.On("PLAYER_LOGIN", fn). Varias funciones por evento.
local handlers = {}
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then geterrorhandler()(err) end
	end
end)
function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		events:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	OrbeDeDalaranDB = fill(OrbeDeDalaranDB or {}, DEFAULTS)
	ns.db = OrbeDeDalaranDB
end)

-- Comandos -----------------------------------------------------------------

local commands = {}
function ns.Command(name, fn, help) commands[name] = { fn = fn, help = help } end

SLASH_ORBEDEDALARAN1 = "/orbe"
SLASH_ORBEDEDALARAN2 = "/orb"
SlashCmdList.ORBEDEDALARAN = function(msg)
	msg = (msg or ""):match("^%s*(.-)%s*$")
	local word, rest = msg:match("^(%S+)%s*(.*)$")
	local cmd = word and commands[word:lower()]
	if cmd then
		cmd.fn(rest)
	elseif msg == "" then
		ns.Window.Toggle()
	else
		ns.Window.Show()
		ns.Ask(msg)
	end
end

ns.Command("ayuda", function()
	ns.Print("/orbe abre o cierra la ventana. /orbe <pregunta> pregunta directo.")
	for name, c in pairs(commands) do
		if c.help then ns.Print("  /orbe %s: %s", name, c.help) end
	end
end)

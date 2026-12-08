-- Enlaces del juego: Shift+clic sobre un ítem o una misión los pega en el campo
-- del orbe cuando tiene el foco (el juego solo los pega en el chat por sí solo),
-- y aquí se leen sus IDs.

local _, ns = ...
local L = ns.L
local Links = {}
ns.Links = Links

-- { items = {ids}, quests = {ids}, plain = texto sin los enlaces }
function Links.Parse(text)
	local out = { items = {}, quests = {}, spells = {} }
	for id in text:gmatch("|Hitem:(%d+)") do out.items[#out.items + 1] = tonumber(id) end
	for id in text:gmatch("|Hquest:(%d+)") do out.quests[#out.quests + 1] = tonumber(id) end
	for id in text:gmatch("|Hspell:(%d+)") do out.spells[#out.spells + 1] = tonumber(id) end
	-- el nombre visible de cada enlace queda en el texto, sin códigos de color
	local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	plain = plain:gsub("|H.-|h%[(.-)%]|h", "%1"):gsub("|H.-|h(.-)|h", "%1")
	out.plain = plain
	return out
end

-- El campo de texto del orbe se registra aquí (Window.lua).
local box
function Links.SetBox(editBox) box = editBox end

local function insert(link)
	if box and box:IsVisible() and box:HasFocus() and type(link) == "string" then
		box:Insert(link)
		return true
	end
end

-- El juego llama a una de estas al hacer Shift+clic sobre un ítem o una misión.
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insert) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insert) end

-- Un enlace de ítem para mostrar en una respuesta (nombre en tu idioma y su color).
function Links.Item(id, fallback)
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, _, link = pcall(getInfo, id)
	if ok and link then return link end
	-- aún no está en caché: enlace real igual, al pasar el mouse el juego muestra el ítem
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
	return ("|cffffffff|Hitem:%d::::::::|h[%s]|h|r"):format(id, fallback or L["ver ítem"])
end

function Links.Quest(id, title)
	return ("|cffffff00|Hquest:%d:-1|h[%s]|h|r"):format(id, title or (L["misión "] .. id))
end

-- Un enlace propio del orbe, que la ventana atiende al hacer clic.
function Links.Orbe(action, label)
	return ("|cffb48cff|Horbe:%s|h[%s]|h|r"):format(action, label)
end

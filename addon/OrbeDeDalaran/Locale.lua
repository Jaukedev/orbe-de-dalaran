-- Idiomas: el texto en español es la clave; Locale_T.lua trae el inglés y el portugués de Brasil.
-- Español (esES, esMX) usa la clave tal cual; portugués (ptBR, ptPT) usa pt; todo lo demás, inglés.
-- Si falta una traducción se ve el español: tools/luatest revisa que no falte ninguna.

local _, ns = ...
ns = ns or {}
local loc = GetLocale and GetLocale() or "esMX"
local lang = (loc == "esES" or loc == "esMX") and "es" or loc:sub(1, 2) == "pt" and "pt" or "en"
ns.LANG = lang
ns.LT = ns.LT or {}

ns.L = setmetatable({}, { __index = function(_, k)
	local t = lang ~= "es" and ns.LT[k]
	return t and t[lang == "en" and 1 or 2] or k
end })

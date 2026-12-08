-- Búsqueda por nombre en el índice que genera el programa Orbe (orbe index) a
-- partir de Polestar_QuestDB y los nombres en español de Polestar_esMX.
--
-- OrbeDeDalaran_Index es un solo texto, una línea por cosa:
--   "\n<tipo>\t<id>\t<nombre a mostrar>\t<nombre normalizado>|<otro nombre normalizado>\n"
-- tipo: n (NPC), q (misión), i (ítem), o (objeto). Un texto ocupa mucha menos
-- memoria que miles de tablas, y string.find lo recorre rápido.
--
-- Normalize() debe dar exactamente lo mismo que normalize() en companion/index.go.

local _, ns = ...
local L = ns.L
local S = {}
ns.Search = S

local ACCENTS = {
	["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
	["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n",
	["à"] = "a", ["è"] = "e", ["ì"] = "i", ["ò"] = "o", ["ù"] = "u",
	["â"] = "a", ["ê"] = "e", ["î"] = "i", ["ô"] = "o", ["û"] = "u",
	["ä"] = "a", ["ë"] = "e", ["ï"] = "i", ["ö"] = "o", ["ç"] = "c",
	["¿"] = " ", ["¡"] = " ", ["’"] = "",
}

function S.Normalize(s)
	s = (s or ""):gsub("[\195\194\226][\128-\191]+", function(c) return ACCENTS[c] or " " end)
	s = s:lower():gsub("'", ""):gsub("[^%w]+", " ")
	return (s:gsub("^ +", ""):gsub(" +$", ""))
end

-- Palabras que no nombran nada: se quitan de la pregunta antes de buscar.
local STOP = {}
for w in ([[a al algo alguien aqui ahi alla con como cual cuales cuando cuanto cuantos
	de del donde el ella ellos en encuentro encontrar es esta estan este esto hay la las le les lo los
	me mi mis necesito para pero por puedo que quien se sea si sin sobre su sus te tengo tu un una
	uno unos voy y ya yo dime dame quiero busco buscar ver saber sabes conseguir consigo obtengo obtener
	suelta sueltan dropea dropean drop vende venden compro comprar comprarlo sirve sirven vale
	mision misiones quest npc item objeto llevame lleva guiame guia ruta ir llego llegar
	the of to where is find get what who how does can drops sells buy take guide worth reward and
	onde quem esta dropa compra leve leva missao recompensa achar acho]]):gmatch("%S+") do STOP[w] = true end

-- Las palabras útiles de un texto: sin las vacías ni las de menos de 3 letras.
-- Igual que contentWords() en companion/llm.go.
function S.Words(question)
	local words = {}
	for w in S.Normalize(question):gmatch("%S+") do
		if not STOP[w] and #w >= 3 then words[#words + 1] = w end
	end
	return words
end

-- S.Find("¿dónde está Senani?", { n = 3 }) -> candidatos ordenados
-- { kind, id, name, exact, score }. Cuenta cuántas palabras de la pregunta tiene
-- cada nombre, en cualquier orden ("sangre de león de montaña" encuentra
-- "Sangre de león de montaña" aunque "de" se quitó), y se queda con los que
-- tienen más. Entre ellos pesan el nombre exacto, el tipo que se pregunta
-- (prefer) y el nombre más corto. La misma regla que candidates() en llm.go.
function S.Find(question, prefer, max)
	local text = OrbeDeDalaran_Index
	if type(text) ~= "string" then return {}, L["sin índice"] end
	max, prefer = max or 8, prefer or {}
	local words = S.Words(question)
	if #words == 0 then return {} end
	local joined = table.concat(words, " ")
	local out, best = {}, 0
	for kind, id, name, names in text:gmatch("\n(%a)\t(%d+)\t([^\t\n]*)\t([^\n]*)") do
		local hits = 0
		for i = 1, #words do
			if names:find(words[i], 1, true) then hits = hits + 1 end
		end
		if hits > 0 and hits >= best then
			best = hits
			local exact = false
			for n in names:gmatch("[^|]+") do
				if table.concat(S.Words(n), " ") == joined then exact = true end
			end
			out[#out + 1] = { kind = kind, id = tonumber(id), name = name, hits = hits, exact = exact,
				score = (exact and 100 or 0) + (prefer[kind] or 0) * 8 - #names / 4 }
		end
	end
	local kept = {}
	for _, c in ipairs(out) do
		if c.hits == best then kept[#kept + 1] = c end
	end
	table.sort(kept, function(a, b) return a.score > b.score end)
	for i = max + 1, #kept do kept[i] = nil end
	return kept
end

S.KIND_NAME = { n = "PNJ", q = L["misión"], i = L["ítem"], o = "objeto" }

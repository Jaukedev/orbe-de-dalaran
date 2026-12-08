-- Pestaña Vitrina: mascotas para domar y aspectos para transfigurar, en 3D.
-- Los sets se prueban sobre tu propio personaje; las mascotas se ven giratorias.
-- Ids verificados en Polestar_Codex, Polestar_QuestDB y Polestar_ItemDB (Forever).
-- Las dos guías (mascotas y transfiguración) se abren como pestañas de Polestar.

local _, ns = ...
local L = ns.L
local V = {}
ns.Vitrina = V
local W = ns.Widgets

-- map = uiMapID de Polestar. lvl = nivel de la bestia (para domarla necesitas ese nivel o más).
V.PETS = {
	{ id = 3810, name = L["Oso viejo de Vallefresno"], fam = L["Oso"], lvl = 25, map = 1440, x = 62.0, y = 63.9,
		why = L["Aguanta mucho y enseña Zarpa 4. Fácil para juntar varios enemigos."] },
	{ id = 3825, name = L["Alfa Fangarra"], fam = L["Lobo"], lvl = 27, map = 1440, x = 65.5, y = 68.9,
		why = L["Lobo blanco espectral. Enseña Aullido furioso 2 (más daño para ti y tu grupo)."] },
	{ id = 3475, name = "Echeyakee", fam = L["Gato (león blanco, raro)"], lvl = 16, map = 1413, x = 55.9, y = 17.2,
		quest = 881, giver = 3338, gx = 52.2, gy = 31.0, faction = "Horde",
		why = L["Un león blanco único. Aparece al usar el cuerno de la misión de Sergra Espinoscura, en el Cruce."] },
	{ id = 5828, name = L["Humar el Señor Orgulloso"], fam = L["Gato (raro)"], lvl = 23, map = 1413, x = 62.1, y = 33.3,
		why = L["Gato raro de Los Baldíos, de pelaje distinto al resto. Gran daño para subir."] },
	{ id = 682, name = L["Tigre de Tuercespina"], fam = L["Gato"], lvl = 32, map = 1434, x = 46.0, y = 15.0,
		why = L["Enseña Carrera (Dash). Cuidado: la Vega es zona de mucho JcJ."] },
	{ id = 2563, name = L["Trepador de las llanuras"], fam = L["Araña"], lvl = 32, map = 1417, x = 41.5, y = 61.0,
		why = L["Enseña Mordisco 5. Las arañas tienen Telaraña para frenar a quien te persigue."] },
	{ id = 2850, name = L["Diente partido"], fam = L["Gato (raro)"], lvl = 37,
		why = L["Gato raro de las Tierras Inhóspitas con ataque muy rápido (1,0 s). Famoso para JcJ. Reaparece cada 7-8 horas y recorre la zona."] },
	{ id = 728, name = "Bhag'thera", fam = L["Gato (pantera, elite)"], lvl = 40, map = 1434, x = 47.4, y = 28.7,
		why = L["Pantera de la Vega de Tuercespina, de una cadena de misiones de caza."] },
	{ id = 731, name = L["Rey Bangalash"], fam = L["Gato (tigre blanco, elite)"], lvl = 43, map = 1434, x = 38.2, y = 35.6,
		why = L["Tigre blanco de la Vega. De los gatos más bonitos del juego."] },
	{ id = 10741, name = "Sian-Rotam", fam = L["Gato (raro)"], lvl = 60,
		why = L["Gato negro raro de Cuna del Invierno, para el final."] },
	{ id = 268231, name = "Ta'shkal", fam = L["Gato corrupto (de Forever)"], lvl = 57,
		why = L["Exclusivo de Forever: ataque de 0,85 s. Se invoca, sin esperar reapariciones."] },
}

-- Qué armadura viste cada clase: la primera ahora, la segunda (si hay) desde el nivel 40.
V.ARMOR = {
	MAGE = { "cloth" }, PRIEST = { "cloth" }, WARLOCK = { "cloth" },
	ROGUE = { "leather" }, DRUID = { "leather" },
	HUNTER = { "leather", "mail" }, SHAMAN = { "leather", "mail" },
	WARRIOR = { "mail", "plate" }, PALADIN = { "mail", "plate" },
}
local ARMOR_NAME = { cloth = L["Tela"], leather = L["Cuero"], mail = L["Malla"], plate = L["Placas"], weapon = L["Arma"] }

-- min = nivel desde el que se consigue. armor = tipo; classes / faction = solo para esas.
V.SETS = {
	{ name = L["Abrazo de la Víbora"], min = 17, lvl = "17-25", armor = "leather", map = 1413, x = 46.0, y = 36.4,
		where = L["Cuevas de los Lamentos (Los Baldíos). Lo sueltan los Señores Colmillo: Lady Anacondra, Lord Cobrahn, Lord Pythas y Lord Serpentis."],
		items = { 6473, 10410, 10411, 10412, 10413 } },
	{ name = L["Defias ennegrecido"], min = 17, lvl = "17-25", armor = "leather", map = 1436, x = 42.6, y = 71.8,
		where = L["Minas de la Muerte (Páramos de Poniente)."],
		items = { 10399, 10400, 10401, 10402, 10403 } },
	{ name = L["Golpe venenoso (arco)"], min = 19, lvl = "19-25", armor = "weapon", classes = { HUNTER = true }, map = 1413, x = 46.0, y = 36.4,
		where = L["Cuevas de los Lamentos. Arco verde con veneno, el primero que de verdad se ve bien."],
		items = { 6469 } },
	{ name = L["Togas de Arugal"], min = 23, lvl = "23-28", armor = "cloth", map = 1421, x = 45.0, y = 67.5,
		where = L["Castillo de Colmillo Oscuro (Bosque de Argénteos): Archimago Arugal."],
		items = { 6324 } },
	{ name = L["Guantes de adiestramiento de perros"], min = 31, lvl = "31-40", armor = "leather", map = 1420, x = 84.9, y = 30.6,
		where = L["Monasterio Escarlata, Biblioteca: Maestro de canes Loksey."],
		items = { 7756 } },
	{ name = L["Cota Escarlata"], min = 31, lvl = "31-40", armor = "mail", map = 1420, x = 84.9, y = 30.6,
		where = L["Monasterio Escarlata: la suelta la Cruzada Escarlata."],
		items = { 10328, 10329, 10330, 10331, 10332, 10333 } },
	{ name = L["Toga y manto de Doan"], min = 34, lvl = "34-39", armor = "cloth", map = 1420, x = 84.9, y = 30.6,
		where = L["Monasterio Escarlata, Biblioteca: Arcanista Doan."],
		items = { 7711, 7712 } },
	{ name = "Herod", min = 37, lvl = "37-45", armor = "mail", map = 1420, x = 84.9, y = 30.6,
		where = L["Monasterio Escarlata, Armería: Herod."],
		items = { 7719, 7718 } },
	{ name = L["Sombrero de Melenablanca"], min = 39, lvl = "39-44", armor = "cloth", map = 1420, x = 84.9, y = 30.6,
		where = L["Monasterio Escarlata, Catedral: Alta inquisidora Melenablanca."],
		items = { 7720 } },
	-- Cuenca de Arathi (JcJ): cada facción tiene su versión, con reputación
	{ name = L["Rapiñadores: tela"], min = 28, lvl = "28-60", armor = "cloth", faction = "Horde", map = 1417, x = 73.0, y = 32.6,
		where = L["Intendente de los Rapiñadores en Sentencia (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20159, 20163, 20176 } },
	{ name = L["Rapiñadores: cuero"], min = 28, lvl = "28-60", armor = "leather", faction = "Horde", map = 1417, x = 73.0, y = 32.6,
		where = L["Intendente de los Rapiñadores en Sentencia (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20167, 20171, 20175, 20186, 20190, 20194 } },
	{ name = L["Rapiñadores: malla"], min = 28, lvl = "28-60", armor = "mail", faction = "Horde", map = 1417, x = 73.0, y = 32.6,
		where = L["Intendente de los Rapiñadores en Sentencia (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20150, 20154, 20158, 20195, 20199, 20203 } },
	{ name = L["Rapiñadores: placas"], min = 28, lvl = "28-60", armor = "plate", faction = "Horde", map = 1417, x = 73.0, y = 32.6,
		where = L["Intendente de los Rapiñadores en Sentencia (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20204, 20208, 20212, 20177, 20181, 20184 } },
	{ name = L["Montañeses: tela"], min = 28, lvl = "28-60", armor = "cloth", faction = "Alliance", map = 1417, x = 45.8, y = 47.6,
		where = L["Intendente de la Liga de Arathor en el Refugio de la Zaga (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20054, 20047, 20061 } },
	{ name = L["Montañeses: cuero"], min = 28, lvl = "28-60", armor = "leather", faction = "Alliance", map = 1417, x = 45.8, y = 47.6,
		where = L["Intendente de la Liga de Arathor en el Refugio de la Zaga (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20053, 20046, 20060, 20052, 20045, 20059 } },
	{ name = L["Montañeses: malla"], min = 28, lvl = "28-60", armor = "mail", faction = "Alliance", map = 1417, x = 45.8, y = 47.6,
		where = L["Intendente de la Liga de Arathor en el Refugio de la Zaga (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20043, 20050, 20055, 20044, 20051, 20056 } },
	{ name = L["Montañeses: placas"], min = 28, lvl = "28-60", armor = "plate", faction = "Alliance", map = 1417, x = 45.8, y = 47.6,
		where = L["Intendente de la Liga de Arathor en el Refugio de la Zaga (Tierras Altas de Arathi), con reputación de la Cuenca de Arathi."], items = { 20041, 20048, 20057, 20042, 20049, 20058 } },
	-- Conjunto de mazmorra 1 de cada clase (Scholomance, Stratholme, Cumbre de Roca Negra, Profundidades de Roca Negra)
	{ name = "Acechabestias", min = 55, lvl = "55-60", armor = "mail", classes = { HUNTER = true },
		where = L["Conjunto de mazmorra del cazador. Guerrera: General Drakkisath. Almete: Maestro oscuro Gandling. Manto: Señor supremo Vermiothalak. Pantalones: Barón Osahendido. Guantes: Maestro de guerra Voone. Botas: Nerub'enkan."],
		items = { 16674, 16677, 16679, 16678, 16676, 16675, 16680, 16681 } },
	{ name = "Magister", min = 55, lvl = "55-60", armor = "cloth", classes = { MAGE = true },
		where = L["Conjunto de mazmorra del mago: Scholomance, Stratholme y Roca Negra."], items = { 16688, 16686, 16689, 16687, 16684, 16682, 16685, 16683 } },
	{ name = "Devoto", min = 55, lvl = "55-60", armor = "cloth", classes = { PRIEST = true },
		where = L["Conjunto de mazmorra del sacerdote: Scholomance, Stratholme y Roca Negra."], items = { 16690, 16693, 16695, 16694, 16692, 16691, 16696, 16697 } },
	{ name = L["Calígine"], min = 55, lvl = "55-60", armor = "cloth", classes = { WARLOCK = true },
		where = L["Conjunto de mazmorra del brujo: Scholomance, Stratholme y Roca Negra."], items = { 16700, 16698, 16701, 16699, 16705, 16704, 16702, 16703 } },
	{ name = L["Arte sombrío"], min = 55, lvl = "55-60", armor = "leather", classes = { ROGUE = true },
		where = L["Conjunto de mazmorra del pícaro: Scholomance, Stratholme y Roca Negra."], items = { 16721, 16707, 16708, 16709, 16712, 16711, 16713, 16710 } },
	{ name = L["Corazón Salvaje"], min = 55, lvl = "55-60", armor = "leather", classes = { DRUID = true },
		where = L["Conjunto de mazmorra del druida: Scholomance, Stratholme y Roca Negra."], items = { 16706, 16720, 16718, 16719, 16717, 16715, 16716, 16714 } },
	{ name = "Elementos", min = 55, lvl = "55-60", armor = "mail", classes = { SHAMAN = true },
		where = L["Conjunto de mazmorra del chamán: Scholomance, Stratholme y Roca Negra."], items = { 16666, 16667, 16669, 16668, 16672, 16670, 16673, 16671 } },
	{ name = L["Valor"], min = 55, lvl = "55-60", armor = "plate", classes = { WARRIOR = true },
		where = L["Conjunto de mazmorra del guerrero: Scholomance, Stratholme y Roca Negra."], items = { 16730, 16731, 16733, 16732, 16737, 16734, 16736, 16735 } },
	{ name = "Forjaluz", min = 55, lvl = "55-60", armor = "plate", classes = { PALADIN = true },
		where = L["Conjunto de mazmorra del paladín: Scholomance, Stratholme y Roca Negra."], items = { 16726, 16727, 16729, 16728, 16724, 16725, 16723, 16722 } },
	{ name = L["Rhok'delar y Ballesta de Fatalidad inminente"], min = 60, lvl = "60", armor = "weapon", classes = { HUNTER = true },
		where = L["Rhok'delar: la misión épica del cazador a nivel 60. La ballesta: Templo de Ahn'Qiraj."],
		items = { 18713, 21459 } },
}

V.TRANSMOG = {
	Horde = { name = "Mon'ye", where = L["Hendidura de las Sombras, Orgrimmar"], map = 1454, x = 46, y = 54 },
	Alliance = { name = L["Fyrenz Vishonar"], where = L["Distrito de los Magos, Ventormenta"], map = 1453, x = 48, y = 84 },
}

local function me()
	local className, class = UnitClass("player")
	return class, className, UnitFactionGroup("player"), UnitLevel("player") or 1
end

-- ¿Puede tu personaje usar ya este aspecto? true, o false y desde qué nivel.
function V.CanWear(set, class, level)
	local armor = V.ARMOR[class] or {}
	if set.armor == "weapon" or set.armor == armor[1] then return level >= set.min, set.min end
	return level >= math.max(40, set.min), math.max(40, set.min) -- la segunda armadura llega al 40
end

-- Los aspectos para tu clase y facción, del nivel más bajo al más alto.
function V.SetsFor(class, faction)
	local armor, out = V.ARMOR[class] or {}, {}
	for _, s in ipairs(V.SETS) do
		local fits = s.classes and s.classes[class]
		if not s.classes then fits = s.armor == armor[1] or s.armor == armor[2] end
		if fits and (not s.faction or s.faction == faction) then out[#out + 1] = s end
	end
	table.sort(out, function(a, b) return a.min < b.min or (a.min == b.min and a.name < b.name) end)
	return out
end

function V.PetsFor(class, faction)
	if class ~= "HUNTER" then return {} end
	local out = {}
	for _, p in ipairs(V.PETS) do
		if not p.faction or p.faction == faction then out[#out + 1] = p end
	end
	return out
end

local function itemName(id)
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name = pcall(getInfo, id)
	return ok and name or (L["ítem "] .. id)
end

-- Guías de Polestar ---------------------------------------------------------------

local function petSteps()
	local class, _, faction, level = me()
	local out = {}
	for _, p in ipairs(V.PetsFor(class, faction)) do
		if p.map then
			local goals = {}
			if p.quest then
				goals[#goals + 1] = { t = "goto", text = L["Sergra Espinoscura: misión del cuerno de Echeyakee"], map = p.map, x = p.gx, y = p.gy }
			end
			goals[#goals + 1] = { t = "goto", text = p.name, map = p.map, x = p.x, y = p.y }
			goals[#goals + 1] = { t = "note", text = (L["Doma a %s (%s, nivel %d)%s. %s"]):format(p.name, p.fam, p.lvl,
				level < p.lvl and (L[" — necesitas nivel "] .. p.lvl) or "", p.why) }
			out[#out + 1] = { title = p.name, goals = goals }
		end
	end
	return out
end

local function transmogSteps()
	local class, _, faction, level = me()
	local t = V.TRANSMOG[faction] or V.TRANSMOG.Horde
	local out = { { title = L["Activar la transfiguración"], goals = {
		{ t = "goto", text = t.name .. L[", transfiguración ("] .. t.where .. ")", map = t.map, x = t.x, y = t.y },
		{ t = "note", text = L["Habla con "] .. t.name .. L[" y activa la transfiguración (es gratis). Las apariencias son de toda tu cuenta."] },
	} } }
	for _, s in ipairs(V.SetsFor(class, faction)) do
		local goals = {}
		if s.map then goals[#goals + 1] = { t = "goto", text = s.where:match("^[^.:(]+"), map = s.map, x = s.x, y = s.y } end
		local ok, from = V.CanWear(s, class, level)
		goals[#goals + 1] = { t = "note", text = (L["Nivel %s, %s%s. %s"]):format(s.lvl, ARMOR_NAME[s.armor],
			ok and "" or (L[" — podrás usarlo desde el nivel "] .. from .. L["; desbloquéalo igual"]), s.where) }
		for _, id in ipairs(s.items) do
			goals[#goals + 1] = { t = "collect", item = id, itemName = itemName(id), count = 1 }
		end
		out[#out + 1] = { title = s.name, goals = goals }
	end
	return out
end

V.GUIDES = {
	mascotas = { title = L["Mascotas de cazador"], build = petSteps },
	transfiguracion = { title = L["Transfiguración"], build = transmogSteps },
}

function V.OpenGuide(key)
	local g = V.GUIDES[key]
	if not g then return false, L["no conozco esa guía"] end
	local class, className = me()
	if key == "mascotas" and class ~= "HUNTER" then return false, L["solo los cazadores doman mascotas"] end
	return ns.Guide.Steps(key == "transfiguracion" and (g.title .. L[" de "] .. (className or L["tu clase"])) or g.title, g.build)
end

-- El catálogo -----------------------------------------------------------------------
-- Todo lo que se ve puesto (VitrinaData.lua: OrbeDeDalaran_Looks) y todas las bestias domables
-- (OrbeDeDalaran_Beasts), separados por categoría y con filtros.

local FAM = { [1] = L["Lobo"], [2] = L["Felino"], [3] = L["Araña"], [4] = L["Oso"], [5] = L["Jabalí"], [6] = L["Crocolisco"],
	[7] = L["Ave carroñera"], [8] = L["Cangrejo"], [9] = L["Gorila"], [11] = L["Raptor"], [12] = L["Zancaalta"], [20] = L["Escórpido"],
	[21] = L["Tortuga"], [24] = L["Murciélago"], [25] = L["Hiena"], [26] = L["Búho"], [27] = L["Serpiente alada"] }
local FAM_ICON = { [1] = "Wolf", [2] = "Cat", [3] = "Spider", [4] = "Bear", [5] = "Boar", [6] = "Crocolisk", [7] = "Vulture",
	[8] = "Crab", [9] = "Gorilla", [11] = "Raptor", [12] = "TallStrider", [20] = "Scorpid", [21] = "Turtle", [24] = "Bat",
	[25] = "Hyena", [26] = "Owl", [27] = "WindSerpent" }
-- Mazmorras donde hay bestias domables (mapa de cmangos); su x, y en los datos es la entrada
local DUNGEON = { [30] = L["Valle de Alterac"], [33] = L["Castillo de Colmillo Oscuro"], [36] = L["Minas de la Muerte"],
	[43] = L["Cuevas de los Lamentos"], [47] = L["Horado Rajacieno"], [48] = L["Cavernas de Brazanegra"], [70] = "Uldaman",
	[90] = "Gnomeregan", [109] = L["Templo de Atal'Hakkar"], [129] = L["Zahúrda Rajacieno"], [189] = L["Monasterio Escarlata"],
	[209] = "Zul'Farrak", [229] = L["Cumbre de Roca Negra"], [230] = L["Profundidades de Roca Negra"], [289] = "Scholomance",
	[309] = "Zul'Gurub", [329] = "Stratholme", [349] = "Maraudon", [429] = L["La Masacre"] }

-- Por familia (Classic 1.12): vida, armadura y daño en %, qué come y qué habilidades aprende
local FAM_STATS = {
	[1] = { 100, 105, 100, "carne", L["Mordisco, Carrera, Aullido furioso"] },
	[2] = { 98, 100, 110, L["carne, pescado"], L["Mordisco, Garra, Carrera, Acechar"] },
	[3] = { 100, 100, 107, "carne", L["Mordisco"] },
	[4] = { 108, 105, 91, L["de todo (pan, queso, pescado, fruta, hongos, carne)"], L["Garra"] },
	[5] = { 104, 109, 90, L["de todo (pan, queso, pescado, fruta, hongos, carne)"], L["Mordisco, Cargar"] },
	[6] = { 95, 110, 100, L["carne, pescado"], L["Mordisco"] },
	[7] = { 100, 105, 100, L["carne, pescado"], L["Mordisco, Garra, Lanzarse, Chillido"] },
	[8] = { 96, 113, 95, L["pan, pescado, fruta, hongos"], L["Garra"] },
	[9] = { 104, 100, 102, L["fruta, hongos"], L["Mordisco, Pisotón atronador"] },
	[11] = { 95, 103, 110, "carne", L["Mordisco, Garra"] },
	[12] = { 105, 100, 100, L["queso, fruta, hongos"], L["Mordisco"] },
	[20] = { 100, 110, 94, "carne", L["Garra, Veneno de escórpido"] },
	[21] = { 100, 113, 90, L["pescado, fruta, hongos"], L["Mordisco, Escudo de caparazón"] },
	[24] = { 100, 100, 107, L["fruta, hongos"], L["Mordisco, Lanzarse, Chillido"] },
	[25] = { 100, 105, 100, L["carne, fruta"], L["Mordisco, Carrera"] },
	[26] = { 100, 100, 107, "carne", L["Garra, Lanzarse, Chillido"] },
	[27] = { 100, 100, 107, L["pan, queso, pescado"], L["Mordisco, Lanzarse, Aliento de relámpago"] },
}
local FAM_BY_NAME = {}
for id, n in pairs(FAM) do FAM_BY_NAME[n] = id end
FAM_BY_NAME.Gato = 2

local function pct(v) return v > 100 and ("|cff40ff40" .. v .. "%|r") or v < 100 and ("|cffff9040" .. v .. "%|r") or (v .. "%") end

-- Estadísticas de una bestia (fam: número de familia; speed: ataque en ms)
function V.PetStats(fam, speed)
	local s, out = FAM_STATS[fam], {}
	if speed then
		out[#out + 1] = (L["Velocidad de ataque: |cffffd200%.1f s|r%s (la conserva al domarla)"]):format(speed / 1000,
			speed < 2000 and L[" |cff40ff40rápida|r"] or speed > 2000 and L[" |cffff9040lenta|r"] or "")
	end
	if s then
		out[#out + 1] = (L["Vida %s · Armadura %s · Daño %s"]):format(pct(s[1]), pct(s[2]), pct(s[3]))
		out[#out + 1] = L["Come: "] .. s[4]
		out[#out + 1] = L["Aprende: "] .. s[5]
	end
	return table.concat(out, "\n")
end

-- clase*100 + subclase del objeto
local SUB = { [400] = L["Varios"], [401] = L["Tela"], [402] = L["Cuero"], [403] = L["Malla"], [404] = L["Placas"], [406] = L["Escudo"],
	[200] = L["Hacha 1M"], [201] = L["Hacha 2M"], [202] = L["Arco"], [203] = L["Arma de fuego"], [204] = L["Maza 1M"], [205] = L["Maza 2M"],
	[206] = L["Arma de asta"], [207] = L["Espada 1M"], [208] = L["Espada 2M"], [210] = L["Bastón"], [213] = L["Arma de puño"],
	[214] = L["Varios"], [215] = L["Daga"], [216] = L["Arrojadiza"], [218] = L["Ballesta"], [219] = L["Varita"], [220] = L["Caña de pescar"] }
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80" }

-- Subclases de arma que sabe usar cada clase en Classic.
V.WEAPONS = {
	WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
	HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }, ROGUE = { 2, 3, 4, 7, 13, 15, 16, 18 },
	PRIEST = { 4, 10, 15, 19 }, SHAMAN = { 0, 1, 4, 5, 10, 13, 15 }, MAGE = { 7, 10, 15, 19 },
	WARLOCK = { 7, 10, 15, 19 }, DRUID = { 4, 5, 10, 13, 15 },
}
local ARMOR_RANK = { cloth = 1, leather = 2, mail = 3, plate = 4 }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }

V.CATS = {
	{ label = L["Mascotas recomendadas"], kind = "pet", hunter = true },
	{ label = L["Todas las bestias"], kind = "beast", hunter = true },
	{ label = L["Conjuntos recomendados"], kind = "set" },
	{ label = L["Cabeza"], inv = { 1 } }, { label = L["Hombros"], inv = { 3 } }, { label = L["Espalda"], inv = { 16 } },
	{ label = L["Pecho"], inv = { 5, 20 } }, { label = L["Camisa"], inv = { 4 } }, { label = L["Tabardo"], inv = { 19 } },
	{ label = L["Muñecas"], inv = { 9 } }, { label = L["Manos"], inv = { 10 } }, { label = L["Cintura"], inv = { 6 } },
	{ label = L["Piernas"], inv = { 7 } }, { label = L["Pies"], inv = { 8 } },
	{ label = L["Armas de una mano"], inv = { 13, 21, 22 } }, { label = L["Armas de dos manos"], inv = { 17 } },
	{ label = L["Escudos y mano izq."], inv = { 14, 23 } }, { label = L["A distancia"], inv = { 15, 26 } },
}

local looks, beasts
local function data()
	if looks then return looks, beasts end
	looks, beasts = {}, {}
	for line in (OrbeDeDalaran_Looks or ""):gmatch("[^\n]+") do
		local id, inv, q, cls, sub, req, name = line:match("^(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(.+)$")
		if id then
			looks[#looks + 1] = { id = tonumber(id), inv = tonumber(inv), q = tonumber(q), cls = tonumber(cls),
				sub = tonumber(sub), req = tonumber(req), name = name }
		end
	end
	for line in (OrbeDeDalaran_Beasts or ""):gmatch("[^\n]+") do
		local id, mn, mx, fam, rank, map, x, y, model, speed, inst, name = line:match("^(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t([%d.]+)\t([%d.]+)\t(%d+)\t(%d+)\t(%d+)\t(.+)$")
		if id then
			beasts[#beasts + 1] = { id = tonumber(id), min = tonumber(mn), max = tonumber(mx), fam = tonumber(fam),
				rank = tonumber(rank), map = tonumber(map), x = tonumber(x), y = tonumber(y), model = tonumber(model),
				speed = tonumber(speed), inst = DUNGEON[tonumber(inst)], name = name }
		end
	end
	table.sort(looks, function(a, b) return a.req < b.req or (a.req == b.req and a.name < b.name) end)
	table.sort(beasts, function(a, b) return a.min < b.min or (a.min == b.min and a.name < b.name) end)
	return looks, beasts
end

function V.Beast(id)
	local _, all = data()
	for _, b in ipairs(all) do if b.id == id then return b end end
end
V.Data = data

-- ¿Sabe tu clase usar este objeto a tu nivel? (no mira el nivel requerido: eso es otro filtro)
function V.CanUse(l, class, level)
	if l.cls == 2 then
		for _, s in ipairs(V.WEAPONS[class] or {}) do if s == l.sub then return true end end
		return false
	end
	if l.sub == 6 then return SHIELD[class] or false end
	if l.sub <= 1 or l.inv == 16 or l.inv == 4 or l.inv == 19 then return true end -- tela, capas, camisas, tabardos
	local a = V.ARMOR[class] or {}
	local best = ARMOR_RANK[a[1]] or 1
	if a[2] and level >= 40 then best = ARMOR_RANK[a[2]] end
	return l.sub <= best
end

-- f = { text, sub, q, mine, upto, fam, rare }
function V.Filter(cat, f, class, level, faction)
	data()
	local out, text = {}, (f.text or ""):lower()
	local function hit(name) return text == "" or name:lower():find(text, 1, true) end
	if cat.kind == "pet" then
		for _, p in ipairs(V.PetsFor(class, faction)) do if hit(p.name) then out[#out + 1] = p end end
	elseif cat.kind == "set" then
		for _, s in ipairs(V.SetsFor(class, faction)) do if hit(s.name) then out[#out + 1] = s end end
	elseif cat.kind == "beast" then
		for _, b in ipairs(beasts) do
			if hit(b.name) and (not f.fam or b.fam == f.fam) and (not f.upto or b.min <= level)
				and (not f.rare or b.rank == 2 or b.rank == 4) then out[#out + 1] = b end
		end
	else
		local inv = {}
		for _, i in ipairs(cat.inv) do inv[i] = true end
		for _, l in ipairs(looks) do
			if inv[l.inv] and hit(l.name) and (not f.sub or l.cls * 100 + l.sub == f.sub) and l.q >= (f.q or 0)
				and (not f.upto or l.req <= level) and (not f.mine or V.CanUse(l, class, level)) then out[#out + 1] = l end
		end
	end
	return out
end

-- Los tipos (Tela, Arco, ...) que hay en una categoría, para el botón "Tipo".
local function subsOf(cat)
	if cat.subs then return cat.subs end
	local seen, inv = {}, {}
	for _, i in ipairs(cat.inv) do inv[i] = true end
	for _, l in ipairs(data()) do if inv[l.inv] then seen[l.cls * 100 + l.sub] = true end end
	cat.subs = {}
	for k in pairs(seen) do if SUB[k] then cat.subs[#cat.subs + 1] = k end end
	table.sort(cat.subs, function(a, b) return SUB[a] < SUB[b] end)
	return cat.subs
end

-- El siguiente valor de una lista que da la vuelta (nil = "todos").
local function cycle(list, v)
	if v == nil then return list[1] end
	for i, x in ipairs(list) do if x == v then return list[i + 1] end end
	return nil
end

local function zoneName(map)
	local ok, i = pcall(C_Map and C_Map.GetMapInfo or error, map)
	return ok and i and i.name or nil
end

local function itemIcon(id)
	local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local ok, icon = pcall(get or error, id)
	return ok and icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- De dónde sale un objeto, según Polestar (hasta 4 líneas).
local function sourcesText(id)
	local DB = Polestar and Polestar.ItemDB
	if not DB then return "" end
	pcall(DB.Load)
	local ok, list = pcall(DB.Sources, id)
	if not ok or not list or #list == 0 then return L["|cff9d9d9dPolestar no sabe de dónde sale: puede ser botín de cualquier enemigo o de subasta.|r"] end
	local out = {}
	for i, s in ipairs(list) do
		if i > 4 then out[#out + 1] = (L["|cff9d9d9d...y %d lugares más|r"]):format(#list - 4); break end
		if s.kind == "quest" then
			out[#out + 1] = (L["Misión: |cffffd200%s|r%s"]):format(s.name or ("#" .. s.quest), s.zoneName and (" (" .. s.zoneName .. ")") or "")
		elseif s.kind == "drop" then
			out[#out + 1] = (L["Botín: |cffffd200%s|r %s%%%s"]):format(s.npcName or ("#" .. s.npc), s.pct or "?", s.zoneName and (L[" en "] .. s.zoneName) or "")
		elseif s.kind == "craft" then
			out[#out + 1] = (L["Fabricado: %s%s"]):format(s.profession or L["profesión"], s.skill and (" (" .. s.skill .. ")") or "")
		end
	end
	return table.concat(out, "\n")
end

local ROW, cat, rows, offset, results, current = 20, nil, {}, 0, {}, nil
local filters = { mine = true }
local ui = {}
V.ui = ui -- para los tests

local function rowLook(e, kind)
	if kind == "beast" then
		local zone = e.inst or zoneName(e.map)
		return "Interface\\Icons\\Ability_Hunter_Pet_" .. (FAM_ICON[e.fam] or "Wolf"),
			(e.rank == 2 or e.rank == 4) and ("|cffa335ee" .. e.name .. "|r") or e.name,
			("%s %s%s"):format(e.min == e.max and e.min or (e.min .. "-" .. e.max), FAM[e.fam] or "", zone and (" · " .. zone) or "")
	elseif kind == "pet" then
		return "Interface\\Icons\\Ability_Hunter_BeastTaming", "|cffffd200" .. e.name .. "|r", ("%d %s"):format(e.lvl, e.fam)
	elseif kind == "set" then
		return itemIcon(e.items[1]), "|cffffd200" .. e.name .. "|r", ("%s %s"):format(e.lvl, ARMOR_NAME[e.armor])
	end
	return itemIcon(e.id), "|cff" .. (QUALITY[e.q] or "ffffff") .. e.name .. "|r", ("%d %s"):format(e.req, SUB[e.cls * 100 + e.sub] or "")
end

local show -- definida abajo

local function redraw()
	local list = ui.list
	local n = math.max(1, math.floor((list:GetHeight() or 300) / ROW))
	offset = math.max(0, math.min(offset, #results - n))
	for i = 1, math.max(n, #rows) do
		local r = rows[i]
		if not r and i <= n then
			r = CreateFrame("Button", nil, list)
			r:SetHeight(ROW)
			r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
			r:SetPoint("RIGHT", list, "RIGHT", 0, 0)
			r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			r.sel = r:CreateTexture(nil, "BACKGROUND")
			r.sel:SetAllPoints()
			r.sel:SetColorTexture(0.55, 0.35, 0.9, 0.25)
			r.icon = r:CreateTexture(nil, "ARTWORK")
			r.icon:SetSize(ROW - 2, ROW - 2)
			r.icon:SetPoint("LEFT", 1, 0)
			r.right = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			r.right:SetPoint("RIGHT", -4, 0)
			r.right:SetJustifyH("RIGHT")
			r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
			r.name:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
			r.name:SetJustifyH("LEFT")
			r.name:SetWordWrap(false)
			r:SetScript("OnClick", function(self) show(self.entry) end)
			r:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				if self.entry.inv then GameTooltip:SetItemByID(self.entry.id) else GameTooltip:SetText(self.entry.name) end
				GameTooltip:Show()
			end)
			r:SetScript("OnLeave", function() GameTooltip:Hide() end)
			rows[i] = r
		end
		local e = i <= n and results[offset + i]
		if r then
			r:SetShown(e and true or false)
			if e then
				r.entry = e
				local icon, name, right = rowLook(e, cat.kind)
				r.icon:SetTexture(icon)
				r.name:SetText(name)
				r.right:SetText(right)
				r.sel:SetShown(e == current)
			end
		end
	end
	ui.bar:SetMinMaxValues(0, math.max(0, #results - n))
	ui.bar:SetShown(#results > n)
	ui.bar.quiet = true
	ui.bar:SetValue(offset)
	ui.bar.quiet = false
end

local function labels()
	local k = cat.kind
	local looksCat = k == nil
	ui.kind:SetShown(looksCat or k == "beast")
	ui.quality:SetShown(looksCat)
	ui.mine:SetShown(looksCat or k == "beast")
	ui.upto:SetShown(looksCat or k == "beast")
	ui.mine:ClearAllPoints()
	ui.mine:SetPoint("LEFT", looksCat and ui.quality or ui.kind, "RIGHT", 4, 0)
	if k == "beast" then
		ui.kind.text:SetText(L["Familia: "] .. (filters.fam and FAM[filters.fam] or "todas"))
		ui.mine.text:SetText((filters.rare and "|cff40ff40[x]|r" or "[  ]") .. L[" Solo raros"])
	else
		ui.kind.text:SetText(L["Tipo: "] .. (filters.sub and SUB[filters.sub] or "todos"))
		ui.mine.text:SetText((filters.mine and "|cff40ff40[x]|r" or "[  ]") .. L[" Para mi clase"])
	end
	local q = filters.q or 0
	ui.quality.text:SetText(q == 0 and L["Calidad: todas"] or ("|cff" .. QUALITY[q] .. ({ "", L["Verde o más"], L["Azul o más"], L["Épica o más"], "Legendaria" })[q] .. "|r"))
	ui.upto.text:SetText((filters.upto and "|cff40ff40[x]|r" or "[  ]") .. L[" Hasta mi nivel"])
	for _, b in ipairs(ui.cats) do b.sel:SetShown(b.cat == cat) end
end

local function refresh(keep)
	local class, _, faction, level = me()
	results = V.Filter(cat, filters, class, level, faction)
	if not keep then offset = 0 end
	labels()
	ui.count:SetText((L["%d resultado%s"]):format(#results, #results == 1 and "" or "s"))
	redraw()
	if not keep and results[1] and (cat.kind == "pet" or cat.kind == "set") then show(results[1]) end
end

local function pick(c)
	cat = c
	filters.sub, filters.fam = nil, nil
	refresh()
end

-- Mostrar en el modelo: los objetos se van sumando sobre tu personaje; "Desvestir" empieza de cero.
local function dress(undress)
	local m = ui.model
	if undress or not m.onPlayer then
		m:SetUnit("player")
		m.onPlayer = true
		if undress and m.Undress then m:Undress() end
	end
end

show = function(e)
	current = e
	local m, kind = ui.model, cat.kind
	local class, _, _, level = me()
	if kind == "pet" or kind == "beast" then
		m.onPlayer = false
		m:ClearModel()
		-- por modelo: SetCreature solo dibuja criaturas que el juego ya vio cerca
		local b = kind == "beast" and e or V.Beast(e.id)
		if b and b.model and m.SetDisplayInfo then m:SetDisplayInfo(b.model) else m:SetCreature(e.id) end
		if kind == "pet" then
			ui.info:SetText((L["|cffffd200%s|r  |cff9d9d9d%s, nivel %d%s|r\n%s\n%s"]):format(e.name, e.fam, e.lvl,
				level < e.lvl and L[" (aún no puedes domarlo)"] or "", e.why,
				V.PetStats(FAM_BY_NAME[e.fam:match("^(%S+)")], b and b.speed)))
		else
			local rank = (e.rank == 2 or e.rank == 4) and L[" |cffa335eeraro|r"] or (e.rank == 1 and L[" élite"] or "")
			ui.info:SetText((L["|cffffd200%s|r  |cff9d9d9d%s, nivel %s%s|r\n%s (%.1f, %.1f)%s\n%s"]):format(e.name, FAM[e.fam] or "",
				e.min == e.max and e.min or (e.min .. "-" .. e.max), rank,
				e.inst and (L["Dentro de |cffffd200"] .. e.inst .. L["|r; entrada en "] .. (zoneName(e.map) or "")) or zoneName(e.map) or "", e.x, e.y,
				level < e.min and (L["\n|cffff9040Necesitas nivel "] .. e.min .. L[" para domarlo.|r"]) or "", V.PetStats(e.fam, e.speed)))
		end
	elseif kind == "set" then
		dress(true)
		C_Timer.After(0.1, function() for _, id in ipairs(e.items) do pcall(m.TryOn, m, "item:" .. id) end end)
		local names = {}
		for _, id in ipairs(e.items) do names[#names + 1] = ns.Links.Item(id) end
		local ok, from = V.CanWear(e, class, level)
		ui.info:SetText((L["|cffffd200%s|r  |cff9d9d9dnivel %s, %s|r  %s\n%s\n%s"]):format(e.name, e.lvl, ARMOR_NAME[e.armor],
			ok and L["|cff40ff40ya puedes usarlo|r"] or (L["|cffff9040desde nivel "] .. from .. "|r"), e.where, table.concat(names, " ")))
	else
		dress(false)
		pcall(m.TryOn, m, "item:" .. e.id)
		local can = V.CanUse(e, class, level) and level >= e.req
		ui.info:SetText((L["%s  |cff9d9d9d%s, nivel %d|r  %s\n%s"]):format(ns.Links.Item(e.id), SUB[e.cls * 100 + e.sub] or "",
			e.req, can and L["|cff40ff40puedes usarlo|r"] or L["|cffff9040aún no puedes usarlo (desbloquea el aspecto igual)|r"],
			sourcesText(e.id)))
	end
	local looksLike = kind == "set" or kind == nil
	ui.try:SetShown(looksLike)
	ui.undress:SetShown(looksLike)
	redraw()
end

local function goTo()
	local e = current
	if not e then return end
	local ok, why, info
	if e.map then
		ok, why, info = ns.Guide.Steps(e.name, function()
			return { { title = e.name, goals = { { t = "goto", text = e.name, map = e.map, x = e.x, y = e.y } } } }
		end)
	elseif cat.kind == "pet" then
		ok, why = ns.Guide.To("npc", e.id)
	elseif e.inv then
		ok, why = ns.Guide.To("item", e.id)
	else
		ok, why = false, L["este se consigue en varios lugares: mira la guía completa"]
	end
	if not ok then ns.Print(L["No pude abrir la ruta: %s"], tostring(why)) elseif info then ns.Print("%s", info) end
end

local function toggle(parent, w, onClick)
	local b = W.OrbButton(parent, "", w, 22, function() onClick(); refresh() end)
	return b
end

function V.Build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	local isHunter = select(2, UnitClass("player")) == "HUNTER"

	-- Categorías, a la izquierda
	local side = CreateFrame("Frame", nil, f)
	side:SetPoint("TOPLEFT", 6, -6)
	side:SetPoint("BOTTOMLEFT", 6, 6)
	side:SetWidth(140)
	ui.cats = {}
	local y = 0
	for _, c in ipairs(V.CATS) do
		if not c.hunter or isHunter then
			if c.inv and not ui.headed then -- separador antes de las ranuras
				ui.headed = true
				local h = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				h:SetPoint("TOPLEFT", 4, -y - 4)
				h:SetText(L["Aspectos por ranura"])
				y = y + 20
			end
			local b = CreateFrame("Button", nil, side)
			b:SetSize(140, 19)
			b:SetPoint("TOPLEFT", 0, -y)
			b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			b.sel = b:CreateTexture(nil, "BACKGROUND")
			b.sel:SetAllPoints()
			b.sel:SetColorTexture(0.55, 0.35, 0.9, 0.35)
			b.text = b:CreateFontString(nil, "OVERLAY", c.inv and "GameFontHighlightSmall" or "GameFontNormalSmall")
			b.text:SetPoint("LEFT", 6, 0)
			b.text:SetText(c.label)
			b.cat = c
			b:SetScript("OnClick", function() pick(c) end)
			ui.cats[#ui.cats + 1] = b
			y = y + 19
		end
	end

	-- Filtros, arriba
	local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	search:SetSize(110, 20)
	search:SetPoint("TOPLEFT", side, "TOPRIGHT", 16, -2)
	search:SetAutoFocus(false)
	search:SetScript("OnEscapePressed", search.ClearFocus)
	search:SetScript("OnEnterPressed", search.ClearFocus)
	search:SetScript("OnTextChanged", function(self) filters.text = self:GetText(); refresh() end)
	local hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 2, 0)
	hint:SetText("Buscar...")
	search:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)

	ui.kind = toggle(f, 120, function()
		if cat.kind == "beast" then
			local fams = {}
			for k in pairs(FAM) do fams[#fams + 1] = k end
			table.sort(fams, function(a, b) return FAM[a] < FAM[b] end)
			filters.fam = cycle(fams, filters.fam)
		else
			filters.sub = cycle(subsOf(cat), filters.sub)
		end
	end)
	ui.kind:SetPoint("LEFT", search, "RIGHT", 6, 0)
	ui.kind.tip = L["Clic para cambiar (vuelve a \"todos\" al final)"]
	ui.quality = toggle(f, 96, function() filters.q = ({ [0] = 2, 3, 3, 4, 0 })[filters.q or 0] end)
	ui.quality:SetPoint("LEFT", ui.kind, "RIGHT", 4, 0)
	ui.mine = toggle(f, 108, function()
		if cat.kind == "beast" then filters.rare = not filters.rare else filters.mine = not filters.mine end
	end)
	ui.mine:SetPoint("LEFT", ui.quality, "RIGHT", 4, 0)
	ui.mine.tip = L["Armaduras y armas que tu clase sabe usar (la malla o las placas, desde el 40)"]
	ui.upto = toggle(f, 108, function() filters.upto = not filters.upto end)
	ui.upto:SetPoint("LEFT", ui.mine, "RIGHT", 4, 0)

	-- Lista, al medio
	ui.list = CreateFrame("Frame", nil, f)
	ui.list:SetPoint("TOPLEFT", side, "TOPRIGHT", 10, -32)
	ui.list:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT", 10, 18)
	ui.list:SetWidth(250)
	ui.list:EnableMouseWheel(true)
	ui.list:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; redraw() end)
	ui.list:SetScript("OnSizeChanged", function() if cat then redraw() end end)
	ui.bar = CreateFrame("Slider", nil, f)
	ui.bar:SetOrientation("VERTICAL")
	ui.bar:SetPoint("TOPLEFT", ui.list, "TOPRIGHT", 2, 0)
	ui.bar:SetPoint("BOTTOMLEFT", ui.list, "BOTTOMRIGHT", 2, 0)
	ui.bar:SetWidth(12)
	ui.bar:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
	ui.bar:SetValueStep(1)
	ui.bar:SetScript("OnValueChanged", function(self, v)
		if not self.quiet then offset = math.floor(v + 0.5); redraw() end
	end)
	ui.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	ui.count:SetPoint("TOPLEFT", ui.list, "BOTTOMLEFT", 2, -3)

	-- Vista previa, a la derecha
	local m = CreateFrame("DressUpModel", nil, f)
	m:SetPoint("TOPLEFT", ui.list, "TOPRIGHT", 20, 0)
	m:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 150)
	m:EnableMouse(true)
	m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
	m:SetScript("OnMouseUp", function(self) self.dragX = nil end)
	m:SetScript("OnUpdate", function(self)
		if self.dragX then
			local x = GetCursorPosition()
			self:SetFacing((self:GetFacing() or 0) + (x - self.dragX) * 0.02)
			self.dragX = x
		end
	end)
	ui.model = m
	local spin = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	spin:SetPoint("TOP", m, "TOP", 0, -2)
	spin:SetText(L["arrastra para girar"])

	ui.info = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ui.info:SetPoint("TOPLEFT", m, "BOTTOMLEFT", 0, -4)
	ui.info:SetPoint("TOPRIGHT", m, "BOTTOMRIGHT", 0, -4)
	ui.info:SetHeight(110)
	ui.info:SetJustifyH("LEFT")
	ui.info:SetJustifyV("TOP")

	local go = W.OrbButton(f, L["Llévame"], 80, 22, goTo)
	go:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 0, -144)
	go.tip = L["Abre en Polestar la ruta hasta ahí"]
	ui.try = W.OrbButton(f, L["Probador"], 76, 22, function()
		if not current or not DressUpItemLink then return end
		for _, id in ipairs(current.items or { current.id }) do pcall(DressUpItemLink, "item:" .. id) end
	end)
	ui.try:SetPoint("LEFT", go, "RIGHT", 4, 0)
	ui.try.tip = L["Lo abre en el probador del juego"]
	ui.undress = W.OrbButton(f, L["Desvestir"], 76, 22, function() dress(true) end)
	ui.undress:SetPoint("LEFT", ui.try, "RIGHT", 4, 0)
	ui.undress.tip = L["Quita todo para probar piezas sueltas de cero (las piezas que eliges se van sumando)"]
	local guide = W.OrbButton(f, L["Guía"], 60, 22, function()
		local ok, why = V.OpenGuide((cat.kind == "pet" or cat.kind == "beast") and "mascotas" or "transfiguracion")
		if not ok then ns.Print(L["No pude abrir la guía: %s"], tostring(why)) end
	end)
	guide:SetPoint("LEFT", ui.undress, "RIGHT", 4, 0)
	guide.tip = L["La guía completa en Polestar (mascotas o transfiguración)"]

	f:SetScript("OnShow", function()
		if not cat then pick(V.CATS[isHunter and 1 or 3]) end
	end)
	return f
end


ns.Command("vitrina", function() ns.Window.Show(); ns.Window.Tab(3) end, L["mascotas y aspectos en 3D"])
ns.Command("mascotas", function() local ok, why = V.OpenGuide("mascotas"); if not ok then ns.Print(tostring(why)) end end,
	L["abre en Polestar la guía de mascotas de cazador"])
ns.Command("transfiguracion", function() local ok, why = V.OpenGuide("transfiguracion"); if not ok then ns.Print(tostring(why)) end end,
	L["abre en Polestar la guía de transfiguración de tu clase"])

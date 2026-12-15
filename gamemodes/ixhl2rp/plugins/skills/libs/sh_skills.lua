
--[[
	Librería de habilidades (ix.skills).

	Cada habilidad se define en un archivo dentro de la carpeta "skills" del plugin (sh_<id>.lua) usando la tabla SKILL:

		SKILL.name = "skillCooking"            -- frase de idioma (o texto directo)
		SKILL.description = "skillCookingDesc" -- frase de idioma (o texto directo)
		SKILL.major = {"per"}                  -- atributos que la potencian mucho
		SKILL.minor = {"int"}                  -- atributos que la potencian poco
		SKILL.order = 1                        -- orden en el menú
		SKILL.color = Color(...)               -- color de la tarjeta si no hay imagen
		SKILL.image = "hl2veta/skills/x.png"   -- (opcional) imagen de fondo de la tarjeta (materials/...)
		SKILL.maxLevel = 50                    -- (opcional) por defecto usa la config skillMaxLevel

		function SKILL:OnSetup(client, character, level) end         -- (servidor) al hacer spawn
		function SKILL:OnLevelChanged(client, character, level, old) end -- (servidor) al cambiar de nivel

	API útil para otros plugins:
		character:GetSkill(id)                 -> nivel actual
		character:GetSkillTotal()              -> suma de niveles
		ix.skills.GetModifier(character, id)   -> modificador para tiradas (d20 + modificador)
		ix.skills.Check(character, id, dc)     -> (servidor/compartido) tirada contra dificultad
		ix.skills.AddXP(character, id, amount) -> (servidor) da experiencia (multiplicada por los atributos)
		ix.skills.SetLevel(character, id, lvl) -> (servidor)
]]

ix.skills = ix.skills or {}
ix.skills.list = ix.skills.list or {}
ix.skills.accent = Color(240, 190, 60)

function ix.skills.LoadFromDir(directory)
	for _, v in ipairs(file.Find(directory .. "/*.lua", "LUA")) do
		local niceName = v:sub(4, -5)

		SKILL = ix.skills.list[niceName] or {}
			SKILL.uniqueID = niceName

			if (PLUGIN) then
				SKILL.plugin = PLUGIN.uniqueID
			end

			ix.util.Include(directory .. "/" .. v, "shared")

			SKILL.name = SKILL.name or niceName
			SKILL.description = SKILL.description or ""
			SKILL.major = SKILL.major or {}
			SKILL.minor = SKILL.minor or {}
			SKILL.order = SKILL.order or 100

			ix.skills.list[niceName] = SKILL
		SKILL = nil
	end
end

function ix.skills.Get(id)
	return ix.skills.list[id]
end

-- Habilidades ordenadas por SKILL.order.
function ix.skills.GetSorted()
	local result = {}

	for _, v in pairs(ix.skills.list) do
		result[#result + 1] = v
	end

	table.sort(result, function(a, b)
		if (a.order != b.order) then
			return a.order < b.order
		end

		return a.uniqueID < b.uniqueID
	end)

	return result
end

-- Atributos ordenados por ATTRIBUTE.order: {{key = "str", attribute = ATTRIBUTE}, ...}
function ix.skills.GetSortedAttributes()
	local result = {}

	for k, v in pairs(ix.attributes.list) do
		result[#result + 1] = {key = k, attribute = v}
	end

	table.sort(result, function(a, b)
		local orderA, orderB = a.attribute.order or 100, b.attribute.order or 100

		if (orderA != orderB) then
			return orderA < orderB
		end

		return a.key < b.key
	end)

	return result
end

-- Habilidades a las que un atributo da mejora mayor y menor.
function ix.skills.GetAttributeSkills(attributeKey)
	local major, minor = {}, {}

	for _, skill in ipairs(ix.skills.GetSorted()) do
		if (table.HasValue(skill.major, attributeKey)) then
			major[#major + 1] = skill
		elseif (table.HasValue(skill.minor, attributeKey)) then
			minor[#minor + 1] = skill
		end
	end

	return major, minor
end

do
	local accents = {
		["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
		["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n"
	}

	-- minúsculas y sin tildes, para buscar por nombre
	function ix.skills.Normalize(text)
		text = tostring(text or ""):gsub("\195[\128-\191]", accents)

		return text:lower():Trim()
	end

	local function MatchesName(phrase, query)
		for _, language in pairs(ix.lang.stored) do
			local name = language[phrase]

			if (isstring(name) and ix.skills.Normalize(name):find(query, 1, true) == 1) then
				return true
			end
		end

		return ix.skills.Normalize(phrase):find(query, 1, true) == 1
	end

	-- Busca una habilidad por id o por nombre (en cualquier idioma, sin importar tildes).
	function ix.skills.Find(text)
		local query = ix.skills.Normalize(text)

		if (query == "") then
			return
		end

		if (ix.skills.list[query]) then
			return query, ix.skills.list[query]
		end

		for id, skill in SortedPairs(ix.skills.list) do
			if (MatchesName(skill.name, query)) then
				return id, skill
			end
		end
	end

	-- Busca un atributo por id o por nombre.
	function ix.skills.FindAttribute(text)
		local query = ix.skills.Normalize(text)

		if (query == "") then
			return
		end

		if (ix.attributes.list[query]) then
			return query, ix.attributes.list[query]
		end

		for key, attribute in SortedPairs(ix.attributes.list) do
			if (MatchesName(attribute.name, query)) then
				return key, attribute
			end
		end
	end
end

function ix.skills.GetMaxLevel(id)
	local skill = ix.skills.list[id]

	return (skill and skill.maxLevel) or ix.config.Get("skillMaxLevel", 50)
end

function ix.skills.GetMaxTotal()
	return ix.config.Get("skillMaxTotal", 120)
end

-- Experiencia necesaria para pasar de "level" a "level + 1".
function ix.skills.GetRequiredXP(level)
	local base = ix.config.Get("skillXPBase", 100)
	local scale = ix.config.Get("skillXPScale", 0.04)

	return math.max(1, math.Round(base * (1 + (level or 0) * scale)))
end

local function SumAttributes(character, list)
	local total = 0

	for _, key in ipairs(list or {}) do
		total = total + (tonumber(character:GetAttribute(key, 0)) or 0)
	end

	return total
end

-- Multiplicador de experiencia según los atributos (incluye potenciaciones temporales de objetos).
function ix.skills.GetMultiplier(character, id)
	local skill = ix.skills.list[id]

	if (!skill or !character) then
		return 1
	end

	local value = 1
		+ SumAttributes(character, skill.major) * ix.config.Get("skillMajorBonus", 0.1)
		+ SumAttributes(character, skill.minor) * ix.config.Get("skillMinorBonus", 0.05)

	return math.max(value, 0)
end

-- Modificador estilo D&D para tiradas: nivel / 5 + atributo mayor / 2 + atributo menor / 4.
function ix.skills.GetModifier(character, id)
	local skill = ix.skills.list[id]

	if (!skill or !character) then
		return 0
	end

	return math.floor(character:GetSkill(id) / 5)
		+ math.floor(SumAttributes(character, skill.major) / 2)
		+ math.floor(SumAttributes(character, skill.minor) / 4)
end

function ix.skills.GetAttributeModifier(character, key)
	return math.floor((tonumber(character:GetAttribute(key, 0)) or 0) / 2)
end

-- Tirada d20 + modificador contra una dificultad. Devuelve: éxito, total, dado, modificador.
function ix.skills.Check(character, id, difficulty)
	local roll = math.random(1, 20)
	local modifier = ix.skills.GetModifier(character, id)
	local total = roll + modifier

	return total >= (difficulty or 10), total, roll, modifier
end

-- Copia normalizada de los datos de una habilidad: {level, xp, auto}
function ix.skills.GetData(character, id)
	local data = character and character:GetSkills()[id]

	return {
		level = istable(data) and tonumber(data.level) or 0,
		xp = istable(data) and tonumber(data.xp) or 0,
		auto = istable(data) and data.auto == true or false
	}
end

-- Puede subir de nivel manualmente ahora mismo.
function ix.skills.CanLevelUp(character, id, data)
	data = data or ix.skills.GetData(character, id)

	if (data.level >= ix.skills.GetMaxLevel(id)) then
		return false, "skillAtMax"
	end

	if (character:GetSkillTotal() >= ix.skills.GetMaxTotal()) then
		return false, "skillTotalCap"
	end

	if (data.xp < ix.skills.GetRequiredXP(data.level)) then
		return false, "skillNotReady"
	end

	return true
end

--- Variable de personaje: {[id] = {level = n, xp = n, auto = bool}}
ix.char.RegisterVar("skills", {
	field = "skills",
	fieldType = ix.type.text,
	default = {},
	isLocal = true,
	bNoDisplay = true
})

do
	local CHAR = ix.meta.character

	function CHAR:GetSkill(id, default)
		local data = self:GetSkills()[id]

		return istable(data) and tonumber(data.level) or default or 0
	end

	function CHAR:GetSkillXP(id)
		local data = self:GetSkills()[id]

		return istable(data) and tonumber(data.xp) or 0
	end

	function CHAR:GetSkillTotal()
		local total = 0
		local skills = self:GetSkills()

		for id in pairs(ix.skills.list) do
			local data = skills[id]

			total = total + (istable(data) and tonumber(data.level) or 0)
		end

		return total
	end
end

if (SERVER) then
	local function Store(character, id, data)
		local skills = character:GetSkills()

		skills[id] = {
			level = data.level,
			xp = math.Round(data.xp, 2),
			auto = data.auto or nil
		}

		character:SetSkills(skills)
	end

	local function LevelChanged(character, id, oldLevel, newLevel)
		if (oldLevel == newLevel) then
			return
		end

		local skill = ix.skills.list[id]
		local client = character:GetPlayer()
		local bActive = IsValid(client) and client:GetCharacter() == character

		if (bActive and skill.OnLevelChanged) then
			skill:OnLevelChanged(client, character, newLevel, oldLevel)
		end

		hook.Run("CharacterSkillLevelChanged", character, id, oldLevel, newLevel)

		if (bActive and newLevel > oldLevel) then
			client:Notify(L("skillLevelUp", client, L(skill.name, client), newLevel))
		end
	end

	-- Aplica subidas automáticas y limita la experiencia cuando no se puede subir.
	local function Process(character, id, data)
		local maxLevel = ix.skills.GetMaxLevel(id)
		local maxTotal = ix.skills.GetMaxTotal()
		local total = character:GetSkillTotal() - character:GetSkill(id) + data.level

		while (data.level < maxLevel) do
			local required = ix.skills.GetRequiredXP(data.level)

			if (data.xp < required) then
				break
			end

			if (data.auto and total < maxTotal) then
				data.xp = data.xp - required
				data.level = data.level + 1
				total = total + 1
			else
				data.xp = required
				break
			end
		end

		if (data.level >= maxLevel) then
			data.level = maxLevel
			data.xp = 0
		end
	end

	--- Da experiencia a una habilidad. Devuelve la experiencia final ganada.
	-- @bool bRaw si es true no se aplican los multiplicadores de atributos ni de config
	function ix.skills.AddXP(character, id, amount, bRaw)
		local skill = ix.skills.list[id]

		if (!character or !skill or !isnumber(amount) or amount <= 0) then
			return 0
		end

		if (hook.Run("CanCharacterGainSkillXP", character, id, amount) == false) then
			return 0
		end

		if (!bRaw) then
			amount = amount * ix.skills.GetMultiplier(character, id) * ix.config.Get("skillXPRate", 1)
		end

		if (amount <= 0) then
			return 0
		end

		local data = ix.skills.GetData(character, id)
		local required = ix.skills.GetRequiredXP(data.level)

		if (data.level >= ix.skills.GetMaxLevel(id)) then
			return 0
		end

		-- barra llena y sin poder subir: no hace falta guardar ni enviar nada
		if (data.xp >= required and (!data.auto or character:GetSkillTotal() >= ix.skills.GetMaxTotal())) then
			return 0
		end

		local oldLevel = data.level

		data.xp = data.xp + amount
		Process(character, id, data)
		Store(character, id, data)
		LevelChanged(character, id, oldLevel, data.level)

		return amount
	end

	--- Subida manual (cuando la auto-nivelación está desactivada).
	function ix.skills.LevelUp(character, id)
		if (!ix.skills.list[id]) then
			return false, "skillNotReady"
		end

		local data = ix.skills.GetData(character, id)
		local bCan, reason = ix.skills.CanLevelUp(character, id, data)

		if (!bCan) then
			return false, reason
		end

		local oldLevel = data.level

		data.xp = data.xp - ix.skills.GetRequiredXP(data.level)
		data.level = data.level + 1

		Process(character, id, data)
		Store(character, id, data)
		LevelChanged(character, id, oldLevel, data.level)

		return true
	end

	function ix.skills.SetAuto(character, id, bAuto)
		if (!ix.skills.list[id]) then
			return
		end

		local data = ix.skills.GetData(character, id)
		local oldLevel = data.level

		data.auto = bAuto == true

		Process(character, id, data)
		Store(character, id, data)
		LevelChanged(character, id, oldLevel, data.level)
	end

	--- Fija el nivel (comandos de administración). Ignora el máximo combinado.
	function ix.skills.SetLevel(character, id, level)
		if (!ix.skills.list[id]) then
			return
		end

		local data = ix.skills.GetData(character, id)
		local oldLevel = data.level

		data.level = math.Clamp(math.floor(tonumber(level) or 0), 0, ix.skills.GetMaxLevel(id))
		data.xp = 0

		Store(character, id, data)
		LevelChanged(character, id, oldLevel, data.level)

		return data.level
	end

	function ix.skills.Reset(character)
		local old = {}

		for id in pairs(ix.skills.list) do
			old[id] = character:GetSkill(id)
		end

		character:SetSkills({})

		for id, level in pairs(old) do
			LevelChanged(character, id, level, 0)
		end
	end

	-- Aplica los efectos pasivos de las habilidades (llamado en PostPlayerLoadout).
	function ix.skills.Setup(client)
		local character = client:GetCharacter()

		if (!character) then
			return
		end

		for id, skill in pairs(ix.skills.list) do
			if (skill.OnSetup) then
				skill:OnSetup(client, character, character:GetSkill(id))
			end
		end
	end
end

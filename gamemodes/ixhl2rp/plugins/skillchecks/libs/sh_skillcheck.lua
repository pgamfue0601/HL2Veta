
--[[
	ix.skillcheck: núcleo de las pruebas de habilidad.

	- Registro de acciones de resultado (sh_actions.lua), elementos predefinidos y efectos (sh_presets.lua).
	- Tirada: la misma convención que el plugin "skills" (/SkillRoll): d100 + nivel completo de la habilidad
	  contra la dificultad. Críticos, pifias y márgenes se configuran en la categoría "Pruebas de habilidad".
	- Validación de los datos que envía el editor (todo se comprueba en el servidor).

	Nota: este plugin carga antes que "skills" (orden alfabético), así que ix.skills solo se usa en tiempo de
	ejecución, nunca al cargar los archivos.
]]

ix.skillcheck = ix.skillcheck or {}
ix.skillcheck.actions = {}
ix.skillcheck.actionOrder = {}
ix.skillcheck.presets = {}
ix.skillcheck.presetOrder = {}
ix.skillcheck.effects = {}
ix.skillcheck.effectOrder = {}

ix.skillcheck.MAX_ACTIONS = 24
ix.skillcheck.RESULT_KEYS = {"success", "failure", "fumble"}
ix.skillcheck.USE_DISTANCE = 128

--[[ Registro ]]

--- Registra una acción que se puede añadir a un resultado.
-- data.name: frase; data.description: frase (opcional)
-- data.params: lista de {key, type, label, default, ...} (tipos en ix.skillcheck.SanitizeParam)
-- data.Run(context, params): solo en el servidor. context = {client, character, interaction, entity, result}
function ix.skillcheck.RegisterAction(id, data)
	data.id = id
	data.params = data.params or {}

	if (!ix.skillcheck.actions[id]) then
		ix.skillcheck.actionOrder[#ix.skillcheck.actionOrder + 1] = id
	end

	ix.skillcheck.actions[id] = data
end

--- Registra un elemento predefinido para crear en el escenario: {name, model ("" = sin modelo), effect}.
function ix.skillcheck.RegisterPreset(id, data)
	data.id = id

	if (!ix.skillcheck.presets[id]) then
		ix.skillcheck.presetOrder[#ix.skillcheck.presetOrder + 1] = id
	end

	ix.skillcheck.presets[id] = data
end

--- Registra un efecto continuo de los elementos: {name, Think(entity) en el cliente, opcional}.
function ix.skillcheck.RegisterEffect(id, data)
	data.id = id

	if (!ix.skillcheck.effects[id]) then
		ix.skillcheck.effectOrder[#ix.skillcheck.effectOrder + 1] = id
	end

	ix.skillcheck.effects[id] = data
end

--[[ Tirada ]]

-- Resultados posibles, de peor a mejor.
ix.skillcheck.TIERS = {"fumble", "failure", "success", "great", "exceptional", "critical"}

--- Hace la tirada de una prueba. Devuelve una tabla:
-- {roll, modifier, total, difficulty, margin, success, critical, fumble, tier, durationFactor}
function ix.skillcheck.Roll(character, skillID, difficulty)
	local sides = math.max(math.floor(ix.config.Get("skillCheckDice", 100)), 2)
	local roll = math.random(1, sides)
	local modifier = ix.skills and ix.skills.GetModifier(character, skillID) or 0

	return ix.skillcheck.Evaluate(roll, modifier, difficulty)
end

--- Calcula el resultado de una tirada ya hecha (separado de Roll para poder probarlo).
function ix.skillcheck.Evaluate(roll, modifier, difficulty)
	local total = roll + modifier
	local critMin = ix.config.Get("skillCheckCriticalMin", 96)
	local fumbleMax = ix.config.Get("skillCheckFumbleMax", 5)

	-- Crítico y pifia miran el dado natural (sin sumar la habilidad). 0 los desactiva.
	local critical = critMin > 0 and roll >= critMin
	local fumble = !critical and fumbleMax > 0 and roll <= fumbleMax
	local success = critical or (!fumble and total >= difficulty)
	local margin = total - difficulty

	local tier, factor

	if (critical) then
		tier, factor = "critical", ix.config.Get("skillCheckCriticalDuration", 10) / 100
	elseif (fumble) then
		tier = "fumble"
	elseif (!success) then
		tier = "failure"
	elseif (margin >= ix.config.Get("skillCheckExceptionalMargin", 40)) then
		tier, factor = "exceptional", ix.config.Get("skillCheckExceptionalDuration", 25) / 100
	elseif (margin >= ix.config.Get("skillCheckGreatMargin", 20)) then
		tier, factor = "great", ix.config.Get("skillCheckGreatDuration", 50) / 100
	else
		tier, factor = "success", 1
	end

	return {
		roll = roll,
		modifier = modifier,
		total = total,
		difficulty = difficulty,
		margin = margin,
		success = success,
		critical = critical,
		fumble = fumble,
		tier = tier,
		durationFactor = factor
	}
end

--- Duración final de la acción según el resultado (nunca negativa ni por debajo del mínimo configurado).
-- Devuelve 0 si la acción no tiene duración (las consecuencias se aplican al momento).
function ix.skillcheck.GetDuration(baseDuration, result)
	baseDuration = tonumber(baseDuration) or 0

	if (baseDuration <= 0 or !result.durationFactor) then
		return 0
	end

	local minimum = math.min(ix.config.Get("skillCheckMinDuration", 1), baseDuration)
	local duration = math.max(baseDuration * math.Clamp(result.durationFactor, 0, 1), minimum)

	-- La barra de Helix comprueba la mirada cada 0,1 s: se redondea a décimas.
	return math.max(math.Round(duration, 1), 0.1)
end

--[[ Validación ]]

local function Trim(value, maxLength)
	value = isstring(value) and string.Trim(value) or ""
	return string.sub(value, 1, maxLength or 256)
end

local function SanitizeRef(value)
	if (!istable(value)) then
		return {kind = "element"}
	end

	if (value.kind == "map") then
		local mapID = math.floor(tonumber(value.mapID) or -1)

		if (mapID > 0) then
			return {kind = "map", mapID = mapID, label = Trim(value.label, 96)}
		end
	elseif (value.kind == "interaction") then
		local id = math.floor(tonumber(value.id) or 0)

		if (id > 0) then
			return {kind = "interaction", id = id, label = Trim(value.label, 96)}
		end
	end

	return {kind = "element"}
end

ix.skillcheck.SanitizeRef = SanitizeRef

--- Valida el valor de un parámetro según su definición. Devuelve el valor limpio (o el de por defecto).
function ix.skillcheck.SanitizeParam(def, value)
	local kind = def.type

	if (kind == "text") then
		return Trim(value != nil and tostring(value) or def.default, def.maxLength or 256)
	elseif (kind == "number") then
		local number = tonumber(value) or def.default or 0
		number = math.Clamp(number, def.min or -math.huge, def.max or math.huge)

		return def.decimals and math.Round(number, def.decimals) or math.Round(number)
	elseif (kind == "bool") then
		if (value == nil) then
			return def.default == true
		end

		return value == true
	elseif (kind == "choice") then
		for _, option in ipairs(def.options) do
			if (option[1] == value) then
				return value
			end
		end

		return def.default or def.options[1][1]
	elseif (kind == "item") then
		value = Trim(value, 64)
		return ix.item.list[value] and value or ""
	elseif (kind == "sound") then
		value = Trim(value, 128):gsub("\\", "/")

		if (value:find("%.%.") or !(value:find("%.wav$") or value:find("%.mp3$") or value:find("%.ogg$"))) then
			return def.default or ""
		end

		return value
	elseif (kind == "model") then
		value = Trim(value, 128):gsub("\\", "/"):lower()

		if (value:find("%.%.") or !value:find("^models/.+%.mdl$")) then
			return def.default or ""
		end

		return value
	elseif (kind == "target") then
		return SanitizeRef(value)
	elseif (kind == "interaction") then
		return math.max(math.floor(tonumber(value) or 0), 0)
	end
end

--- Valida una lista de acciones (tipos registrados, parámetros limpios, como mucho MAX_ACTIONS).
function ix.skillcheck.SanitizeActions(list)
	local result = {}

	if (!istable(list)) then
		return result
	end

	for _, action in ipairs(list) do
		local definition = istable(action) and ix.skillcheck.actions[action.type]

		if (definition and #result < ix.skillcheck.MAX_ACTIONS) then
			local params = {}
			local input = istable(action.params) and action.params or {}

			for _, def in ipairs(definition.params) do
				params[def.key] = ix.skillcheck.SanitizeParam(def, input[def.key])
			end

			result[#result + 1] = {type = action.type, params = params}
		end
	end

	return result
end

--- Parámetros por defecto de una acción nueva.
function ix.skillcheck.DefaultParams(actionID)
	local definition = ix.skillcheck.actions[actionID]
	local params = {}

	for _, def in ipairs(definition and definition.params or {}) do
		params[def.key] = ix.skillcheck.SanitizeParam(def, def.default)
	end

	return params
end

--[[ Utilidades ]]

--- Nombre para mostrar de una habilidad (o el id si no existe).
function ix.skillcheck.GetSkillName(skillID)
	local skill = ix.skills and ix.skills.Get(skillID)

	if (!skill) then
		return tostring(skillID)
	end

	return CLIENT and L(skill.name) or skill.name
end

function ix.skillcheck.VectorToTable(vector)
	return {math.Round(vector.x, 2), math.Round(vector.y, 2), math.Round(vector.z, 2)}
end

function ix.skillcheck.AngleToTable(angle)
	return {math.Round(angle.p, 2), math.Round(angle.y, 2), math.Round(angle.r, 2)}
end

function ix.skillcheck.TableToVector(value)
	return istable(value) and Vector(tonumber(value[1]) or 0, tonumber(value[2]) or 0, tonumber(value[3]) or 0)
		or Vector(0, 0, 0)
end

function ix.skillcheck.TableToAngle(value)
	return istable(value) and Angle(tonumber(value[1]) or 0, tonumber(value[2]) or 0, tonumber(value[3]) or 0)
		or Angle(0, 0, 0)
end

-- Envío de tablas grandes por red: JSON comprimido con su longitud.
function ix.skillcheck.WriteTable(value)
	local data = util.Compress(util.TableToJSON(value or {}))

	net.WriteUInt(#data, 32)
	net.WriteData(data, #data)
end

function ix.skillcheck.ReadTable(maxBytes)
	local length = net.ReadUInt(32)

	if (length <= 0 or length > (maxBytes or 262144)) then
		return
	end

	local json = util.Decompress(net.ReadData(length), 1048576)

	return json and util.JSONToTable(json)
end

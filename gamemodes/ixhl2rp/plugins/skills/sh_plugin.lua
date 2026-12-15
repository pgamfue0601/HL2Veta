
local PLUGIN = PLUGIN

PLUGIN.name = "Attributes & Skills"
PLUGIN.author = "HL2Veta"
PLUGIN.description = "Atributos (Fuerza, Percepción, Agilidad, Inteligencia) elegibles al crear el personaje y habilidades que suben con experiencia, potenciadas por los atributos."
PLUGIN.schema = "Any"

-- Únicos atributos que existirán (se borran los de otros plugins, como Endurance/Stamina de Helix).
PLUGIN.attributes = {
	str = true,
	per = true,
	agi = true,
	int = true
}

--[[ Configuración ]]
ix.config.Add("attributeStartPoints", 8, "Puntos de atributo a repartir al crear un personaje.", nil, {
	data = {min = 0, max = 40},
	category = "skills"
})

ix.config.Add("skillMaxLevel", 50, "Nivel máximo de cada habilidad.", nil, {
	data = {min = 1, max = 200},
	category = "skills"
})

ix.config.Add("skillMaxTotal", 120, "Nivel máximo combinado de todas las habilidades de un personaje.", nil, {
	data = {min = 1, max = 2000},
	category = "skills"
})

ix.config.Add("skillXPBase", 100, "Experiencia necesaria para subir del nivel 0 al 1.", nil, {
	data = {min = 1, max = 10000},
	category = "skills"
})

ix.config.Add("skillXPScale", 0.04, "Cuánto aumenta la experiencia necesaria por cada nivel (0.04 = +4% por nivel).", nil, {
	data = {min = 0, max = 1, decimals = 3},
	category = "skills"
})

ix.config.Add("skillXPRate", 1, "Multiplicador global de experiencia.", nil, {
	data = {min = 0, max = 20, decimals = 2},
	category = "skills"
})

ix.config.Add("skillMajorBonus", 0.1, "Experiencia extra por cada punto del atributo principal de la habilidad (0.1 = +10%).", nil, {
	data = {min = 0, max = 1, decimals = 3},
	category = "skills"
})

ix.config.Add("skillMinorBonus", 0.05, "Experiencia extra por cada punto del atributo secundario de la habilidad (0.05 = +5%).", nil, {
	data = {min = 0, max = 1, decimals = 3},
	category = "skills"
})

ix.config.Add("skillSpeedXP", 1, "Experiencia de Velocidad por cada segundo esprintando.", nil, {
	data = {min = 0, max = 50, decimals = 2},
	category = "skills"
})

ix.config.Add("skillSpeedRun", 0.8, "Velocidad de carrera extra por nivel de Velocidad.", nil, {
	data = {min = 0, max = 10, decimals = 2},
	category = "skills"
})

ix.config.Add("skillSpeedStamina", 0.006, "Reducción del gasto de stamina por nivel de Velocidad (0.006 = -0.6% por nivel).", nil, {
	data = {min = 0, max = 0.02, decimals = 4},
	category = "skills"
})

ix.config.Add("skillGunXP", 2, "Experiencia de Armas de fuego por impacto a un jugador o NPC.", nil, {
	data = {min = 0, max = 50, decimals = 2},
	category = "skills"
})

ix.config.Add("skillGunDamage", 0.003, "Daño extra con armas de fuego por nivel (0.003 = +0.3% por nivel).", nil, {
	data = {min = 0, max = 0.05, decimals = 4},
	category = "skills"
})

ix.config.Add("skillMeleeXP", 3, "Experiencia de Melé por golpe a un jugador o NPC.", nil, {
	data = {min = 0, max = 50, decimals = 2},
	category = "skills"
})

ix.config.Add("skillMeleeDamage", 0.006, "Daño extra cuerpo a cuerpo por nivel (0.006 = +0.6% por nivel).", nil, {
	data = {min = 0, max = 0.05, decimals = 4},
	category = "skills"
})

ix.config.Add("skillMedicineXP", 10, "Experiencia de Medicina por usar un objeto médico.", nil, {
	data = {min = 0, max = 200, decimals = 2},
	category = "skills"
})

ix.config.Add("skillMedicineHeal", 0.3, "Vida extra curada por nivel de Medicina al usar un objeto médico.", nil, {
	data = {min = 0, max = 5, decimals = 2},
	category = "skills"
})

--[[ Idiomas ]]
ix.lang.AddTable("spanish", {
	skills = "Habilidades",

	attrStrength = "Fuerza",
	attrPerception = "Percepción",
	attrAgility = "Agilidad",
	attrIntelligence = "Inteligencia",
	attrStrengthShort = "FUE",
	attrPerceptionShort = "PER",
	attrAgilityShort = "AGI",
	attrIntelligenceShort = "INT",
	attrStrengthDesc = "Lo fuerte que eres. Potencia las armas de fuego, el combate cuerpo a cuerpo, la fabricación y la velocidad.",
	attrPerceptionDesc = "Lo atento que eres. Potencia la cocina, el contrabando y las armas de fuego.",
	attrAgilityDesc = "Lo ágil que eres. Potencia el contrabando, la velocidad, la medicina y el combate cuerpo a cuerpo.",
	attrIntelligenceDesc = "Lo listo que eres. Potencia la medicina, la fabricación y la cocina.",

	attrSelection = "Selección de atributos",
	attrPointsRemaining = "%d punto(s) restante(s)",
	attrMajorBoost = "Gran mejora a %s",
	attrMinorBoost = "Mejora menor a %s",
	attrNone = "nada",
	attrAnd = "y",
	attrPermanentNote = "Los atributos son permanentes y solo se pueden potenciar temporalmente con objetos.",
	attrInvalid = "Los atributos elegidos no son válidos.",
	attrTooManyPoints = "Has repartido más puntos de atributo de los permitidos.",

	skillCooking = "Cocina",
	skillCrafting = "Fabricación",
	skillGuns = "Armas de fuego",
	skillMedicine = "Medicina",
	skillMelee = "Melé",
	skillSmuggling = "Contrabando",
	skillSpeed = "Velocidad",
	skillCookingDesc = "Preparar comida y bebida de mejor calidad.",
	skillCraftingDesc = "Fabricar y reparar objetos.",
	skillGunsDesc = "Manejo de armas de fuego. Sube al herir con balas y aumenta ligeramente su daño.",
	skillMedicineDesc = "Primeros auxilios y tratamientos. Sube al usar objetos médicos y aumenta la vida que curan.",
	skillMeleeDesc = "Combate cuerpo a cuerpo. Sube al golpear con puños o armas blancas y aumenta su daño.",
	skillSmugglingDesc = "Mover y esconder mercancía ilegal.",
	skillSpeedDesc = "Forma física. Sube al esprintar, aumenta la velocidad de carrera y reduce el gasto de stamina.",

	skillsOf = "Habilidades de %s",
	skillsCapReminder = "Recuerda que el nivel máximo combinado para un personaje es %d.",
	skillsTotal = "Niveles de habilidad: %d/%d",
	skillLevels = "Niveles de Habilidad: %d/%d",
	skillMajorWith = "Esta habilidad incrementa mayormente con %s",
	skillMinorWith = "Esta habilidad incrementa levemente con %s",
	skillAutoLevel = "Auto-Nivelación",
	skillLevelUpButton = "¡SUBIR NIVEL!",
	skillMaxed = "MÁXIMO",
	skillTooltip = "%s\n\nModificador de tirada: +%d\nMultiplicador de experiencia: x%.2f",

	skillLevelUp = "Tu habilidad de %s ha subido al nivel %d.",
	skillAtMax = "Esa habilidad ya está al nivel máximo.",
	skillTotalCap = "Has alcanzado el nivel máximo combinado de habilidades.",
	skillNotReady = "Aún no tienes experiencia suficiente para subir esa habilidad.",
	skillRequired = "Necesitas %s a nivel %d para hacer eso.",
	skillNotFound = "No existe ninguna habilidad llamada '%s'.",
	attributeNotFound = "No existe ningún atributo llamado '%s'.",
	skillRollFormat = "%s tira %s: %d + %d = %d",
	diceRollFormat = "%s tira un d%d: %d",
	diceInvalid = "Solo puedes tirar un d20 o un d100.",
	skillSet = "Has puesto %s de %s a nivel %d.",
	skillReset = "Has reiniciado las habilidades de %s.",

	cmdSkillRoll = "Tira un d20 sumando el modificador de una habilidad.",
	cmdAttributeRoll = "Tira un d20 sumando el modificador de un atributo.",
	cmdDiceRoll = "Tira un dado genérico: d20 (por defecto) o d100.",
	cmdCharSetSkill = "Fija el nivel de una habilidad de un personaje.",
	cmdCharResetSkills = "Reinicia todas las habilidades de un personaje."
})

ix.lang.AddTable("english", {
	attrStrength = "Strength",
	attrPerception = "Perception",
	attrAgility = "Agility",
	attrIntelligence = "Intelligence",
	attrStrengthShort = "STR",
	attrPerceptionShort = "PER",
	attrAgilityShort = "AGI",
	attrIntelligenceShort = "INT",
	attrStrengthDesc = "How strong you are. Boosts guns, melee, crafting and speed.",
	attrPerceptionDesc = "How observant you are. Boosts cooking, smuggling and guns.",
	attrAgilityDesc = "How agile you are. Boosts smuggling, speed, medicine and melee.",
	attrIntelligenceDesc = "How smart you are. Boosts medicine, crafting and cooking.",

	attrSelection = "Attribute selection",
	attrPointsRemaining = "%d point(s) remaining",
	attrMajorBoost = "Major boost to %s",
	attrMinorBoost = "Minor boost to %s",
	attrNone = "nothing",
	attrAnd = "&",
	attrPermanentNote = "Attributes stay permanent and can only be temporarily buffed with items.",
	attrInvalid = "The chosen attributes are not valid.",
	attrTooManyPoints = "You have spent more attribute points than allowed.",

	skillCooking = "Cooking",
	skillCrafting = "Crafting",
	skillGuns = "Guns",
	skillMedicine = "Medicine",
	skillMelee = "Melee",
	skillSmuggling = "Smuggling",
	skillSpeed = "Speed",
	skillCookingDesc = "Preparing better food and drinks.",
	skillCraftingDesc = "Crafting and repairing items.",
	skillGunsDesc = "Firearm handling. Rises when you hit with bullets and slightly increases their damage.",
	skillMedicineDesc = "First aid and treatment. Rises when using medical items and increases how much they heal.",
	skillMeleeDesc = "Close combat. Rises when hitting with fists or melee weapons and increases their damage.",
	skillSmugglingDesc = "Moving and hiding illegal goods.",
	skillSpeedDesc = "Fitness. Rises when sprinting, increases run speed and reduces stamina drain.",

	skillsOf = "%s's skills",
	skillsCapReminder = "Remember that the maximum combined level for a character is %d.",
	skillsTotal = "Skill levels: %d/%d",
	skillLevels = "Skill Levels: %d/%d",
	skillMajorWith = "This skill increases mostly with %s",
	skillMinorWith = "This skill increases slightly with %s",
	skillAutoLevel = "Auto-Leveling",
	skillLevelUpButton = "LEVEL UP!",
	skillMaxed = "MAX",
	skillTooltip = "%s\n\nRoll modifier: +%d\nExperience multiplier: x%.2f",

	skillLevelUp = "Your %s skill has risen to level %d.",
	skillAtMax = "That skill is already at the maximum level.",
	skillTotalCap = "You have reached the maximum combined skill level.",
	skillNotReady = "You don't have enough experience to level up that skill yet.",
	skillRequired = "You need %s at level %d to do that.",
	skillNotFound = "There is no skill called '%s'.",
	attributeNotFound = "There is no attribute called '%s'.",
	skillRollFormat = "%s rolls %s: %d + %d = %d",
	diceRollFormat = "%s rolls a d%d: %d",
	diceInvalid = "You can only roll a d20 or a d100.",
	skillSet = "You have set %s's %s to level %d.",
	skillReset = "You have reset %s's skills.",

	cmdSkillRoll = "Rolls a d20 plus a skill modifier.",
	cmdAttributeRoll = "Rolls a d20 plus an attribute modifier.",
	cmdDiceRoll = "Rolls a generic die: d20 (default) or d100.",
	cmdCharSetSkill = "Sets the level of a character's skill.",
	cmdCharResetSkills = "Resets all of a character's skills."
})

ix.skills.LoadFromDir(PLUGIN.folder .. "/skills")

-- Une nombres traducidos: "A", "A y B", "A, B y C"
function ix.skills.JoinNames(list, client)
	local names = {}

	for i, v in ipairs(list) do
		names[i] = CLIENT and L(v.name) or L(v.name, client)
	end

	if (#names == 0) then
		return CLIENT and L("attrNone") or L("attrNone", client)
	elseif (#names == 1) then
		return names[1]
	end

	local last = table.remove(names)

	return table.concat(names, ", ") .. " " .. (CLIENT and L("attrAnd") or L("attrAnd", client)) .. " " .. last
end

function PLUGIN:InitializedPlugins()
	-- Solo existen nuestros cuatro atributos.
	for key in pairs(ix.attributes.list) do
		if (!self.attributes[key]) then
			ix.attributes.list[key] = nil
		end
	end

	-- Los atributos son permanentes: el plugin "strength" de Helix sube la fuerza al dar puñetazos.
	-- Le quitamos ese entrenamiento, pero mantiene el daño extra de puñetazo según la Fuerza.
	local strength = ix.plugin.list["strength"]

	if (strength and HOOKS_CACHE["PlayerThrowPunch"]) then
		HOOKS_CACHE["PlayerThrowPunch"][strength] = nil
	end
end

function PLUGIN:GetDefaultAttributePoints(client, payload)
	return ix.config.Get("attributeStartPoints", 8)
end

-- Validación de atributos al crear el personaje (la original de Helix permitía valores negativos).
do
	local attributesVar = ix.char.vars["attributes"]

	if (attributesVar) then
		attributesVar.OnValidate = function(self, value, payload, client)
			if (value == nil) then
				return
			end

			if (!istable(value)) then
				return false, "attrInvalid"
			end

			local points = hook.Run("GetDefaultAttributePoints", client, payload) or 10
			local spent = 0
			local result = {}

			for key, amount in pairs(value) do
				local attribute = ix.attributes.list[key]

				if (!attribute or !isnumber(amount) or amount < 0 or amount != math.floor(amount)
					or amount > (attribute.maxValue or ix.config.Get("maxAttributes", 100))
					or (attribute.noStartBonus and amount > 0)) then
					return false, "attrInvalid"
				end

				spent = spent + amount
				result[key] = amount > 0 and amount or nil
			end

			if (spent > points) then
				return false, "attrTooManyPoints"
			end

			return result
		end

		if (CLIENT) then
			attributesVar.OnDisplay = function(self, container, payload)
				local maximum = hook.Run("GetDefaultAttributePoints", LocalPlayer(), payload) or 10

				if (maximum < 1) then
					return
				end

				local panel = container:Add("ixAttributeSelector")
				panel:Dock(TOP)
				panel:Setup(payload, maximum)

				return panel
			end
		end
	end
end

-- Velocidad reduce el gasto de stamina (se calcula igual en cliente y servidor).
function PLUGIN:AdjustStaminaOffset(client, offset)
	if (offset >= 0) then
		return
	end

	local character = client:GetCharacter()
	local reduction = character and character:GetSkill("speed") * ix.config.Get("skillSpeedStamina", 0.006) or 0

	if (reduction > 0) then
		return offset * math.max(1 - reduction, 0)
	end
end

--[[ Tiradas ]]
ix.chat.Register("skillroll", {
	format = "** %s",
	color = Color(155, 111, 176),
	CanHear = ix.config.Get("chatRange", 280),
	deadCanChat = true,
	OnChatAdd = function(self, speaker, text, bAnonymous, data)
		data = data or {}

		-- tirada genérica (sin modificador)
		if (data.dice) then
			chat.AddText(self.color, "** " .. L("diceRollFormat",
				IsValid(speaker) and speaker:Name() or "?", tonumber(data.dice) or 20, tonumber(text) or 0
			))

			return
		end

		chat.AddText(self.color, "** " .. L("skillRollFormat",
			IsValid(speaker) and speaker:Name() or "?", L(data.name or "?"),
			tonumber(data.roll) or 0, tonumber(data.mod) or 0, tonumber(text) or 0
		))
	end
})

ix.command.Add("DiceRoll", {
	description = "@cmdDiceRoll",
	arguments = bit.bor(ix.type.number, ix.type.optional),
	OnRun = function(self, client, sides)
		sides = sides or 20

		if (sides != 20 and sides != 100) then
			return "@diceInvalid"
		end

		ix.chat.Send(client, "skillroll", tostring(math.random(1, sides)), nil, nil, {
			dice = sides
		})
	end
})

ix.command.Add("SkillRoll", {
	description = "@cmdSkillRoll",
	arguments = ix.type.text,
	OnRun = function(self, client, text)
		local character = client:GetCharacter()
		local id, skill = ix.skills.Find(text)

		if (!id) then
			return "@skillNotFound", text
		end

		local _, total, roll, modifier = ix.skills.Check(character, id)

		ix.chat.Send(client, "skillroll", tostring(total), nil, nil, {
			name = skill.name,
			roll = roll,
			mod = modifier
		})
	end
})

ix.command.Add("AttributeRoll", {
	description = "@cmdAttributeRoll",
	arguments = ix.type.text,
	OnRun = function(self, client, text)
		local character = client:GetCharacter()
		local key, attribute = ix.skills.FindAttribute(text)

		if (!key) then
			return "@attributeNotFound", text
		end

		local roll = math.random(1, 20)
		local modifier = ix.skills.GetAttributeModifier(character, key)

		ix.chat.Send(client, "skillroll", tostring(roll + modifier), nil, nil, {
			name = attribute.name,
			roll = roll,
			mod = modifier
		})
	end
})

ix.command.Add("CharSetSkill", {
	description = "@cmdCharSetSkill",
	privilege = "Manage Character Skills",
	adminOnly = true,
	arguments = {
		ix.type.character,
		ix.type.string,
		ix.type.number
	},
	OnRun = function(self, client, target, skillName, level)
		local id, skill = ix.skills.Find(skillName)

		if (!id) then
			return "@skillNotFound", skillName
		end

		level = ix.skills.SetLevel(target, id, level)

		client:Notify(L("skillSet", client, target:GetName(), L(skill.name, client), level))
	end
})

ix.command.Add("CharResetSkills", {
	description = "@cmdCharResetSkills",
	privilege = "Manage Character Skills",
	adminOnly = true,
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		ix.skills.Reset(target)

		client:Notify(L("skillReset", client, target:GetName()))
	end
})

ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")

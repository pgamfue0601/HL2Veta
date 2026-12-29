
local PLUGIN = PLUGIN

PLUGIN.name = "Hambre y sed"
PLUGIN.description = "Hambre y sed que bajan con el tiempo, se recuperan comiendo y bebiendo y se muestran en el HUD."
PLUGIN.author = "HL2Veta"

--[[
	Cada personaje guarda "hunger" y "thirst" en sus datos (0 = vacío, 100 = saciado). Solo se envían a su dueño.

	Los alimentos (base items/base/sh_food.lua del schema) indican cuánto recuperan por porción:
		ITEM.hunger = 20
		ITEM.thirst = 30
	Se pueden poner valores negativos (p. ej. algo muy salado que da sed).

	Las facciones con FACTION.noHunger = true no tienen hambre ni sed (ni barras).
]]

PLUGIN.maxValue = 100

ix.config.Add("hungerDuration", 240, "Minutos de juego que tarda el hambre en pasar de saciado a vacío.", nil, {
	data = {min = 10, max = 1440},
	category = "Hambre y sed"
})

ix.config.Add("thirstDuration", 180, "Minutos de juego que tarda la sed en pasar de saciado a vacío.", nil, {
	data = {min = 10, max = 1440},
	category = "Hambre y sed"
})

-- Si se cambia el intervalo, el temporizador del servidor se rehace con el nuevo.
ix.config.Add("hungerTickRate", 30, "Cada cuántos segundos se actualizan el hambre y la sed.", function()
	if (SERVER and PLUGIN.RestartNeedsTimer) then
		PLUGIN:RestartNeedsTimer()
	end
end, {
	data = {min = 5, max = 300},
	category = "Hambre y sed"
})

ix.config.Add("hungerStarveDamage", 1, "Vida que se pierde en cada actualización con el hambre o la sed a 0 (0 = nada).", nil, {
	data = {min = 0, max = 25},
	category = "Hambre y sed"
})

ix.config.Add("hungerStarveCanKill", false, "Si el hambre o la sed a 0 pueden llegar a matar (si no, se queda en 1 de vida).", nil, {
	category = "Hambre y sed"
})

ix.lang.AddTable("spanish", {
	hungerLow = "Empiezas a tener hambre.",
	hungerVeryLow = "Estás hambriento.",
	hungerEmpty = "Te mueres de hambre.",
	thirstLow = "Empiezas a tener sed.",
	thirstVeryLow = "Estás sediento.",
	thirstEmpty = "Te mueres de sed.",
	hungerSet = "Has puesto el hambre de %s a %d.",
	thirstSet = "Has puesto la sed de %s a %d.",
	cmdCharSetHunger = "Cambia el hambre de un personaje (0 = vacío, 100 = saciado).",
	cmdCharSetThirst = "Cambia la sed de un personaje (0 = vacío, 100 = saciado)."
})

ix.lang.AddTable("english", {
	hungerLow = "You are getting hungry.",
	hungerVeryLow = "You are starving.",
	hungerEmpty = "You are dying of hunger.",
	thirstLow = "You are getting thirsty.",
	thirstVeryLow = "You are parched.",
	thirstEmpty = "You are dying of thirst.",
	hungerSet = "You set %s's hunger to %d.",
	thirstSet = "You set %s's thirst to %d.",
	cmdCharSetHunger = "Sets a character's hunger (0 = empty, 100 = full).",
	cmdCharSetThirst = "Sets a character's thirst (0 = empty, 100 = full)."
})

-- Si el personaje del jugador no tiene hambre ni sed (sin personaje o facción con noHunger).
function PLUGIN:IsExempt(client)
	local character = IsValid(client) and client:GetCharacter()

	if (!character) then
		return true
	end

	local faction = ix.faction.indices[character:GetFaction()]

	return faction != nil and faction.noHunger == true
end

local CHAR = ix.meta.character

function CHAR:GetHunger()
	return self:GetData("hunger", PLUGIN.maxValue)
end

function CHAR:GetThirst()
	return self:GetData("thirst", PLUGIN.maxValue)
end

ix.command.Add("CharSetHunger", {
	description = "@cmdCharSetHunger",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.number},
	OnRun = function(self, client, target, value)
		value = PLUGIN:SetNeed(target, "hunger", value)
		return "@hungerSet", target:GetName(), value
	end
})

ix.command.Add("CharSetThirst", {
	description = "@cmdCharSetThirst",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.number},
	OnRun = function(self, client, target, value)
		value = PLUGIN:SetNeed(target, "thirst", value)
		return "@thirstSet", target:GetName(), value
	end
})

ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")

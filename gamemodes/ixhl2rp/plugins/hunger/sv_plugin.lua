
local PLUGIN = PLUGIN

-- Avisos al bajar de estos valores (de mayor a menor).
local WARNINGS = {
	hunger = {{25, "hungerLow"}, {10, "hungerVeryLow"}, {0, "hungerEmpty"}},
	thirst = {{25, "thirstLow"}, {10, "thirstVeryLow"}, {0, "thirstEmpty"}}
}

-- Cambia "hunger" o "thirst" del personaje (limitado a 0-100) y avisa al dueño si baja de un umbral.
-- Devuelve el valor final.
function PLUGIN:SetNeed(character, key, value)
	local old = character:GetData(key, self.maxValue)
	value = math.Clamp(math.Round(value, 2), 0, self.maxValue)

	character:SetData(key, value)

	local client = character:GetPlayer()

	if (IsValid(client) and value < old) then
		for _, warning in ipairs(WARNINGS[key]) do
			if (old > warning[1] and value <= warning[1]) then
				client:NotifyLocalized(warning[2])
			end
		end
	end

	return value
end

function PLUGIN:AddNeed(character, key, amount)
	return self:SetNeed(character, key, character:GetData(key, self.maxValue) + amount)
end

local function Starve(client)
	local damage = ix.config.Get("hungerStarveDamage", 1)

	if (damage <= 0) then
		return
	end

	if (ix.config.Get("hungerStarveCanKill", false)) then
		client:TakeDamage(damage, client, client)
	elseif (client:Health() > 1) then
		client:SetHealth(math.max(client:Health() - damage, 1))
	end
end

function PLUGIN:UpdateNeeds()
	local rate = ix.config.Get("hungerTickRate", 30)
	local hungerLoss = self.maxValue / (ix.config.Get("hungerDuration", 240) * 60) * rate
	local thirstLoss = self.maxValue / (ix.config.Get("thirstDuration", 180) * 60) * rate

	for _, client in ipairs(player.GetAll()) do
		local character = client:GetCharacter()

		-- No baja si está muerto, en noclip (observando) o su facción no tiene hambre ni sed.
		if (!character or !client:Alive() or client:GetMoveType() == MOVETYPE_NOCLIP or self:IsExempt(client)) then
			continue
		end

		local hunger = self:AddNeed(character, "hunger", -hungerLoss)
		local thirst = self:AddNeed(character, "thirst", -thirstLoss)

		if (hunger <= 0 or thirst <= 0) then
			Starve(client)
		end
	end
end

function PLUGIN:RestartNeedsTimer()
	timer.Create("ixHungerTick", ix.config.Get("hungerTickRate", 30), 0, function()
		PLUGIN:UpdateNeeds()
	end)
end

PLUGIN:RestartNeedsTimer()

-- Comida y bebida (base items/base/sh_food.lua): ITEM.hunger e ITEM.thirst por porción.
function PLUGIN:PlayerConsumeFood(client, item)
	local character = client:GetCharacter()

	if (!character or self:IsExempt(client)) then
		return
	end

	if (isnumber(item.hunger) and item.hunger != 0) then
		self:AddNeed(character, "hunger", item.hunger)
	end

	if (isnumber(item.thirst) and item.thirst != 0) then
		self:AddNeed(character, "thirst", item.thirst)
	end
end

-- Si ha muerto de hambre o sed, reaparece con algo de margen para no volver a morir enseguida.
function PLUGIN:PlayerSpawn(client)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	for _, key in ipairs({"hunger", "thirst"}) do
		if (character:GetData(key, self.maxValue) <= 0) then
			character:SetData(key, 25)
		end
	end
end

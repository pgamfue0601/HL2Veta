
local PLUGIN = PLUGIN

util.AddNetworkString("ixSkillsAuto")
util.AddNetworkString("ixSkillsLevelUp")

local function IsRateLimited(client)
	local now = CurTime()

	if ((client.ixSkillsNextNet or 0) > now) then
		return true
	end

	client.ixSkillsNextNet = now + 0.25
end

net.Receive("ixSkillsAuto", function(_, client)
	if (IsRateLimited(client)) then
		return
	end

	local id = net.ReadString()
	local bAuto = net.ReadBool()
	local character = client:GetCharacter()

	if (character and ix.skills.list[id]) then
		ix.skills.SetAuto(character, id, bAuto)
	end
end)

net.Receive("ixSkillsLevelUp", function(_, client)
	if (IsRateLimited(client)) then
		return
	end

	local id = net.ReadString()
	local character = client:GetCharacter()

	if (!character or !ix.skills.list[id]) then
		return
	end

	local bSuccess, reason = ix.skills.LevelUp(character, id)

	if (!bSuccess and reason) then
		client:NotifyLocalized(reason)
	end
end)

-- Efectos pasivos (velocidad de carrera, etc.) al aparecer.
function PLUGIN:PostPlayerLoadout(client)
	ix.skills.Setup(client)
end

-- Los atributos dan niveles de habilidad: si cambian (objetos que potencian, comandos de admin)
-- se vuelven a aplicar los efectos pasivos como la velocidad de carrera.
local function RefreshSkills(client)
	timer.Simple(0, function()
		if (IsValid(client) and client:GetCharacter()) then
			ix.skills.Setup(client)
		end
	end)
end

function PLUGIN:CharacterAttributeBoosted(client, character, attribID, boostID, amount)
	if (IsValid(client)) then
		RefreshSkills(client)
	end
end

function PLUGIN:CharacterAttributeUpdated(client, character, key, value)
	if (IsValid(client)) then
		RefreshSkills(client)
	end
end

-- Helix no guarda los atributos al insertar el personaje; los guardamos nada más crearlo.
function PLUGIN:OnCharacterCreated(client, character)
	character:Save()
end

--[[ Velocidad: experiencia al esprintar ]]
timer.Create("ixSkillsSprint", 1, 0, function()
	local xp = ix.config.Get("skillSpeedXP", 1)

	if (xp <= 0) then
		return
	end

	local walkSpeed = ix.config.Get("walkSpeed", 130)
	local minSpeed = (walkSpeed + 10) * (walkSpeed + 10)

	for _, client in ipairs(player.GetAll()) do
		local character = client:GetCharacter()

		if (character and client:Alive() and client:GetMoveType() == MOVETYPE_WALK and client:OnGround()
			and client:KeyDown(IN_SPEED) and client:GetVelocity():Length2DSqr() >= minSpeed) then
			client.ixSkillsSprint = (client.ixSkillsSprint or 0) + xp

			-- se acumula y se envía cada 5 segundos de carrera para no saturar la red
			if (client.ixSkillsSprint >= xp * 5) then
				ix.skills.AddXP(character, "speed", client.ixSkillsSprint)
				client.ixSkillsSprint = 0
			end
		end
	end
end)

--[[ Armas de fuego y Melé: experiencia y daño extra ]]
local function IsLivingTarget(entity)
	return (entity:IsPlayer() and entity:Alive()) or entity:IsNPC() or entity:IsNextBot()
end

function PLUGIN:EntityTakeDamage(target, damageInfo)
	local attacker = damageInfo:GetAttacker()

	if (!IsValid(attacker) or !attacker:IsPlayer() or attacker == target or !IsLivingTarget(target)) then
		return
	end

	local character = attacker:GetCharacter()

	if (!character) then
		return
	end

	local inflictor = damageInfo:GetInflictor()
	local skill

	if (damageInfo:IsBulletDamage() or damageInfo:IsDamageType(DMG_BUCKSHOT)) then
		skill = "guns"
	elseif (damageInfo:IsDamageType(DMG_CLUB) or damageInfo:IsDamageType(DMG_SLASH)
		or (IsValid(inflictor) and inflictor:GetClass() == "ix_hands")) then
		skill = "melee"
	end

	if (!skill or !ix.skills.list[skill]) then
		return
	end

	local level = character:GetSkill(skill)
	local bonus = ix.config.Get(skill == "guns" and "skillGunDamage" or "skillMeleeDamage", 0)

	if (level > 0 and bonus > 0) then
		damageInfo:ScaleDamage(1 + level * bonus)
	end

	-- medio segundo de espera entre ganancias para que las escopetas o las ráfagas no regalen experiencia
	attacker.ixSkillsCooldown = attacker.ixSkillsCooldown or {}

	if ((attacker.ixSkillsCooldown[skill] or 0) <= CurTime()) then
		attacker.ixSkillsCooldown[skill] = CurTime() + 0.5

		ix.skills.AddXP(character, skill, ix.config.Get(skill == "guns" and "skillGunXP" or "skillMeleeXP", 2))
	end
end

--[[ Objetos: medicina, ITEM.skillXP e ITEM.skillRequirements ]]
local ignoredActions = {
	drop = true,
	take = true,
	combine = true,
	inspect = true,
	view = true
}

local function IsMedical(item)
	return item.isMedical or (isstring(item.category) and item.category:lower() == "medical")
end

function PLUGIN:CanPlayerInteractItem(client, action, item, data)
	if (!istable(item) or !istable(item.skillRequirements) or ignoredActions[tostring(action):lower()]) then
		return
	end

	local character = client:GetCharacter()

	if (!character) then
		return
	end

	for id, level in pairs(item.skillRequirements) do
		local skill = ix.skills.list[id]

		if (skill and character:GetSkill(id) < level) then
			client:Notify(L("skillRequired", client, L(skill.name, client), level))
			return false
		end
	end
end

function PLUGIN:PlayerInteractItem(client, action, item)
	if (!istable(item) or ignoredActions[tostring(action):lower()]) then
		return
	end

	local character = client:GetCharacter()

	if (!character) then
		return
	end

	if (istable(item.skillXP)) then
		for id, amount in pairs(item.skillXP) do
			ix.skills.AddXP(character, id, amount)
		end
	end

	if (IsMedical(item)) then
		if (!istable(item.skillXP) or item.skillXP.medicine == nil) then
			ix.skills.AddXP(character, "medicine", ix.config.Get("skillMedicineXP", 10))
		end

		local bonus = math.floor(character:GetSkill("medicine") * ix.config.Get("skillMedicineHeal", 0.3))

		if (bonus > 0) then
			-- este hook se ejecuta antes que el OnRun del objeto: sumamos la curación extra justo después
			timer.Simple(0, function()
				if (IsValid(client) and client:Alive()) then
					client:SetHealth(math.min(client:Health() + bonus, client:GetMaxHealth()))
				end
			end)
		end
	end
end


FACTION.name = "Cuerpo de Protección Civil"
FACTION.description = "Una unidad metropolicial bajo al mando de la Unión Universal."
FACTION.color = Color(50, 100, 150)
-- FACTION.pay = 10
FACTION.weapons = {"ix_stunstick"}
FACTION.isDefault = true
FACTION.isGloballyRecognized = true
FACTION.runSounds = {[0] = "NPC_MetroPolice.RunFootstepLeft", [1] = "NPC_MetroPolice.RunFootstepRight"}

-- Skin que llevan todos los modelos de Protección Civil. Helix la guarda en el personaje al crearlo
-- (formato de modelo {ruta, skin, bodygroups}) y la vuelve a aplicar cada vez que se carga.
local METROPOLICE_SKIN = 5

FACTION.models = {}

for _, model in ipairs({
	"models/npc/normal/hl2_femalecp1.mdl",
	"models/npc/normal/hl2_femalecp2.mdl",
	"models/npc/normal/hl2_femalecp3.mdl",
	"models/npc/normal/hl2_femalecp4.mdl",
	"models/npc/normal/hl2_femalecp6.mdl",
	"models/npc/normal/hl2_malecp1.mdl",
	"models/npc/normal/hl2_malecp2.mdl",
	"models/npc/normal/hl2_malecp3.mdl",
	"models/npc/normal/hl2_malecp4.mdl",
	"models/npc/normal/hl2_malecp5.mdl",
	"models/npc/normal/hl2_malecp6.mdl",
	"models/npc/normal/hl2_malecp7.mdl",
	"models/npc/normal/hl2_malecp8.mdl",
	"models/npc/normal/hl2_malecp9.mdl",
	"models/npc/normal/hl2_malecp10.mdl",
	"models/npc/normal/hl2_malecp11.mdl",
	"models/npc/normal/hl2_malecp12.mdl",
	"models/npc/normal/hl2_malecp13.mdl",
	"models/npc/normal/hl2_malecp14.mdl",
	"models/npc/normal/hl2_malecp15.mdl",
	"models/npc/normal/hl2_malecp16.mdl",
}) do
	FACTION.models[#FACTION.models + 1] = {model, METROPOLICE_SKIN, ""}
end

function FACTION:OnCharacterCreated(client, character)
	local inventory = character:GetInventory()

	inventory:Add("pistol", 1)
	inventory:Add("pistolammo", 2)
	inventory:Add("maskcp", 1)
	inventory:Add("maskneck_support", 1)
end

function FACTION:GetDefaultName(client)
	return "MPF-RCT." .. Schema:ZeroNumber(math.random(1, 99999), 5), true
end

-- function FACTION:OnTransferred(character)
-- 	character:SetName(self:GetDefaultName())
-- 	character:SetModel(self.models[1])
-- end

-- function FACTION:OnNameChanged(client, oldValue, value)
-- 	local character = client:GetCharacter()

-- 	if (!Schema:IsCombineRank(oldValue, "RCT") and Schema:IsCombineRank(value, "RCT")) then
-- 		character:JoinClass(CLASS_MPR)
-- 	elseif (!Schema:IsCombineRank(oldValue, "OfC") and Schema:IsCombineRank(value, "OfC")) then
-- 		character:SetModel("models/policetrench.mdl")
-- 	elseif (!Schema:IsCombineRank(oldValue, "EpU") and Schema:IsCombineRank(value, "EpU")) then
-- 		character:JoinClass(CLASS_EMP)

-- 		character:SetModel("models/leet_police2.mdl")
-- 	elseif (!Schema:IsCombineRank(oldValue, "DvL") and Schema:IsCombineRank(value, "DvL")) then
-- 		character:SetModel("models/eliteshockcp.mdl")
-- 	elseif (!Schema:IsCombineRank(oldValue, "SeC") and Schema:IsCombineRank(value, "SeC")) then
-- 		character:SetModel("models/sect_police2.mdl")
-- 	elseif (!Schema:IsCombineRank(oldValue, "SCN") and Schema:IsCombineRank(value, "SCN")
-- 	or !Schema:IsCombineRank(oldValue, "SHIELD") and Schema:IsCombineRank(value, "SHIELD")) then
-- 		character:JoinClass(CLASS_MPS)
-- 	end

-- 	if (!Schema:IsCombineRank(oldValue, "GHOST") and Schema:IsCombineRank(value, "GHOST")) then
-- 		character:SetModel("models/eliteghostcp.mdl")
-- 	end
-- end

FACTION_MPF = FACTION.index

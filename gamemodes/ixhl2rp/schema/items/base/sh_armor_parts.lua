
--[[
	Base para piezas de equipo que activan un bodygroup del modelo del personaje (máscara, cuello, chaleco...).
	A diferencia de la base "outfit" de Helix, solo toca su propio bodygroup, así que se pueden llevar
	varias piezas a la vez sin que al quitarse una se reinicien las demás.

	Las piezas van en items/armor_parts/ o en subcarpetas (items/armor_parts/metrocop/sh_x.lua).

	ITEM.bodygroup = "Neck"               -- nombre del bodygroup en el modelo
	ITEM.bodygroupValue = 1               -- (opcional) valor al equiparla, por defecto 1
	ITEM.armorSlot = "neck"               -- (opcional) hueco; dos piezas del mismo hueco no se llevan a la vez
	ITEM.factionModels = {"metropolice"}  -- (opcional) solo los modelos de estas facciones (nombre del archivo de la facción)
	ITEM.models = {"models/x.mdl"}        -- (opcional) lista de modelos permitidos además de los de las facciones
	ITEM.requiresEquipped = {"maskneck_support"} -- (opcional) piezas que deben estar equipadas para poner o quitar
	                                             -- esta; mientras esta esté puesta, esas no se pueden quitar
]]

ITEM.name = "Armor Part"
ITEM.description = "Una pieza de equipo que se coloca sobre el uniforme."
ITEM.category = "Clothing"
ITEM.model = "models/props_junk/cardboard_box004a.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.bodygroupValue = 1

ix.lang.AddTable("spanish", {
	armorPartIncompatible = "Esta pieza no es compatible con el modelo de tu personaje.",
	armorPartSlotUsed = "Ya llevas equipada una pieza en ese lugar.",
	armorPartRequires = "Necesitas tener equipado: %s.",
	armorPartDependent = "No puedes quitártelo mientras lleves equipado: %s."
})

ix.lang.AddTable("english", {
	armorPartIncompatible = "This piece is not compatible with your character's model.",
	armorPartSlotUsed = "You are already wearing a piece in that slot.",
	armorPartRequires = "You need to have equipped: %s.",
	armorPartDependent = "You can't take it off while wearing: %s."
})

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		if (item:GetData("equip")) then
			surface.SetDrawColor(110, 255, 110, 100)
			surface.DrawRect(w - 14, h - 14, 8, 8)
		end
	end
end

function ITEM:GetArmorSlot()
	return string.lower(self.armorSlot or self.bodygroup or self.uniqueID)
end

function ITEM:IsModelAllowed(model)
	if (!self.factionModels and !self.models) then
		return true
	end

	model = string.lower(model or "")

	for _, v in ipairs(self.models or {}) do
		if (string.lower(v) == model) then
			return true
		end
	end

	for _, factionID in ipairs(self.factionModels or {}) do
		local faction = ix.faction.teams[factionID]

		for _, v in ipairs(faction and faction.models or {}) do
			local path = istable(v) and v[1] or v

			if (isstring(path) and string.lower(path) == model) then
				return true
			end
		end
	end

	return false
end

function ITEM:GetBodygroupIndex(client)
	return self.bodygroup and client:FindBodygroupByName(self.bodygroup) or -1
end

-- El modelo tiene que estar permitido y tener el bodygroup (p. ej. las policías no tienen "Neck").
function ITEM:CanWear(client)
	if (!self:IsModelAllowed(client:GetModel()) or self:GetBodygroupIndex(client) < 0) then
		return false, "armorPartIncompatible"
	end

	return true
end

-- Piezas de esta base que el personaje lleva equipadas.
local function GetEquippedParts(client)
	local character = IsValid(client) and client:GetCharacter()
	local inventory = character and character:GetInventory()
	local parts = {}

	for _, v in pairs(inventory and inventory:GetItems() or {}) do
		if (v.GetArmorSlot and v:GetData("equip")) then
			parts[#parts + 1] = v
		end
	end

	return parts
end

local function GetItemName(uniqueID)
	local itemTable = ix.item.list[uniqueID]
	return itemTable and itemTable.name or uniqueID
end

-- Devuelve el nombre de la primera pieza requerida (ITEM.requiresEquipped) que no está equipada.
function ITEM:GetMissingRequirement(client)
	if (!self.requiresEquipped) then
		return
	end

	local equipped = {}

	for _, v in ipairs(GetEquippedParts(client)) do
		equipped[v.uniqueID] = true
	end

	for _, uniqueID in ipairs(self.requiresEquipped) do
		if (!equipped[uniqueID]) then
			return GetItemName(uniqueID)
		end
	end
end

-- Piezas equipadas que necesitan esta para seguir puestas (p. ej. la máscara necesita el soporte).
function ITEM:GetDependents(client)
	local dependents = {}

	for _, v in ipairs(GetEquippedParts(client)) do
		if (v.id != self.id and v.requiresEquipped and table.HasValue(v.requiresEquipped, self.uniqueID)) then
			dependents[#dependents + 1] = v
		end
	end

	return dependents
end

-- Los bodygroups guardados en el personaje ("groups") los vuelve a poner Helix al cargarlo.
local function SetSavedBodygroup(character, index, value)
	local groups = {}

	for k, v in pairs(character:GetData("groups", {})) do
		groups[tonumber(k)] = v
	end

	groups[index] = value
	character:SetData("groups", groups)
end

function ITEM:Wear(client)
	local character = client:GetCharacter()
	local index = self:GetBodygroupIndex(client)

	self:SetData("equip", true)

	if (index >= 0) then
		client:SetBodygroup(index, self.bodygroupValue)

		if (character) then
			SetSavedBodygroup(character, index, self.bodygroupValue)
		end
	end

	self:OnEquipped(client)
end

function ITEM:TakeOff(client)
	self:SetData("equip", false)

	if (!IsValid(client)) then
		return
	end

	local character = client:GetCharacter()
	local index = self:GetBodygroupIndex(client)

	if (index >= 0) then
		client:SetBodygroup(index, 0)

		if (character) then
			SetSavedBodygroup(character, index, nil)
		end
	end

	self:OnUnequipped(client)
end

function ITEM:OnEquipped(client)
end

function ITEM:OnUnequipped(client)
end

ITEM:Hook("drop", function(item)
	if (item:GetData("equip")) then
		item:TakeOff(item.player or item:GetOwner())
	end
end)

ITEM.functions.EquipUn = {
	name = "unequip",
	tip = "unequipTip",
	icon = "icon16/cross.png",
	OnRun = function(item)
		local client = item.player
		local missing = item:GetMissingRequirement(client)

		if (missing) then
			client:NotifyLocalized("armorPartRequires", missing)
			return false
		end

		local dependent = item:GetDependents(client)[1]

		if (dependent) then
			client:NotifyLocalized("armorPartDependent", dependent.name)
			return false
		end

		item:TakeOff(client)
		return false
	end,
	OnCanRun = function(item)
		local client = item.player

		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") == true
			and hook.Run("CanPlayerUnequipItem", client, item) != false
	end
}

ITEM.functions.Equip = {
	name = "equip",
	tip = "equipTip",
	icon = "icon16/tick.png",
	OnRun = function(item)
		local client = item.player
		local bCanWear, reason = item:CanWear(client)

		if (!bCanWear) then
			client:NotifyLocalized(reason)
			return false
		end

		local missing = item:GetMissingRequirement(client)

		if (missing) then
			client:NotifyLocalized("armorPartRequires", missing)
			return false
		end

		for _, other in pairs(client:GetCharacter():GetInventory():GetItems()) do
			if (other.id != item.id and other.GetArmorSlot and other:GetData("equip")
				and other:GetArmorSlot() == item:GetArmorSlot()) then
				client:NotifyLocalized("armorPartSlotUsed")
				return false
			end
		end

		item:Wear(client)
		return false
	end,
	OnCanRun = function(item)
		local client = item.player

		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") != true
			and hook.Run("CanPlayerEquipItem", client, item) != false
	end
}

function ITEM:CanTransfer(oldInventory, newInventory)
	if (newInventory and self:GetData("equip")) then
		return false
	end

	return true
end

-- Si la pieza desaparece (borrada por un admin, etc.), se quitan también las que dependían de ella.
function ITEM:OnRemoved()
	if (self.invID != 0 and self:GetData("equip")) then
		local client = self:GetOwner()

		if (IsValid(client)) then
			for _, v in ipairs(self:GetDependents(client)) do
				v:TakeOff(client)
			end
		end

		self:TakeOff(client)
	end
end

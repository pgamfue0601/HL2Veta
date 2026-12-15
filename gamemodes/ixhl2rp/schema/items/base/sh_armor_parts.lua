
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
	armorPartSlotUsed = "Ya llevas equipada una pieza en ese lugar."
})

ix.lang.AddTable("english", {
	armorPartIncompatible = "This piece is not compatible with your character's model.",
	armorPartSlotUsed = "You are already wearing a piece in that slot."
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
		item:TakeOff(item.player)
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

function ITEM:OnRemoved()
	if (self.invID != 0 and self:GetData("equip")) then
		self:TakeOff(self:GetOwner())
	end
end

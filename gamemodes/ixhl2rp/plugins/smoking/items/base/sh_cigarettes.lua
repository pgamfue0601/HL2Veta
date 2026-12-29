
--[[
	Base de los cigarrillos sueltos. Cada tipo de cigarrillo solo define su nombre, descripción, modelo y
	ITEM.packType, la cajetilla en la que se puede volver a meter. El modelo es también el que se ve en la boca.
]]

ITEM.name = "Cigarette Base"
ITEM.description = "Un cigarrillo."
ITEM.model = "models/phycinnew.mdl"
ITEM.category = "Consumables"
ITEM.width = 1
ITEM.height = 1
ITEM.packType = "cigarette_pack"

ITEM.functions.Smoke = {
	name = "cigaretteSmoke",
	icon = "icon16/fire.png",
	OnRun = function(item)
		-- Si no se puede (máscara puesta, ya fumando...), se avisa y el cigarrillo no se gasta.
		return ix.plugin.Get("smoking"):TryStartSmoking(item.player, item.model)
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player)
	end
}

-- Primera cajetilla de su tipo en el inventario en la que quepa otro cigarrillo.
local function FindPack(client, packType)
	local character = IsValid(client) and client:GetCharacter()
	local inventory = character and character:GetInventory()

	for _, pack in ipairs(inventory and inventory:GetItemsByUniqueID(packType) or {}) do
		if (pack.HasRoom and pack:HasRoom()) then
			return pack
		end
	end
end

ITEM.functions.PutBack = {
	name = "cigarettePutBack",
	icon = "icon16/box.png",
	OnRun = function(item)
		local pack = FindPack(item.player, item.packType)

		if (!pack) then
			item.player:NotifyLocalized("cigaretteNoPack")
			return false
		end

		pack:SetData("cigarettes", pack:GetCigarettes() + 1)
		item.player:NotifyLocalized("cigarettePutBackDone")

		return true
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player) and FindPack(item.player, item.packType) != nil
	end
}

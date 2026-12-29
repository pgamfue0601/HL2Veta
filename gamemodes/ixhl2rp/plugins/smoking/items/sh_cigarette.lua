
ITEM.name = "Cigarrillo"
ITEM.description = "Un cigarrillo suelto, algo arrugado. Huele a tabaco barato."
ITEM.model = "models/phycinnew.mdl"
ITEM.category = "Consumables"
ITEM.width = 1
ITEM.height = 1

ITEM.functions.Smoke = {
	name = "cigaretteSmoke",
	icon = "icon16/fire.png",
	OnRun = function(item)
		local smoking = ix.plugin.Get("smoking")

		-- Si no se puede (máscara puesta, ya fumando...), se avisa y el cigarrillo no se gasta.
		return smoking:TryStartSmoking(item.player)
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player)
	end
}

-- Primera cajetilla del inventario en la que quepa otro cigarrillo.
local function FindPack(client)
	local character = IsValid(client) and client:GetCharacter()
	local inventory = character and character:GetInventory()

	for _, pack in ipairs(inventory and inventory:GetItemsByUniqueID("cigarette_pack") or {}) do
		if (pack:HasRoom()) then
			return pack
		end
	end
end

ITEM.functions.PutBack = {
	name = "cigarettePutBack",
	icon = "icon16/box.png",
	OnRun = function(item)
		local pack = FindPack(item.player)

		if (!pack) then
			item.player:NotifyLocalized("cigaretteNoPack")
			return false
		end

		pack:SetData("cigarettes", pack:GetCigarettes() + 1)
		item.player:NotifyLocalized("cigarettePutBackDone")

		return true
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player) and FindPack(item.player) != nil
	end
}

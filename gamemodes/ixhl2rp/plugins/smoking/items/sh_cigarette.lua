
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

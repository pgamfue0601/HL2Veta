
ITEM.name = "Ración de tarde de Protección Civil"
ITEM.model = Model("models/mrations/package_sheetblackandwhite.mdl")
ITEM.description = "Ración de tarde del reclutado metropolicial, para una buena merendola."
ITEM.items = {"ration_water", "tortellini", "peanuts", "apple"}

ITEM.functions.Abrir = {
	OnRun = function(itemTable)
		local client = itemTable.player
		local character = client:GetCharacter()

		for k, v in ipairs(itemTable.items) do
			if (!character:GetInventory():Add(v)) then
				ix.item.Spawn(v, client)
			end
		end

		client:EmitSound("ambient/fire/mtov_flame2.wav", 75, math.random(160, 180), 0.35)
	end
}

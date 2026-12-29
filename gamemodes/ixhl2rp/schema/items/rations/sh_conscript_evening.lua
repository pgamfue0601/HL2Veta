
ITEM.name = "Ración de tarde del conscriptorio"
ITEM.model = Model("models/mrations/package_sheetdirty.mdl")
ITEM.description = "Ración de tarde del reclutado al conscriptorio, mínimo para una merienda muy modesta."
ITEM.items = {"ration_water", "sardines", "pickles"}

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

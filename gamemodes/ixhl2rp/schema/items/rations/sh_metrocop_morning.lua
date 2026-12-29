
ITEM.name = "Ración de mañana de Protección Civil"
ITEM.model = Model("models/mrations/package_sheetblackandwhite.mdl")
ITEM.description = "Ración de mañana del reclutado metropolicial, bastante decente para sobrellevar las tareas rutinarias de la mañana."
ITEM.items = {"ration_water", "ground_coffee", "cigarette_pack_nonicotine", "cereal_box"}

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


--[[
	Base para comida y bebida. Cada alimento va en items/food/ y solo define sus datos:

	ITEM.hunger = 20      -- hambre que quita cada porción (plugin "hunger"; negativo = da hambre)
	ITEM.thirst = 10      -- sed que quita cada porción (negativo = da sed, p. ej. algo salado)
	ITEM.isDrink = false  -- true: la opción es "Beber" en vez de "Comer"
	ITEM.portions = 1     -- porciones que tiene; se gasta una cada vez y desaparece con la última
	ITEM.useSound = "..." -- (opcional) sonido al consumirlo

	Cada porción lanza el hook "PlayerConsumeFood"(client, item); el plugin "hunger" lo usa para aplicar
	ITEM.hunger e ITEM.thirst.
]]

ITEM.name = "Food Base"
ITEM.description = "Algo de comer."
ITEM.model = "models/props_junk/garbage_takeoutcarton001a.mdl"
ITEM.category = "Consumables"
ITEM.width = 1
ITEM.height = 1
ITEM.isDrink = false
ITEM.portions = 1

ix.lang.AddTable("spanish", {
	foodEat = "Comer",
	foodDrink = "Beber",
	foodPortions = "Porciones restantes: %d."
})

ix.lang.AddTable("english", {
	foodEat = "Eat",
	foodDrink = "Drink",
	foodPortions = "Portions left: %d."
})

local EAT_SOUNDS = {"npc/barnacle/barnacle_crunch2.wav", "npc/barnacle/barnacle_crunch3.wav"}
local DRINK_SOUND = "npc/barnacle/barnacle_gulp2.wav"

function ITEM:GetPortions()
	return self:GetData("portions", self.portions)
end

-- En el servidor L() espera un jugador como segundo argumento, así que las porciones solo se añaden en el cliente.
function ITEM:GetDescription()
	if (CLIENT and self.portions > 1) then
		return self.description .. "\n" .. L("foodPortions", self:GetPortions())
	end

	return self.description
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		if (item.portions > 1) then
			draw.SimpleText(
				item:GetPortions(), "DermaDefault", w - 5, h - 5,
				color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, color_black
			)
		end
	end
end

-- Consume una porción. Devuelve true cuando se ha terminado (Helix borra el objeto).
function ITEM:Consume(client)
	hook.Run("PlayerConsumeFood", client, self)

	local sound = self.useSound or (self.isDrink and DRINK_SOUND or EAT_SOUNDS[math.random(#EAT_SOUNDS)])
	client:EmitSound(sound, 75, math.random(95, 105), 0.4)

	local left = self:GetPortions() - 1

	if (left <= 0) then
		return true
	end

	self:SetData("portions", left)
	return false
end

ITEM.functions.Eat = {
	name = "foodEat",
	icon = "icon16/cake.png",
	OnRun = function(item)
		return item:Consume(item.player)
	end,
	OnCanRun = function(item)
		return !item.isDrink and !IsValid(item.entity) and IsValid(item.player)
	end
}

ITEM.functions.Drink = {
	name = "foodDrink",
	icon = "icon16/drink.png",
	OnRun = function(item)
		return item:Consume(item.player)
	end,
	OnCanRun = function(item)
		return item.isDrink and !IsValid(item.entity) and IsValid(item.player)
	end
}

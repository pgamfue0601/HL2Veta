
--[[
	Base de las cajetillas. Cada tipo de cajetilla solo define su nombre, descripción, modelo y
	ITEM.cigaretteType, el cigarrillo suelto que contiene (se saca, se fuma y se vuelve a meter ese).
]]

ITEM.name = "Cigarette Pack Base"
ITEM.description = "Una cajetilla de cigarrillos."
ITEM.model = "models/closedboxshin.mdl"
ITEM.category = "Consumables"
ITEM.width = 1
ITEM.height = 1
ITEM.cigaretteType = "cigarette"

function ITEM:GetCigarettes()
	return self:GetData("cigarettes", ix.config.Get("cigarettesPerPack", 10))
end

-- Cuántos caben: los que trae una cajetilla nueva.
function ITEM:GetCapacity()
	return ix.config.Get("cigarettesPerPack", 10)
end

function ITEM:HasRoom()
	return self:GetCigarettes() < self:GetCapacity()
end

-- Modelo del cigarrillo que contiene (el que se ve en la boca al fumar directamente de la cajetilla).
function ITEM:GetCigaretteModel()
	local cigarette = ix.item.list[self.cigaretteType]
	return cigarette and cigarette.model
end

-- En el servidor L() espera un jugador como segundo argumento, así que el contador solo se añade en el cliente.
function ITEM:GetDescription()
	if (CLIENT) then
		return self.description .. "\n" .. L("cigarettePackCount", self:GetCigarettes())
	end

	return self.description
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		draw.SimpleText(
			item:GetCigarettes(), "DermaDefault", w - 5, h - 5,
			color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, 1, color_black
		)
	end
end

-- Las cajetillas nuevas guardan cuántos cigarrillos traen, para que no cambien si se toca la configuración.
function ITEM:OnInstanced()
	if (self:GetData("cigarettes") == nil) then
		self:SetData("cigarettes", ix.config.Get("cigarettesPerPack", 10))
	end
end

-- Quita un cigarrillo de la cajetilla. Devuelve true si se ha vaciado (Helix borra el objeto).
local function TakeOne(item)
	local left = item:GetCigarettes() - 1

	if (left <= 0) then
		item.player:NotifyLocalized("cigarettePackEmpty")
		return true
	end

	item:SetData("cigarettes", left)
	return false
end

ITEM.functions.Take = {
	name = "cigaretteTake",
	icon = "icon16/arrow_down.png",
	OnRun = function(item)
		local inventory = item.player:GetCharacter():GetInventory()

		if (!inventory:Add(item.cigaretteType)) then
			item.player:NotifyLocalized("noFit")
			return false
		end

		return TakeOne(item)
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player) and item:GetCigarettes() > 0
	end
}

ITEM.functions.Smoke = {
	name = "cigaretteSmoke",
	icon = "icon16/fire.png",
	OnRun = function(item)
		if (!ix.plugin.Get("smoking"):TryStartSmoking(item.player, item:GetCigaretteModel())) then
			return false
		end

		return TakeOne(item)
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player) and item:GetCigarettes() > 0
	end
}

-- Arrastrar un cigarrillo de su tipo encima de la cajetilla lo vuelve a meter.
ITEM.functions.combine = {
	OnRun = function(item, data)
		local client = item.player
		local id = istable(data) and tonumber(data[1])
		local inventory = client:GetCharacter():GetInventory()
		local cigarette = id and inventory:GetItemByID(id)

		-- El id llega del cliente: tiene que ser un cigarrillo de este tipo y del inventario de este jugador.
		if (!cigarette or cigarette.uniqueID != item.cigaretteType or !item:HasRoom()) then
			return false
		end

		cigarette:Remove()
		item:SetData("cigarettes", item:GetCigarettes() + 1)
		client:NotifyLocalized("cigarettePutBackDone")

		return false
	end,
	OnCanRun = function(item, data)
		local id = istable(data) and tonumber(data[1])
		local other = id and ix.item.instances[id]

		return !IsValid(item.entity) and other != nil and other.uniqueID == item.cigaretteType and item:HasRoom()
	end
}

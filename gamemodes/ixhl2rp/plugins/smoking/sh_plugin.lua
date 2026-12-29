
local PLUGIN = PLUGIN

PLUGIN.name = "Smoking"
PLUGIN.description = "Permite fumar cigarrillos: el cigarrillo se coloca entre los labios del personaje y lo ven todos los jugadores."
PLUGIN.author = "HL2Veta"

-- Modelos del addon "HL2RP Food" (workshop 1906120364). El servidor y los clientes deben tenerlo montado.
-- Los cigarrillos (phycinnew y phycitnew) tienen la misma malla y solo cambia la textura, así que la
-- colocación en la boca de cl_plugin.lua sirve para los dos.
PLUGIN.cigaretteModel = "models/phycinnew.mdl" -- el que se usa si no se indica otro
PLUGIN.requiredModels = {
	"models/phycinnew.mdl",     -- cigarrillo normal
	"models/closedboxshin.mdl", -- cajetilla normal
	"models/phycitnew.mdl",     -- cigarrillo sin nicotina
	"models/closedboxshit.mdl"  -- cajetilla sin nicotina
}

--[[
	Colocación del cigarrillo.

	Los modelos del servidor no tienen huesos de mandíbula ni de labios (la cara de HL2 se anima con flexes),
	así que el único hueso de la cabeza es ValveBiped.Bip01_Head1. Las posiciones de abajo son puntos de la
	superficie de los labios en el espacio local de ese hueso, medidos sobre la malla de cada modelo:
		+X = hacia arriba (hacia la coronilla), -Y = hacia delante (hacia fuera de la cara), Z = lateral.

	El cigarrillo va a un lado de la boca (LIPS_SIDE unidades del centro, entre el centro y la comisura), donde
	los labios quedan algo más atrás que en el centro por la curvatura de la cara; las Y ya lo tienen en cuenta.

	No se usa el attachment "mouth" de los modelos conocidos porque no es fiable: los CP masculinos no lo tienen,
	en los conscriptos masculinos es el mismo en todas las caras (en algunas queda 1,2 unidades delante de los
	labios) y en el resto queda entre 0,1 y 0,5 unidades dentro de la cara.
]]
local LIPS_SIDE = 0.8

local HEAD_LIPS = {
	-- Caras de HL2 (models/humans/group01, group02, group03, group03m) y de los conscriptos (rusty/conscript).
	male_01 = Vector(1.00, -6.53, LIPS_SIDE),
	male_02 = Vector(0.80, -5.57, LIPS_SIDE),
	male_03 = Vector(1.10, -5.57, LIPS_SIDE),
	male_04 = Vector(1.20, -5.38, LIPS_SIDE),
	male_05 = Vector(0.80, -5.38, LIPS_SIDE),
	male_06 = Vector(1.00, -6.08, LIPS_SIDE),
	male_07 = Vector(0.60, -5.30, LIPS_SIDE),
	male_08 = Vector(0.70, -5.11, LIPS_SIDE),
	male_09 = Vector(1.00, -5.47, LIPS_SIDE),
	female_01 = Vector(-0.20, -5.64, LIPS_SIDE),
	female_02 = Vector(0.10, -5.55, LIPS_SIDE),
	female_03 = Vector(0.80, -5.56, LIPS_SIDE),
	female_04 = Vector(0.10, -5.41, LIPS_SIDE),
	female_06 = Vector(0.10, -5.65, LIPS_SIDE),
	female_07 = Vector(0.10, -5.87, LIPS_SIDE)
}

local MODEL_LIPS = {
	-- Protección Civil sin máscara (addon "Unmasked MetroPolice NPCs"). Las cabezas son variantes de las de HL2.
	["models/npc/normal/hl2_femalecp1.mdl"] = Vector(0.80, -5.39, LIPS_SIDE),
	["models/npc/normal/hl2_femalecp2.mdl"] = Vector(0.80, -4.93, LIPS_SIDE),
	["models/npc/normal/hl2_femalecp3.mdl"] = Vector(0.80, -4.92, LIPS_SIDE),
	["models/npc/normal/hl2_femalecp4.mdl"] = Vector(0.80, -5.04, LIPS_SIDE),
	["models/npc/normal/hl2_femalecp6.mdl"] = Vector(0.80, -5.11, LIPS_SIDE)
}

-- Protección Civil masculina: cuatro caras de HL2 (cada una en cuatro modelos seguidos).
local MALE_CP_LIPS = {
	Vector(0.60, -5.33, LIPS_SIDE), -- hl2_malecp1-4, cara male_07
	Vector(1.00, -5.79, LIPS_SIDE), -- hl2_malecp5-8, cara male_06
	Vector(1.20, -4.82, LIPS_SIDE), -- hl2_malecp9-12, cara male_04
	Vector(1.00, -4.76, LIPS_SIDE)  -- hl2_malecp13-16, cara male_09
}

for i = 1, 16 do
	MODEL_LIPS["models/npc/normal/hl2_malecp" .. i .. ".mdl"] = MALE_CP_LIPS[math.ceil(i / 4)]
end

PLUGIN.lipsSide = LIPS_SIDE

-- Cuánto queda el attachment "mouth" por dentro de los labios de media (para modelos que no están en la tabla).
local MOUTH_ATTACHMENT_DEPTH = 0.3
-- Cuánto retroceden de media los labios a LIPS_SIDE unidades del centro respecto al centro de la boca.
local MOUTH_SIDE_RECESS = 0.3
local HEAD_BONE = "ValveBiped.Bip01_Head1"

PLUGIN.headBone = HEAD_BONE

-- Clases de animación cuyos modelos llevan la cara tapada (máscaras de metropolice, cascos del OTA, mamont...),
-- salvo que el modelo esté en las tablas de arriba (los CP sin máscara usan la clase "metrocop").
local COVERED_CLASSES = {
	metrocop = true,
	overwatch = true
}

ix.config.Add("cigaretteDuration", 180, "Segundos que dura encendido un cigarrillo.", nil, {
	data = {min = 30, max = 900},
	category = "Smoking"
})

ix.config.Add("cigarettesPerPack", 10, "Cigarrillos que trae una cajetilla nueva.", nil, {
	data = {min = 1, max = 40},
	category = "Smoking"
})

ix.lang.AddTable("spanish", {
	cigaretteSmoke = "Fumar",
	cigaretteTake = "Sacar un cigarrillo",
	cigarettePutBack = "Guardar en la cajetilla",
	cigaretteNoPack = "No tienes ninguna cajetilla con hueco libre.",
	cigarettePutBackDone = "Vuelves a meter el cigarrillo en la cajetilla.",
	cigaretteAlreadySmoking = "Ya estás fumando un cigarrillo.",
	cigaretteNotSmoking = "No estás fumando.",
	cigaretteMaskOn = "No puedes fumar con la máscara puesta.",
	cigaretteNoMouth = "Tu personaje no puede fumar con este modelo.",
	cigaretteBurnedOut = "Te has terminado el cigarrillo.",
	cigaretteExtinguished = "Apagas el cigarrillo.",
	cigaretteWater = "El agua ha apagado tu cigarrillo.",
	cigaretteUnderwater = "No puedes encender un cigarrillo bajo el agua.",
	cigarettePackEmpty = "La cajetilla se ha quedado vacía.",
	cigarettePackCount = "Quedan %d cigarrillos.",
	cmdCigaretteOut = "Apaga el cigarrillo que estás fumando."
})

ix.lang.AddTable("english", {
	cigaretteSmoke = "Smoke",
	cigaretteTake = "Take a cigarette",
	cigarettePutBack = "Put back in the pack",
	cigaretteNoPack = "You don't have a pack with free space.",
	cigarettePutBackDone = "You put the cigarette back in the pack.",
	cigaretteAlreadySmoking = "You are already smoking a cigarette.",
	cigaretteNotSmoking = "You are not smoking.",
	cigaretteMaskOn = "You can't smoke with your mask on.",
	cigaretteNoMouth = "Your character can't smoke with this model.",
	cigaretteBurnedOut = "You finished your cigarette.",
	cigaretteExtinguished = "You put out your cigarette.",
	cigaretteWater = "The water put out your cigarette.",
	cigaretteUnderwater = "You can't light a cigarette underwater.",
	cigarettePackEmpty = "The pack is now empty.",
	cigarettePackCount = "%d cigarettes left.",
	cmdCigaretteOut = "Puts out the cigarette you are smoking."
})

-- Posición de los labios (espacio local de Head1) para un modelo, o nil si el modelo no se conoce.
function PLUGIN:GetKnownLipPosition(model)
	model = string.lower(model or "")

	if (MODEL_LIPS[model]) then
		return MODEL_LIPS[model]
	end

	local face = string.match(model, "^models/humans/group0[123]m?/([%w_]+)%.mdl$")
		or string.match(model, "^models/rusty/conscript/([%w_]+)%.mdl$")

	return face and HEAD_LIPS[face] or nil
end

-- Posición de los labios del jugador en el espacio local de Head1, o nil si su modelo no tiene boca visible.
-- Para modelos que no están en la tabla se usa el attachment "mouth" (ajustado hasta la superficie de los labios).
local attachmentCache = {}

function PLUGIN:GetLipPosition(client)
	local model = string.lower(client:GetModel() or "")
	local known = self:GetKnownLipPosition(model)

	if (known) then
		return known
	end

	if (COVERED_CLASSES[ix.anim.GetModelClass(model)]) then
		return
	end

	if (attachmentCache[model] != nil) then
		return attachmentCache[model] or nil
	end

	local head = client:LookupBone(HEAD_BONE)
	local attachmentID = client:LookupAttachment("mouth")

	-- En el servidor las matrices de los huesos pueden estar sin calcular si nadie ha pedido la pose aún.
	if (SERVER and head) then
		client:SetupBones()
	end

	local attachment = attachmentID and attachmentID > 0 and client:GetAttachment(attachmentID)
	local matrix = head and client:GetBoneMatrix(head)

	if (!attachment or !matrix) then
		return
	end

	local lips = WorldToLocal(attachment.Pos, angle_zero, matrix:GetTranslation(), matrix:GetAngles())
	lips.y = lips.y - MOUTH_ATTACHMENT_DEPTH + MOUTH_SIDE_RECESS
	lips.z = LIPS_SIDE

	-- Solo se guarda si es coherente (delante de la cara y cerca del hueso); si no, el modelo no puede fumar.
	if (lips.y > -3 or lips.y < -9 or math.abs(lips.x) > 4) then
		lips = false
	end

	attachmentCache[model] = lips

	return lips or nil
end

-- Devuelve la frase del motivo por el que el jugador no puede tener un cigarrillo en la boca, o nil si puede.
function PLUGIN:GetMouthBlocker(client)
	local mask = client:FindBodygroupByName("Mask")

	if (mask >= 0 and client:GetBodygroup(mask) > 0) then
		return "cigaretteMaskOn"
	end

	if (!client:LookupBone(HEAD_BONE) or !self:GetLipPosition(client)) then
		return "cigaretteNoMouth"
	end
end

function PLUGIN:IsSmoking(client)
	return client:GetNetVar("cigarette") != nil
end

-- Frase del motivo por el que el jugador no puede encender un cigarrillo ahora, o nil si puede.
function PLUGIN:GetSmokingBlocker(client)
	if (!IsValid(client) or !client:Alive() or !client:GetCharacter()) then
		return "notNow"
	end

	if (self:IsSmoking(client)) then
		return "cigaretteAlreadySmoking"
	end

	if (client:WaterLevel() >= 3) then
		return "cigaretteUnderwater"
	end

	return self:GetMouthBlocker(client)
end

ix.command.Add("CigaretteOut", {
	description = "@cmdCigaretteOut",
	alias = {"ApagarCigarrillo"},
	OnRun = function(self, client)
		if (!PLUGIN:IsSmoking(client)) then
			return "@cigaretteNotSmoking"
		end

		PLUGIN:StopSmoking(client, "cigaretteExtinguished")
	end
})

ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")

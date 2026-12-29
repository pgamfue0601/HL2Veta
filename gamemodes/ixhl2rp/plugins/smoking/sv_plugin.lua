
local PLUGIN = PLUGIN

--[[
	El estado del cigarrillo es solo un NetVar del jugador: "cigarette" = {inicio, fin, modelo} (CurTime).
	No se crea ninguna entidad en el servidor: cada cliente dibuja el cigarrillo en la boca (cl_plugin.lua),
	así que no puede quedar nada huérfano al morir, desconectarse o cambiar de personaje.
]]

local function TimerName(client)
	return "ixCigarette" .. client:EntIndex()
end

-- model: modelo del cigarrillo que se ve en la boca (el del objeto que se fuma).
function PLUGIN:StartSmoking(client, model)
	local duration = ix.config.Get("cigaretteDuration", 180)
	local now = CurTime()

	client:SetNetVar("cigarette", {now, now + duration, model or self.cigaretteModel})
	client:EmitSound("ambient/fire/mtov_flame2.wav", 60, math.random(150, 170), 0.3)

	timer.Create(TimerName(client), duration, 1, function()
		if (IsValid(client)) then
			PLUGIN:StopSmoking(client, "cigaretteBurnedOut")
		end
	end)
end

-- Enciende un cigarrillo si se puede; si no, avisa al jugador del motivo. Devuelve si lo ha encendido.
function PLUGIN:TryStartSmoking(client, model)
	local blocker = self:GetSmokingBlocker(client)

	if (blocker) then
		client:NotifyLocalized(blocker)
		return false
	end

	self:StartSmoking(client, model)
	return true
end

function PLUGIN:StopSmoking(client, reason)
	timer.Remove(TimerName(client))

	if (client:GetNetVar("cigarette") == nil) then
		return
	end

	client:SetNetVar("cigarette", nil)

	if (reason) then
		client:NotifyLocalized(reason)
	end
end

-- Comprueba una vez por segundo a los que fuman: si se ponen la máscara, cambian a un modelo sin boca
-- visible o se meten bajo el agua, el cigarrillo se apaga.
timer.Create("ixSmokingCheck", 1, 0, function()
	for _, client in ipairs(player.GetAll()) do
		if (client:GetNetVar("cigarette") == nil) then
			continue
		end

		if (!client:GetCharacter() or !client:Alive()) then
			PLUGIN:StopSmoking(client)
		elseif (client:WaterLevel() >= 3) then
			PLUGIN:StopSmoking(client, "cigaretteWater")
		else
			local blocker = PLUGIN:GetMouthBlocker(client)

			if (blocker) then
				PLUGIN:StopSmoking(client, "cigaretteExtinguished")
			end
		end
	end
end)

function PLUGIN:PlayerDeath(client)
	self:StopSmoking(client)
end

function PLUGIN:PlayerLoadedCharacter(client, character, lastChar)
	self:StopSmoking(client)
end

function PLUGIN:PlayerDisconnected(client)
	self:StopSmoking(client)
end

-- Aviso en consola si el addon con los modelos no está montado en el servidor.
function PLUGIN:InitPostEntity()
	for _, model in ipairs(self.requiredModels) do
		if (!util.IsValidModel(model)) then
			MsgC(Color(255, 100, 100), "[Smoking] Falta el modelo " .. model
				.. ": añade el addon de la workshop 1906120364 (HL2RP Food) al servidor.\n")
		end
	end
end

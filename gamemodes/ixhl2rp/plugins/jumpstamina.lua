
local PLUGIN = PLUGIN

PLUGIN.name = "Jump Stamina"
PLUGIN.author = "HL2Veta"
PLUGIN.description = "Saltar consume stamina y no se recupera en el aire, para evitar el abuso del bhop."
PLUGIN.schema = "Any"

ix.config.Add("jumpStaminaCost", 8, "Stamina que consume cada salto (quieto, andando o corriendo).", nil, {
	data = {min = 0, max = 100},
	category = "characters"
})

ix.config.Add("jumpStaminaAirRegen", false, "Si se recupera stamina mientras el jugador está en el aire.", nil, {
	category = "characters"
})

local function IsAffected(client)
	return client:GetMoveType() == MOVETYPE_WALK and client:WaterLevel() < 2 and client:Alive()
		and client:GetCharacter() != nil
end

-- Helix solo gasta stamina al esprintar en el suelo: en el aire regeneraba como si estuvieras quieto,
-- y eso es lo que permitía recuperar stamina haciendo bhop.
function PLUGIN:AdjustStaminaOffset(client, offset)
	if (offset > 0 and !client:OnGround() and !ix.config.Get("jumpStaminaAirRegen", false)
		and IsAffected(client)) then
		return 0
	end
end

if (SERVER) then
	-- SetupMove se ejecuta una vez por comando del jugador; KeyPressed solo es cierto en el tick en el que se pulsa.
	function PLUGIN:SetupMove(client, moveData, command)
		if (!moveData:KeyPressed(IN_JUMP) or !client:OnGround() or !IsAffected(client)) then
			return
		end

		local cost = ix.config.Get("jumpStaminaCost", 8)

		if (cost <= 0 or !client.ConsumeStamina) then
			return
		end

		client:ConsumeStamina(cost)

		-- el plugin de stamina solo marca "sin aliento" cuando la bajada a 0 ocurre en su propio cálculo;
		-- si la deja a 0 el salto, lo hacemos aquí para que no se pueda seguir esprintando con 0
		if (client:GetLocalVar("stm", 0) <= 0 and !client:GetNetVar("brth", false)) then
			client:SetNetVar("brth", true)
			hook.Run("PlayerStaminaLost", client)
		end
	end
end

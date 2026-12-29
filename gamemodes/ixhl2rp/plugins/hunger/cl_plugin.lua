
local PLUGIN = PLUGIN

-- Por debajo de esta fracción las barras se quedan siempre visibles (si no, se ocultan como las de Helix).
local ALWAYS_SHOW_BELOW = 0.25

local function GetFraction(key)
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	-- false oculta la barra (sin personaje o facción sin hambre ni sed).
	if (!character or PLUGIN:IsExempt(client)) then
		return false
	end

	return math.Clamp(character:GetData(key, PLUGIN.maxValue) / PLUGIN.maxValue, 0, 1)
end

ix.bar.Add(function()
	return GetFraction("hunger")
end, Color(210, 120, 40), nil, "hunger")

ix.bar.Add(function()
	return GetFraction("thirst")
end, Color(60, 170, 220), nil, "thirst")

function PLUGIN:ShouldBarDraw(info)
	if (info.identifier == "hunger" or info.identifier == "thirst") then
		local fraction = GetFraction(info.identifier)

		if (fraction and fraction < ALWAYS_SHOW_BELOW) then
			return true
		end
	end
end

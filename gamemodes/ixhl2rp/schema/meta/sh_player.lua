local playerMeta = FindMetaTable("Player")

-- This Helix version sets the "restricted" net var (SetRestricted) but has no getter for it.
-- Only defined if Helix doesn't already provide one.
if (!playerMeta.IsRestricted) then
	function playerMeta:IsRestricted()
		return self:GetNetVar("restricted", false)
	end
end

-- Parts of this Helix (sv_hooks.lua, the outfit base item) call ResetBodygroups, but the file that defines it
-- (core/meta/sh_player.lua) is never included by this Helix version. Only defined if Helix doesn't already provide one.
if (!playerMeta.ResetBodygroups) then
	function playerMeta:ResetBodygroups()
		for i = 0, (self:GetNumBodyGroups() - 1) do
			self:SetBodygroup(i, 0)
		end
	end
end

function playerMeta:IsCombine()
	local faction = self:Team()
	return faction == FACTION_MPF or faction == FACTION_OTA
end

-- Modelos predefinidos de la Protección Civil (FACTION.models), en minúsculas. Se crea la primera vez que se usa.
local metropoliceModels

local function IsMetropoliceModel(model)
	if (!metropoliceModels) then
		local faction = ix.faction.teams["metropolice"]

		if (!faction) then
			return false
		end

		metropoliceModels = {}

		for _, v in ipairs(faction.models or {}) do
			local path = istable(v) and v[1] or v

			if (isstring(path)) then
				metropoliceModels[string.lower(path)] = true
			end
		end
	end

	return metropoliceModels[string.lower(model or "")] == true
end

-- Si habla con la voz filtrada de la máscara ("<:: texto ::>" y pitidos de radio). Con los modelos
-- predefinidos de la Protección Civil depende de llevar la máscara puesta (bodygroup "Mask"); con cualquier
-- otro modelo (cambios manuales, OTA...) se mantiene el comportamiento de siempre.
function playerMeta:HasCombineVoice()
	if (!self:IsCombine()) then
		return false
	end

	if (self:Team() != FACTION_MPF or !IsMetropoliceModel(self:GetModel())) then
		return true
	end

	local index = self:FindBodygroupByName("Mask")

	return index < 0 or self:GetBodygroup(index) > 0
end

function playerMeta:IsDispatch()
	local name = self:Name()
	local faction = self:Team()
	local bStatus = faction == FACTION_OTA

	if (!bStatus) then
		for k, v in ipairs({ "SCN", "DvL", "SeC" }) do
			if (Schema:IsCombineRank(name, v)) then
				bStatus = true

				break
			end
		end
	end

	return bStatus
end

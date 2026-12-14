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

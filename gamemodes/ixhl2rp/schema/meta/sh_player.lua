local playerMeta = FindMetaTable("Player")

-- This Helix version sets the "restricted" net var (SetRestricted) but has no getter for it.
-- Only defined if Helix doesn't already provide one.
if (!playerMeta.IsRestricted) then
	function playerMeta:IsRestricted()
		return self:GetNetVar("restricted", false)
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

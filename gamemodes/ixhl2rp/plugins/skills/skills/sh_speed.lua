SKILL.name = "skillSpeed"
SKILL.description = "skillSpeedDesc"
SKILL.major = {"agi"}
SKILL.minor = {"str"}
SKILL.order = 7
SKILL.color = Color(70, 130, 190)
-- SKILL.image = "hl2veta/skills/speed.png"

-- Experiencia al esprintar: ver sv_plugin.lua. Menos gasto de stamina: ver AdjustStaminaOffset en sh_plugin.lua.

function SKILL:OnSetup(client, character, level)
	client:SetRunSpeed(ix.config.Get("runSpeed") + level * ix.config.Get("skillSpeedRun", 0.8))
end

function SKILL:OnLevelChanged(client, character, level)
	self:OnSetup(client, character, level)
end

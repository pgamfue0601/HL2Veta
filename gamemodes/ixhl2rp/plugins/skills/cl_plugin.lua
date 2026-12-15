
local PLUGIN = PLUGIN

function PLUGIN:LoadFonts(font, genericFont)
	-- "Roboto" con grosor real (la fuente de la config es Roboto Thin y no tiene negrita)
	surface.CreateFont("ixSkillsTitle", {
		font = "Roboto",
		size = math.max(ScreenScale(9), 22),
		extended = true,
		weight = 800,
		antialias = true
	})

	surface.CreateFont("ixSkillsName", {
		font = "Roboto",
		size = math.max(ScreenScale(7.5), 19),
		extended = true,
		weight = 800,
		antialias = true
	})

	surface.CreateFont("ixSkillsText", {
		font = "Roboto",
		size = math.max(ScreenScale(5.5), 15),
		extended = true,
		weight = 700,
		antialias = true
	})

	surface.CreateFont("ixSkillsSmall", {
		font = "Roboto",
		size = math.max(ScreenScale(5), 14),
		extended = true,
		weight = 600,
		antialias = true
	})

	surface.CreateFont("ixSkillsValue", {
		font = "Roboto",
		size = math.max(ScreenScale(9), 22),
		extended = true,
		weight = 800,
		antialias = true
	})

	surface.CreateFont("ixSkillsHuge", {
		font = "Roboto",
		size = math.max(ScreenScale(20), 44),
		extended = true,
		weight = 900,
		antialias = true
	})
end

-- Pestaña "Habilidades" del menú F1
function PLUGIN:CreateMenuButtons(tabs)
	if (!LocalPlayer():GetCharacter() or table.IsEmpty(ix.skills.list)) then
		return
	end

	tabs["skills"] = {
		Create = function(info, container)
			local panel = container:Add("ixSkillsMenu")
			panel:Dock(FILL)
		end
	}
end

-- por si el plugin se recarga después de que Helix haya creado las fuentes
PLUGIN:LoadFonts()

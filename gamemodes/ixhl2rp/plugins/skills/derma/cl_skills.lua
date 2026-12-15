
-- Pestaña "Habilidades" del menú F1.

local function Accent()
	return ix.skills and ix.skills.accent or Color(240, 190, 60)
end

local function GetCharacter()
	return IsValid(LocalPlayer()) and LocalPlayer():GetCharacter()
end

-- Degradado vertical hecho a mano (de alpha "from" arriba a "to" abajo).
local function DrawVerticalShade(x, y, width, height, from, to)
	local steps = 16
	local stepHeight = height / steps

	for i = 0, steps - 1 do
		local alpha = Lerp(i / (steps - 1), from, to)

		surface.SetDrawColor(0, 0, 0, alpha)
		surface.DrawRect(x, math.floor(y + i * stepHeight), width, math.ceil(stepHeight))
	end
end

--[[ Tarjeta de una habilidad ]]
local CARD = {}

function CARD:Init()
	self.auto = self:Add("DButton")
	self.auto:SetText("")
	self.auto.Paint = function(this, width, height)
		local box = math.floor(height * 0.75)
		local y = math.floor((height - box) * 0.5)

		surface.SetDrawColor(0, 0, 0, 120)
		surface.DrawRect(0, y, box, box)

		surface.SetDrawColor(255, 255, 255, this:IsHovered() and 255 or 170)
		surface.DrawOutlinedRect(0, y, box, box)

		if (self.data and self.data.auto) then
			surface.SetDrawColor(Accent())
			surface.DrawRect(3, y + 3, box - 6, box - 6)
		end

		draw.SimpleText(L("skillAutoLevel"), "ixSkillsSmall", box + 6, height * 0.5, color_white,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		return true
	end
	self.auto.DoClick = function()
		if (!self.skillID or !self.data) then
			return
		end

		net.Start("ixSkillsAuto")
			net.WriteString(self.skillID)
			net.WriteBool(!self.data.auto)
		net.SendToServer()

		LocalPlayer():EmitSound("Helix.Press")
	end

	self.progress = self:Add("DButton")
	self.progress:SetText("")
	self.progress.Paint = function(this, width, height)
		self:PaintProgress(this, width, height)
		return true
	end
	self.progress.DoClick = function()
		if (self.bCanLevelUp) then
			net.Start("ixSkillsLevelUp")
				net.WriteString(self.skillID)
			net.SendToServer()

			LocalPlayer():EmitSound("Helix.Press")
		end
	end
end

function CARD:SetSkill(skill)
	self.skill = skill
	self.skillID = skill.uniqueID
	self.name = L(skill.name)

	local major = {}
	local minor = {}

	for _, key in ipairs(skill.major) do
		local attribute = ix.attributes.list[key]
		major[#major + 1] = attribute and {name = attribute.name} or nil
	end

	for _, key in ipairs(skill.minor) do
		local attribute = ix.attributes.list[key]
		minor[#minor + 1] = attribute and {name = attribute.name} or nil
	end

	self.majorText = #major > 0
		and L("skillMajorWith", ix.skills.FormatNumber(ix.config.Get("skillMajorLevels", 2)), ix.skills.JoinNames(major)) or nil
	self.minorText = #minor > 0
		and L("skillMinorWith", ix.skills.FormatNumber(ix.config.Get("skillMinorLevels", 1)), ix.skills.JoinNames(minor)) or nil

	if (skill.image) then
		local material = Material(skill.image, "smooth mips")

		if (!material:IsError()) then
			self.material = material
		end
	end

	self:Refresh()
end

function CARD:Refresh()
	local character = GetCharacter()

	if (!character or !self.skillID) then
		return
	end

	self.data = ix.skills.GetData(character, self.skillID)
	self.level = character:GetSkill(self.skillID)
	self.bonus = self.level - math.min(self.data.level, self.level)
	self.maxLevel = ix.skills.GetMaxLevel(self.skillID)
	self.maxTrained = ix.skills.GetMaxTrained(character, self.skillID)
	self.required = ix.skills.GetRequiredXP(self.data.level)
	self.bCanLevelUp = ix.skills.CanLevelUp(character, self.skillID, self.data) == true

	local tooltip = L("skillTooltip", L(self.skill.description), self.data.level, character:GetSkillBonus(self.skillID),
		ix.skills.GetModifier(character, self.skillID), ix.skills.GetMultiplier(character, self.skillID))

	if (tooltip != self.lastTooltip) then
		self.lastTooltip = tooltip
		self:SetTooltip(tooltip)
	end
end

function CARD:Think()
	-- los datos llegan por red cuando cambian; refrescamos un par de veces por segundo
	if ((self.nextRefresh or 0) < RealTime()) then
		self.nextRefresh = RealTime() + 0.25
		self:Refresh()
	end

	self.progress:SetCursor(self.bCanLevelUp and "hand" or "arrow")
end

function CARD:GetBarHeight()
	return math.max(math.floor(self:GetTall() * 0.2), draw.GetFontHeight("ixSkillsName") + 10)
end

function CARD:PerformLayout(width, height)
	local barHeight = self:GetBarHeight()
	local padding = math.floor(width * 0.03)
	local checkHeight = draw.GetFontHeight("ixSkillsSmall") + 6

	self.auto:SetSize(width * 0.5, checkHeight)
	self.auto:SetPos(padding, height - barHeight - checkHeight - padding * 0.5)

	local progressHeight = math.floor(barHeight * 0.55)

	self.progress:SetSize(math.floor(width * 0.34), progressHeight)
	self.progress:SetPos(width - self.progress:GetWide() - padding, height - barHeight + (barHeight - progressHeight) * 0.5)
end

function CARD:PaintImage(width, height)
	if (self.material) then
		-- imagen recortada para cubrir la tarjeta
		local imageWidth = self.material:GetInt("$realwidth") or self.material:Width()
		local imageHeight = self.material:GetInt("$realheight") or self.material:Height()
		local scale = math.max(width / imageWidth, height / imageHeight)
		local drawWidth, drawHeight = imageWidth * scale, imageHeight * scale
		local u = (drawWidth - width) * 0.5 / drawWidth
		local v = (drawHeight - height) * 0.5 / drawHeight

		surface.SetDrawColor(255, 255, 255)
		surface.SetMaterial(self.material)
		surface.DrawTexturedRectUV(0, 0, width, height, u, v, 1 - u, 1 - v)
	else
		-- sin imagen: fondo con el color de la habilidad y su nombre en grande
		local color = self.skill.color or Accent()

		surface.SetDrawColor(18, 18, 30, 255)
		surface.DrawRect(0, 0, width, height)

		local steps = 12

		for i = 0, steps - 1 do
			surface.SetDrawColor(color.r, color.g, color.b, Lerp(i / (steps - 1), 10, 90))
			surface.DrawRect(math.floor(width * i / steps), 0, math.ceil(width / steps), height)
		end

		draw.SimpleText(self.name:utf8upper(), "ixSkillsHuge", width - 8, height + 4, Color(255, 255, 255, 22),
			TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
	end
end

function CARD:Paint(width, height)
	local barHeight = self:GetBarHeight()
	local imageHeight = height - barHeight
	local padding = math.floor(width * 0.03)
	local accent = Accent()

	self:PaintImage(width, imageHeight)

	-- oscurecer la parte de arriba para que el texto se lea
	DrawVerticalShade(0, 0, width, imageHeight * 0.55, 200, 0)

	local textHeight = draw.GetFontHeight("ixSkillsSmall")

	if (self.majorText) then
		draw.SimpleText(self.majorText, "ixSkillsSmall", padding, padding, color_white)
	end

	if (self.minorText) then
		draw.SimpleText(self.minorText, "ixSkillsSmall", padding, padding + textHeight, color_white)
	end

	-- barra inferior
	surface.SetDrawColor(22, 22, 40, 245)
	surface.DrawRect(0, imageHeight, width, barHeight)

	surface.SetDrawColor(255, 255, 255, 25)
	surface.DrawRect(0, imageHeight, width, 1)

	local nameWidth = draw.SimpleText(self.name, "ixSkillsName", padding, imageHeight + barHeight * 0.5, color_white,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (self.data) then
		local levelsWidth = draw.SimpleText(L("skillLevels", self.level, self.maxLevel), "ixSkillsSmall",
			padding * 2 + nameWidth, imageHeight + barHeight * 0.5, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		-- parte del nivel que viene de los atributos
		if (self.bonus > 0) then
			draw.SimpleText(L("skillLevelsBonus", self.bonus), "ixSkillsSmall", padding * 2.5 + nameWidth + levelsWidth,
				imageHeight + barHeight * 0.5, Color(90, 220, 90), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	surface.SetDrawColor(255, 255, 255, self:IsHovered() and 70 or 30)
	surface.DrawOutlinedRect(0, 0, width, height)
end

function CARD:PaintProgress(button, width, height)
	local data = self.data

	surface.SetDrawColor(0, 0, 0, 160)
	surface.DrawRect(0, 0, width, height)

	if (!data) then
		return
	end

	local fraction
	local text
	local fillColor = ix.config.Get("color") or Accent()

	if (data.level >= (self.maxTrained or 0)) then
		fraction = 1
		text = L("skillMaxed")
	else
		fraction = math.Clamp(data.xp / math.max(self.required or 1, 1), 0, 1)
		text = string.format("%d%%", math.floor(fraction * 100))
	end

	if (self.bCanLevelUp and !data.auto) then
		-- lista para subir a mano: parpadea con el color de acento
		local pulse = 0.65 + math.abs(math.sin(RealTime() * 3)) * 0.35
		local accent = Accent()

		fillColor = Color(accent.r * pulse, accent.g * pulse, accent.b * pulse)
		text = L("skillLevelUpButton")
	end

	surface.SetDrawColor(fillColor)
	surface.DrawRect(1, 1, math.floor((width - 2) * fraction), height - 2)

	surface.SetDrawColor(255, 255, 255, button:IsHovered() and self.bCanLevelUp and 200 or 60)
	surface.DrawOutlinedRect(0, 0, width, height)

	draw.SimpleText(text, "ixSkillsSmall", width * 0.5, height * 0.5, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

vgui.Register("ixSkillCard", CARD, "Panel")

--[[ Menú de habilidades ]]
local PANEL = {}

function PANEL:Init()
	self.cards = {}

	self.header = self:Add("Panel")
	self.header:Dock(TOP)
	self.header:DockMargin(0, 0, 0, 8)
	self.header:SetTall(draw.GetFontHeight("ixSkillsTitle") + draw.GetFontHeight("ixSkillsSmall") * 2 + 8)
	self.header.Paint = function(_, width, height)
		self:PaintHeader(width, height)
	end

	self.scroll = self:Add("DScrollPanel")
	self.scroll:Dock(FILL)

	self.grid = self.scroll:Add("Panel")
	self.grid:Dock(TOP)
	self.grid.PerformLayout = function(this, width, height)
		self:LayoutCards(this, width, height)
	end

	for _, skill in ipairs(ix.skills.GetSorted()) do
		local card = self.grid:Add("ixSkillCard")
		card:SetSkill(skill)

		self.cards[#self.cards + 1] = card
	end
end

function PANEL:LayoutCards(grid, width, height)
	local gap = 8
	local columns = width >= 900 and 3 or 2
	local cardWidth = math.floor((width - gap * (columns - 1)) / columns)
	local cardHeight = math.floor(cardWidth * 0.4)

	for i, card in ipairs(self.cards) do
		local column = (i - 1) % columns
		local row = math.floor((i - 1) / columns)

		card:SetSize(cardWidth, cardHeight)
		card:SetPos(column * (cardWidth + gap), row * (cardHeight + gap))
	end

	local rows = math.ceil(#self.cards / columns)
	local newHeight = math.max(rows * cardHeight + (rows - 1) * gap, 0)

	if (height != newHeight) then
		grid:SetTall(newHeight)
	end
end

function PANEL:PaintHeader(width, height)
	local character = GetCharacter()

	if (!character) then
		return
	end

	local accent = Accent()
	local titleHeight = draw.GetFontHeight("ixSkillsTitle")
	local smallHeight = draw.GetFontHeight("ixSkillsSmall")
	local total = character:GetSkillTotal()
	local maxTotal = ix.skills.GetMaxTotal()

	draw.SimpleText(L("skillsOf", character:GetName()), "ixSkillsTitle", 0, 0, color_white)
	draw.SimpleText(L("skillsCapReminder", maxTotal), "ixSkillsSmall", 0, titleHeight + 2, Color(220, 220, 220))
	draw.SimpleText(L("skillsTotal", total, maxTotal), "ixSkillsSmall", 0, titleHeight + smallHeight + 4,
		total >= maxTotal and Color(230, 70, 70) or accent)

	-- atributos actuales a la derecha (con potenciaciones temporales en verde)
	local x = width
	local boxHeight = height - 4
	local y = 2
	local attributes = ix.skills.GetSortedAttributes()

	for i = #attributes, 1, -1 do
		local key = attributes[i].key
		local attribute = attributes[i].attribute
		local boosts = character:GetBoost(key)
		local boost = 0

		if (istable(boosts)) then
			for _, amount in pairs(boosts) do
				boost = boost + amount
			end
		end

		local value = character:GetAttribute(key, 0)
		local valueText = tostring(math.Round(value - boost, 1))
		local boostText = boost != 0 and string.format(" %+d", math.Round(boost)) or ""
		local label = L(attribute.short or attribute.name):utf8upper()

		surface.SetFont("ixSkillsValue")
		local valueWidth = surface.GetTextSize(valueText)
		surface.SetFont("ixSkillsSmall")
		local labelWidth = surface.GetTextSize(label)
		local boostWidth = boostText != "" and surface.GetTextSize(boostText) or 0
		local boxWidth = math.max(labelWidth, valueWidth + boostWidth) + 24

		x = x - boxWidth

		surface.SetDrawColor(0, 0, 0, 120)
		surface.DrawRect(x, y, boxWidth, boxHeight)
		surface.SetDrawColor(255, 255, 255, 30)
		surface.DrawOutlinedRect(x, y, boxWidth, boxHeight)

		draw.SimpleText(label, "ixSkillsSmall", x + boxWidth * 0.5, y + 3, accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

		local valueX = x + (boxWidth - valueWidth - boostWidth) * 0.5

		draw.SimpleText(valueText, "ixSkillsValue", valueX, y + boxHeight - 2, color_white, TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM)

		if (boostText != "") then
			draw.SimpleText(boostText, "ixSkillsSmall", valueX + valueWidth, y + boxHeight - 4,
				boost > 0 and Color(90, 220, 90) or Color(230, 70, 70), TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
		end

		x = x - 6
	end
end

vgui.Register("ixSkillsMenu", PANEL, "Panel")

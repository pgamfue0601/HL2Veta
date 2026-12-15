
-- Selector de atributos para la creación de personaje.

local function Accent()
	return ix.skills and ix.skills.accent or Color(240, 190, 60)
end

-- Dibuja un triángulo (flecha) centrado en el rectángulo dado.
local function DrawArrow(x, y, w, h, bUp, color)
	draw.NoTexture()
	surface.SetDrawColor(color)

	if (bUp) then
		surface.DrawPoly({
			{x = x + w * 0.5, y = y},
			{x = x + w, y = y + h},
			{x = x, y = y + h}
		})
	else
		surface.DrawPoly({
			{x = x, y = y},
			{x = x + w, y = y},
			{x = x + w * 0.5, y = y + h}
		})
	end
end

--[[ Flecha arriba/abajo ]]
local ARROW = {}

function ARROW:Init()
	self:SetText("")
	self.bUp = true
end

function ARROW:SetUp(bUp)
	self.bUp = bUp
end

function ARROW:Paint(width, height)
	local color

	if (!self:IsEnabled()) then
		color = Color(255, 255, 255, 35)
	elseif (self:IsHovered()) then
		color = Accent()
	else
		color = Color(255, 255, 255, 220)
	end

	local arrowWidth = math.min(width, height * 1.6) * 0.55
	local arrowHeight = arrowWidth * 0.55

	DrawArrow((width - arrowWidth) * 0.5, (height - arrowHeight) * 0.5, arrowWidth, arrowHeight, self.bUp, color)

	return true
end

vgui.Register("ixAttributeArrow", ARROW, "DButton")

--[[ Fila de un atributo ]]
local ROW = {}

function ROW:Init()
	self.up = self:Add("ixAttributeArrow")
	self.up:SetUp(true)
	self.up.DoClick = function()
		self.selector:Change(self.key, 1)
	end

	self.down = self:Add("ixAttributeArrow")
	self.down:SetUp(false)
	self.down.DoClick = function()
		self.selector:Change(self.key, -1)
	end
end

function ROW:Setup(selector, key, attribute)
	self.selector = selector
	self.key = key
	self.attribute = attribute

	self.name = L(attribute.name):utf8upper()
	self.abbreviation = L(attribute.short or attribute.name):utf8upper()

	local major, minor = ix.skills.GetAttributeSkills(key)

	self.majorText = L("attrMajorBoost", ix.skills.FormatNumber(ix.config.Get("skillMajorLevels", 2)), ix.skills.JoinNames(major))
	self.minorText = #minor > 0
		and L("attrMinorBoost", ix.skills.FormatNumber(ix.config.Get("skillMinorLevels", 1)), ix.skills.JoinNames(minor))
		or ""

	if (attribute.icon) then
		local material = Material(attribute.icon, "smooth mips")

		if (!material:IsError()) then
			self.icon = material
		end
	end

	self:SetTooltip(L(attribute.description))
end

function ROW:GetValue()
	return self.selector.payload.attributes[self.key] or 0
end

function ROW:OnMouseWheeled(delta)
	self.selector:Change(self.key, delta > 0 and 1 or -1)
	return true
end

function ROW:PerformLayout(width, height)
	local buttonHeight = math.floor(height * 0.3)
	local buttonWidth = math.floor(buttonHeight * 2)
	local x = width - buttonWidth - math.floor(height * 0.15)

	self.up:SetSize(buttonWidth, buttonHeight)
	self.up:SetPos(x, 0)

	self.down:SetSize(buttonWidth, buttonHeight)
	self.down:SetPos(x, height - buttonHeight)

	self.valueX = x + buttonWidth * 0.5
end

function ROW:Paint(width, height)
	local accent = Accent()

	surface.SetDrawColor(0, 0, 0, 120)
	surface.DrawRect(0, 0, width, height)

	surface.SetDrawColor(255, 255, 255, 18)
	surface.DrawRect(0, height - 1, width, 1)

	-- icono o insignia con la abreviatura
	local padding = math.floor(height * 0.18)
	local badge = height - padding * 2

	if (self.icon) then
		surface.SetDrawColor(255, 255, 255)
		surface.SetMaterial(self.icon)
		surface.DrawTexturedRect(padding, padding, badge, badge)
	else
		draw.RoundedBox(4, padding, padding, badge, badge, ColorAlpha(accent, 30))
		surface.SetDrawColor(accent)
		surface.DrawOutlinedRect(padding, padding, badge, badge)
		draw.SimpleText(self.abbreviation, "ixSkillsName", padding + badge * 0.5, padding + badge * 0.5, accent,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	-- nombre y a qué habilidades afecta
	local x = padding * 2 + badge
	local nameHeight = draw.GetFontHeight("ixSkillsName")
	local textHeight = draw.GetFontHeight("ixSkillsText")
	local y = (height - nameHeight - textHeight * 2) * 0.5

	draw.SimpleText(self.name, "ixSkillsName", x, y, accent)
	draw.SimpleText(self.majorText, "ixSkillsText", x, y + nameHeight, color_white)
	draw.SimpleText(self.minorText, "ixSkillsText", x, y + nameHeight + textHeight, Color(200, 200, 200))

	-- valor
	draw.SimpleText(tostring(self:GetValue()), "ixSkillsValue", self.valueX or (width - 30), height * 0.5, color_white,
		TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

vgui.Register("ixAttributeRow", ROW, "Panel")

--[[ Selector completo ]]
local PANEL = {}

function PANEL:Init()
	self.rows = {}
	self.maximum = 0

	self.header = self:Add("Panel")
	self.header:Dock(TOP)
	self.header:SetTall(draw.GetFontHeight("ixSkillsName") + 10)
	self.header.Paint = function(_, width, height)
		draw.SimpleText(L("attrSelection"):utf8upper(), "ixSkillsText", 0, height * 0.5, Color(255, 255, 255, 200),
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local remaining = self:GetRemaining()

		draw.SimpleText(L("attrPointsRemaining", remaining):utf8upper(), "ixSkillsName", width, height * 0.5,
			remaining > 0 and Accent() or color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
end

function PANEL:Setup(payload, maximum)
	self.payload = payload
	self.maximum = maximum

	payload.attributes = {}

	local rowHeight = math.max(ScreenScale(24), 74)

	for _, v in ipairs(ix.skills.GetSortedAttributes()) do
		payload.attributes[v.key] = 0

		local row = self:Add("ixAttributeRow")
		row:Dock(TOP)
		row:DockMargin(0, 0, 0, 2)
		row:SetTall(rowHeight)
		row:Setup(self, v.key, v.attribute)

		self.rows[#self.rows + 1] = row
	end

	self.note = self:Add("DLabel")
	self.note:Dock(TOP)
	self.note:DockMargin(0, 6, 0, 0)
	self.note:SetFont("ixSkillsSmall")
	self.note:SetTextColor(Accent())
	self.note:SetText("(!) " .. L("attrPermanentNote"))
	self.note:SetWrap(true)
	self.note:SetAutoStretchVertical(true)

	self:UpdateButtons()
	self:InvalidateLayout(true)
end

function PANEL:GetSpent()
	local spent = 0

	for _, value in pairs(self.payload and self.payload.attributes or {}) do
		spent = spent + value
	end

	return spent
end

function PANEL:GetRemaining()
	return self.maximum - self:GetSpent()
end

function PANEL:GetLimit(key)
	local attribute = ix.attributes.list[key]

	if (!attribute or attribute.noStartBonus) then
		return 0
	end

	return attribute.maxValue or ix.config.Get("maxAttributes", 100)
end

function PANEL:Change(key, delta)
	local current = self.payload.attributes[key] or 0
	local new = current + delta

	if (new < 0 or new > self:GetLimit(key) or (delta > 0 and self:GetRemaining() < delta)) then
		return
	end

	self.payload.attributes[key] = new

	LocalPlayer():EmitSound("Helix.Press")
	self:UpdateButtons()
end

function PANEL:UpdateButtons()
	local remaining = self:GetRemaining()

	for _, row in ipairs(self.rows) do
		local value = row:GetValue()

		row.up:SetEnabled(remaining > 0 and value < self:GetLimit(row.key))
		row.down:SetEnabled(value > 0)
	end
end

function PANEL:PerformLayout(width, height)
	local total = self.header:GetTall()

	for _, row in ipairs(self.rows) do
		total = total + row:GetTall() + 2
	end

	if (IsValid(self.note)) then
		total = total + self.note:GetTall() + 6
	end

	if (height != total) then
		self:SetTall(total)
	end
end

vgui.Register("ixAttributeSelector", PANEL, "Panel")

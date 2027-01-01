
-- Ventana que ve el jugador al elegir una interacción: qué es, qué habilidad usa y cómo de difícil es.
-- La tirada no se hace aquí: "Intentar" solo pide al servidor que la haga.

local PANEL = {}
local BaseClass = baseclass.Get("DFrame")

local CLOSE_DISTANCE = 192

function PANEL:Init()
	ix.gui.skillCheckPrompt = self

	self:SetSize(math.max(ScrW() * 0.24, 380), 100)
	self:SetTitle("")
	self:ShowCloseButton(false)
	self:SetDraggable(false)
	self:DockPadding(16, 14, 16, 14)
	self:MakePopup()

	self.title = self:Add("DLabel")
	self.title:SetFont("ixMediumFont")
	self.title:SetTextColor(ix.config.Get("color"))
	self.title:Dock(TOP)
	self.title:SetContentAlignment(4)

	self.description = self:Add("DLabel")
	self.description:SetFont("ixSmallFont")
	self.description:SetWrap(true)
	self.description:SetAutoStretchVertical(true)
	self.description:Dock(TOP)
	self.description:DockMargin(0, 6, 0, 8)

	self.rows = self:Add("Panel")
	self.rows:Dock(TOP)

	self.buttons = self:Add("Panel")
	self.buttons:Dock(TOP)
	self.buttons:DockMargin(0, 10, 0, 0)
	self.buttons:SetTall(34)

	self.attempt = self.buttons:Add("DButton")
	self.attempt:SetFont("ixMenuButtonFontSmall")
	self.attempt:SetText(L("scAttempt"))
	self.attempt:Dock(LEFT)
	self.attempt.DoClick = function()
		if (self.entry and IsValid(self.entity)) then
			ix.skillcheck.Attempt(self.entry.id, self.entity)
		end

		self:Remove()
	end

	self.cancel = self.buttons:Add("DButton")
	self.cancel:SetFont("ixMenuButtonFontSmall")
	self.cancel:SetText(L("scCancel"))
	self.cancel:Dock(RIGHT)
	self.cancel.DoClick = function()
		self:Remove()
	end
end

function PANEL:AddRow(label, value, color)
	local row = self.rows:Add("Panel")
	row:Dock(TOP)
	row:SetTall(22)

	local left = row:Add("DLabel")
	left:SetFont("ixSmallFont")
	left:SetText(label)
	left:SetTextColor(Color(200, 200, 200))
	left:SizeToContents()
	left:Dock(LEFT)

	local right = row:Add("DLabel")
	right:SetFont("ixSmallBoldFont")
	right:SetText(value)
	right:SetTextColor(color or color_white)
	right:SetContentAlignment(6)
	right:Dock(FILL)

	return row
end

-- Probabilidad de éxito con el dado y las reglas actuales (críticos y pifias incluidos).
local function GetChance(modifier, difficulty)
	local sides = math.max(math.floor(ix.config.Get("skillCheckDice", 100)), 2)
	local successes = 0

	for roll = 1, sides do
		if (ix.skillcheck.Evaluate(roll, modifier, difficulty).success) then
			successes = successes + 1
		end
	end

	return successes / sides
end

function PANEL:Setup(entry, entity)
	self.entry = entry
	self.entity = entity
	self:Refresh()
end

function PANEL:Refresh()
	local entry = self.entry and ix.skillcheck.public[self.entry.id]

	-- la interacción se ha desactivado o borrado mientras la ventana estaba abierta
	if (!entry) then
		self:Remove()
		return
	end

	self.entry = entry
	self.rows:Clear()

	local character = LocalPlayer():GetCharacter()
	local modifier = character and ix.skills and ix.skills.GetModifier(character, entry.skill) or 0

	self.title:SetText(entry.name)
	self.title:SizeToContents()
	self.description:SetText(entry.description != "" and entry.description or "")
	self.description:SetVisible(entry.description != "")

	self:AddRow(L("scSkill"), ix.skillcheck.GetSkillName(entry.skill))
	self:AddRow(L("scYourModifier"), "+" .. modifier)

	if (entry.difficulty) then
		local chance = GetChance(modifier, entry.difficulty)
		local color = chance >= 0.66 and Color(140, 220, 140) or (chance >= 0.33 and Color(230, 200, 110) or Color(230, 120, 100))

		self:AddRow(L("scDifficulty"), tostring(entry.difficulty))
		self:AddRow(L("scChance"), math.Round(chance * 100) .. "%", color)
	end

	if ((entry.duration or 0) > 0) then
		self:AddRow(L("scDuration"), L("scSeconds", entry.duration))
	end

	if (entry.requiredItem) then
		local item = ix.item.list[entry.requiredItem]
		local bHas = character and character:GetInventory() and character:GetInventory():HasItem(entry.requiredItem)

		self:AddRow(L("scRequiredItem"), item and L(item.name) or entry.requiredItem,
			bHas and Color(140, 220, 140) or Color(230, 120, 100))
	end

	self.rows:SetTall(#self.rows:GetChildren() * 22)
	self:InvalidateLayout(true)
end

function PANEL:PerformLayout(width, height)
	BaseClass.PerformLayout(self, width, height)

	local buttonWidth = (width - 16 * 2 - 10) * 0.5

	if (IsValid(self.attempt)) then
		self.attempt:SetWide(buttonWidth)
		self.cancel:SetWide(buttonWidth)
	end

	self:SizeToChildren(false, true)
	self:SetTall(self:GetTall() + 14)
	self:SetPos((ScrW() - width) * 0.5, ScrH() * 0.62 - self:GetTall() * 0.5)
end

function PANEL:Think()
	local client = LocalPlayer()

	if (!IsValid(self.entity) or !client:Alive() or
		client:EyePos():Distance(self.entity:NearestPoint(client:EyePos())) > CLOSE_DISTANCE) then
		self:Remove()
		return
	end

	if (input.IsKeyDown(KEY_ESCAPE)) then
		gui.HideGameUI()
		self:Remove()
	end
end

function PANEL:OnRemove()
	if (ix.gui.skillCheckPrompt == self) then
		ix.gui.skillCheckPrompt = nil
	end
end

vgui.Register("ixSkillCheckPrompt", PANEL, "DFrame")

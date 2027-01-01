
--[[
	Editor de interacciones (solo administradores con el permiso "Helix - Manage Skill Checks").
	Todo lo que se envía desde aquí lo vuelve a validar el servidor.
]]

local ROW_LABEL = 18
local ROW_CONTROL = 26
local SPACING = 6

local function Accent()
	return ix.config.Get("color")
end

-- Panel que crece con su contenido (hijos en Dock TOP).
local function AutoPanel(parent, padding)
	local panel = parent:Add("Panel")
	panel:Dock(TOP)
	panel.padding = padding or 0
	panel.PerformLayout = function(this)
		this:SizeToChildren(false, true)
		this:SetTall(this:GetTall() + this.padding)
	end

	return panel
end

local function Label(parent, text, font, color)
	local label = parent:Add("DLabel")
	label:SetFont(font or "ixSmallFont")
	label:SetText(text)
	label:SetTextColor(color or color_white)
	label:SizeToContents()

	return label
end

--[[ Buscador de objetos ]]

function ix.skillcheck.OpenItemPicker(callback)
	local frame = vgui.Create("DFrame")
	frame:SetSize(420, 480)
	frame:Center()
	frame:SetTitle(L("scParamItem"))
	frame:MakePopup()

	local search = frame:Add("DTextEntry")
	search:Dock(TOP)
	search:SetPlaceholderText("...")
	search:DockMargin(0, 0, 0, 4)

	local list = frame:Add("DListView")
	list:Dock(FILL)
	list:SetMultiSelect(false)
	list:AddColumn(L("scName"))
	list:AddColumn("ID")

	local items = {}

	for uniqueID, item in pairs(ix.item.list) do
		if (!item.isBase) then
			items[#items + 1] = {uniqueID, L(item.name or uniqueID)}
		end
	end

	table.sort(items, function(a, b)
		return a[2] < b[2]
	end)

	local function Fill(filter)
		list:Clear()
		filter = string.lower(filter or "")

		for _, item in ipairs(items) do
			if (filter == "" or string.find(string.lower(item[2]), filter, 1, true) or string.find(item[1], filter, 1, true)) then
				list:AddLine(item[2], item[1])
			end
		end
	end

	search.OnChange = function(this)
		Fill(this:GetValue())
	end

	list.DoDoubleClick = function(this, index, line)
		callback(line:GetColumnText(2))
		frame:Remove()
	end

	Fill()

	return frame
end

--[[ Editor ]]

local PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.skillCheckEditor)) then
		ix.gui.skillCheckEditor:Remove()
	end

	ix.gui.skillCheckEditor = self

	self.interactions = {}
	self.order = {}
	self.pickCallbacks = {}
	self.tagCounter = 0

	self:SetSize(math.min(ScrW() * 0.75, 1280), ScrH() * 0.82)
	self:Center()
	self:SetTitle(L("scEditorTitle"))
	self:SetSizable(true)
	self:SetMinWidth(760)
	self:SetMinHeight(480)
	self:MakePopup()

	-- lista de la izquierda
	local side = self:Add("Panel")
	side:Dock(LEFT)
	side:SetWide(280)
	side:DockMargin(0, 0, 8, 0)

	local sideButtons = side:Add("Panel")
	sideButtons:Dock(BOTTOM)
	sideButtons:SetTall(30)
	sideButtons:DockMargin(0, 6, 0, 0)

	self.newButton = sideButtons:Add("DButton")
	self.newButton:SetText(L("scNew"))
	self.newButton:Dock(LEFT)
	self.newButton:SetWide(90)
	self.newButton.DoClick = function()
		self:ConfirmDiscard(function()
			self:Edit(nil)
		end)
	end

	self.duplicateButton = sideButtons:Add("DButton")
	self.duplicateButton:SetText(L("scDuplicate"))
	self.duplicateButton:Dock(LEFT)
	self.duplicateButton:DockMargin(4, 0, 0, 0)
	self.duplicateButton:SetWide(90)
	self.duplicateButton.DoClick = function()
		if (!self.current) then
			return
		end

		local copy = table.Copy(self.current)
		copy.id = 0
		copy.name = string.sub(copy.name .. " (2)", 1, 64)

		-- la copia tiene su propio elemento, que aparece donde mires al guardarla
		if (copy.element.kind == "spawned") then
			copy.element.place = nil
			copy.element.aim = true
		end

		self:Edit(copy, true)
	end

	self.deleteButton = sideButtons:Add("DButton")
	self.deleteButton:SetText(L("scDelete"))
	self.deleteButton:Dock(FILL)
	self.deleteButton:DockMargin(4, 0, 0, 0)
	self.deleteButton.DoClick = function()
		local current = self.current

		if (!current or (current.id or 0) == 0) then
			return
		end

		Derma_Query(L("scDeleteConfirm", current.name), L("scEditorTitle"), L("scYes"), function()
			net.Start("ixSkillCheckDelete")
				net.WriteUInt(current.id, 32)
			net.SendToServer()

			self.current = nil
			self.dirty = false
			self:BuildForm()
		end, L("scNo"))
	end

	self.list = side:Add("DScrollPanel")
	self.list:Dock(FILL)
	self.list.Paint = function(this, width, height)
		surface.SetDrawColor(0, 0, 0, 90)
		surface.DrawRect(0, 0, width, height)
	end

	-- formulario de la derecha
	local bottom = self:Add("Panel")
	bottom:Dock(BOTTOM)
	bottom:SetTall(34)
	bottom:DockMargin(0, 6, 0, 0)

	self.saveButton = bottom:Add("DButton")
	self.saveButton:SetText(L("scSave"))
	self.saveButton:SetFont("ixMenuButtonFontSmall")
	self.saveButton:Dock(RIGHT)
	self.saveButton:SetWide(160)
	self.saveButton.DoClick = function()
		self:Save()
	end

	self.teleportButton = bottom:Add("DButton")
	self.teleportButton:SetText(L("scTeleport"))
	self.teleportButton:Dock(RIGHT)
	self.teleportButton:DockMargin(0, 0, 6, 0)
	self.teleportButton:SetWide(80)
	self.teleportButton.DoClick = function()
		if (self.current and (self.current.id or 0) > 0) then
			net.Start("ixSkillCheckTeleport")
				net.WriteUInt(self.current.id, 32)
			net.SendToServer()
		end
	end

	self.status = bottom:Add("DLabel")
	self.status:SetFont("ixSmallFont")
	self.status:SetText("")
	self.status:Dock(FILL)

	self.form = self:Add("DScrollPanel")
	self.form:Dock(FILL)

	self:BuildForm()
end

function PANEL:OnRemove()
	self:StopPick()

	net.Start("ixSkillCheckEditorClose")
	net.SendToServer()

	if (ix.gui.skillCheckEditor == self) then
		ix.gui.skillCheckEditor = nil
	end
end

--[[ Datos ]]

function PANEL:SetInteractions(list)
	self.interactions = {}
	self.order = {}

	for _, interaction in ipairs(list) do
		self.interactions[interaction.id] = interaction
		self.order[#self.order + 1] = interaction.id
	end

	self:BuildList()

	-- si no hay cambios pendientes, se recarga la que está abierta (p. ej. tras moverla con la pistola física)
	if (self.current and !self.dirty and (self.current.id or 0) > 0) then
		local fresh = self.interactions[self.current.id]

		if (fresh) then
			self:Edit(fresh)
		else
			self.current = nil
			self:BuildForm()
		end
	end
end

function PANEL:NewInteraction()
	local skills = ix.skills and ix.skills.GetSorted() or {}

	return {
		id = 0,
		name = "",
		description = "",
		enabled = true,
		skill = skills[1] and skills[1].uniqueID or "",
		difficulty = 50,
		duration = 5,
		cooldown = 0,
		cooldownPerPlayer = false,
		requiredItem = "",
		actionText = "",
		blockUse = false,
		element = {kind = "none"},
		results = {success = {}, failure = {}, fumble = {}}
	}
end

function PANEL:Edit(interaction, bDirty)
	self.current = interaction and table.Copy(interaction) or self:NewInteraction()
	self.current.results = self.current.results or {}

	for _, key in ipairs(ix.skillcheck.RESULT_KEYS) do
		self.current.results[key] = self.current.results[key] or {}
	end

	self.dirty = bDirty == true

	self:BuildList()
	self:BuildForm()
end

function PANEL:SetDirty()
	self.dirty = true
	self:UpdateStatus()
end

function PANEL:UpdateStatus()
	if (!IsValid(self.status)) then
		return
	end

	if (!self.current) then
		self.status:SetText("")
		return
	end

	local text = (self.current.id or 0) > 0 and ("#" .. self.current.id) or L("scNew")

	if (self.dirty) then
		text = text .. "  " .. L("scUnsaved")
	end

	self.status:SetText(text)
	self.status:SetTextColor(self.dirty and Color(240, 200, 110) or color_white)
end

function PANEL:ConfirmDiscard(callback)
	if (!self.dirty) then
		return callback()
	end

	Derma_Query(L("scUnsaved"), L("scEditorTitle"), L("scYes"), callback, L("scNo"))
end

function PANEL:Save()
	if (!self.current) then
		return
	end

	net.Start("ixSkillCheckSave")
		net.WriteUInt(self.current.id or 0, 32)
		ix.skillcheck.WriteTable(self.current)
	net.SendToServer()
end

function PANEL:OnSaved(id)
	self.dirty = false

	if (self.interactions[id]) then
		self:Edit(self.interactions[id])
	end
end

--[[ Lista ]]

function PANEL:BuildList()
	self.list:Clear()

	for _, id in ipairs(self.order) do
		local interaction = self.interactions[id]
		local button = self.list:Add("DButton")
		button:Dock(TOP)
		button:SetTall(30)
		button:SetText("")
		button:DockMargin(0, 0, 0, 1)
		button.Paint = function(this, width, height)
			local selected = self.current and self.current.id == id

			surface.SetDrawColor(selected and Accent() or Color(40, 40, 40, this:IsHovered() and 200 or 120))
			surface.DrawRect(0, 0, width, height)

			local color = interaction.enabled and color_white or Color(150, 150, 150)

			draw.SimpleText("#" .. id .. "  " .. interaction.name, "ixSmallFont", 8, height * 0.5, color,
				TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			if (!interaction.bound) then
				draw.SimpleText("!", "ixSmallBoldFont", width - 10, height * 0.5, Color(240, 90, 80),
					TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end

			return true
		end
		button.DoClick = function()
			if (self.current and self.current.id == id) then
				return
			end

			self:ConfirmDiscard(function()
				self:Edit(self.interactions[id])
			end)
		end
	end
end

--[[ Campos ]]

function PANEL:Field(parent, label, height)
	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:DockMargin(0, 0, 0, SPACING)
	row:SetTall(ROW_LABEL + (height or ROW_CONTROL))

	local text = Label(row, label, "ixSmallFont", Color(200, 200, 200))
	text:Dock(TOP)
	text:SetTall(ROW_LABEL)

	return row
end

function PANEL:TextField(parent, label, value, onChange, maxLength, bMultiline)
	local row = self:Field(parent, label, bMultiline and 64 or nil)

	local entry = row:Add("DTextEntry")
	entry:Dock(FILL)
	entry:SetMultiline(bMultiline == true)
	entry:SetValue(value or "")
	entry:SetUpdateOnType(true)
	entry.OnValueChange = function(this, text)
		if (maxLength and #text > maxLength) then
			text = string.sub(text, 1, maxLength)
		end

		onChange(text)
		self:SetDirty()
	end

	return entry, row
end

function PANEL:NumberField(parent, label, value, min, max, decimals, onChange)
	local row = self:Field(parent, label)

	local wang = row:Add("DNumberWang")
	wang:Dock(LEFT)
	wang:SetWide(140)
	wang:SetDecimals(decimals or 0)
	wang:SetMinMax(min, max)
	wang:SetValue(value or 0)
	wang.OnValueChanged = function(this, number)
		number = math.Clamp(tonumber(number) or 0, min, max)
		onChange(decimals and decimals > 0 and math.Round(number, decimals) or math.Round(number))
		self:SetDirty()
	end

	return wang, row
end

function PANEL:CheckField(parent, label, value, onChange)
	local check = parent:Add("DCheckBoxLabel")
	check:Dock(TOP)
	check:DockMargin(0, 0, 0, SPACING)
	check:SetText(label)
	check:SetFont("ixSmallFont")
	check:SetValue(value == true)
	check.OnChange = function(this, bValue)
		onChange(bValue)
		self:SetDirty()
	end

	return check
end

-- options = {{valor, texto}, ...}
function PANEL:ComboField(parent, label, options, selected, onChange)
	local row = self:Field(parent, label)

	local combo = row:Add("DComboBox")
	combo:Dock(LEFT)
	combo:SetWide(300)
	combo:SetSortItems(false)

	for _, option in ipairs(options) do
		combo:AddChoice(option[2], option[1], option[1] == selected)
	end

	combo.OnSelect = function(this, index, text, data)
		onChange(data)
		self:SetDirty()
	end

	return combo, row
end

function PANEL:ItemField(parent, label, value, onChange)
	local row = self:Field(parent, label)

	local entry = row:Add("DTextEntry")
	entry:Dock(LEFT)
	entry:SetWide(220)
	entry:SetValue(value or "")
	entry:SetUpdateOnType(true)

	local browse = row:Add("DButton")
	browse:Dock(LEFT)
	browse:DockMargin(4, 0, 0, 0)
	browse:SetWide(32)
	browse:SetText("...")

	local info = row:Add("DLabel")
	info:Dock(FILL)
	info:DockMargin(8, 0, 0, 0)
	info:SetFont("ixSmallFont")

	local function Update(text)
		local item = ix.item.list[text]

		if (text == "") then
			info:SetText(L("scNone"))
			info:SetTextColor(Color(160, 160, 160))
		elseif (item) then
			info:SetText(L(item.name or text))
			info:SetTextColor(Color(140, 220, 140))
		else
			info:SetText("?")
			info:SetTextColor(Color(240, 100, 90))
		end
	end

	entry.OnValueChange = function(this, text)
		text = string.Trim(text)
		Update(text)
		onChange(text)
		self:SetDirty()
	end

	browse.DoClick = function()
		ix.skillcheck.OpenItemPicker(function(uniqueID)
			if (IsValid(entry)) then
				entry:SetValue(uniqueID)
				entry:OnValueChange(uniqueID)
			end
		end)
	end

	Update(value or "")

	return entry, row
end

function PANEL:SoundField(parent, label, value, onChange)
	local row = self:Field(parent, label)

	local entry = row:Add("DTextEntry")
	entry:Dock(FILL)
	entry:SetValue(value or "")
	entry:SetUpdateOnType(true)
	entry.OnValueChange = function(this, text)
		onChange(string.Trim(text))
		self:SetDirty()
	end

	local play = row:Add("DButton")
	play:Dock(RIGHT)
	play:DockMargin(4, 0, 0, 0)
	play:SetWide(40)
	play:SetText(">")
	play.DoClick = function()
		local path = string.Trim(entry:GetValue())

		if (path != "") then
			surface.PlaySound(path)
		end
	end

	return entry, row
end

function PANEL:ModelField(parent, label, value, onChange)
	local row = self:Field(parent, label)

	local entry = row:Add("DTextEntry")
	entry:Dock(FILL)
	entry:SetValue(value or "")
	entry:SetUpdateOnType(true)

	local info = row:Add("DLabel")
	info:Dock(RIGHT)
	info:SetWide(24)
	info:SetFont("ixSmallBoldFont")
	info:SetContentAlignment(5)

	local function Update(text)
		local bValid = text != "" and util.IsValidModel(text)

		info:SetText(bValid and "✓" or "✗")
		info:SetTextColor(bValid and Color(140, 220, 140) or Color(240, 100, 90))
	end

	entry.OnValueChange = function(this, text)
		text = string.lower(string.Trim(text))
		Update(text)
		onChange(text)
		self:SetDirty()
	end

	Update(value or "")

	return entry, row
end

function PANEL:GetInteractionLabel(id)
	local interaction = self.interactions[id]
	return interaction and ("#" .. id .. " " .. interaction.name) or ("#" .. tostring(id))
end

function PANEL:GetTargetText(ref)
	if (!istable(ref) or ref.kind == "element" or ref.kind == nil) then
		return L("scTargetElement")
	elseif (ref.kind == "map") then
		return L("scTargetMap", ref.label or ("#" .. tostring(ref.mapID)))
	elseif (ref.kind == "interaction") then
		return L("scTargetInteraction", self:GetInteractionLabel(ref.id))
	end

	return "?"
end

function PANEL:TargetField(parent, label, value, onChange)
	local row = self:Field(parent, label)

	local info = row:Add("DLabel")
	info:Dock(FILL)
	info:SetFont("ixSmallFont")
	info:SetText(self:GetTargetText(value))

	local aim = row:Add("DButton")
	aim:Dock(RIGHT)
	aim:DockMargin(4, 0, 0, 0)
	aim:SetWide(80)
	aim:SetText(L("scUseAim"))

	local own = row:Add("DButton")
	own:Dock(RIGHT)
	own:SetWide(140)
	own:SetText(L("scTargetElement"))

	own.DoClick = function()
		onChange({kind = "element"})
		info:SetText(self:GetTargetText({kind = "element"}))
		self:SetDirty()
	end

	aim.DoClick = function()
		self:StartPick("target", function(result)
			onChange(result)

			if (IsValid(info)) then
				info:SetText(self:GetTargetText(result))
			end

			self:SetDirty()
		end)
	end

	return info, row
end

function PANEL:InteractionField(parent, label, value, onChange)
	local options = {{0, L("scThisInteraction")}}

	for _, id in ipairs(self.order) do
		if (!self.current or id != self.current.id) then
			options[#options + 1] = {id, self:GetInteractionLabel(id)}
		end
	end

	return self:ComboField(parent, label, options, value or 0, onChange)
end

function PANEL:Header(parent, text)
	local header = parent:Add("DLabel")
	header:Dock(TOP)
	header:DockMargin(0, 10, 0, 6)
	header:SetFont("ixMediumFont")
	header:SetText(text)
	header:SetTextColor(Accent())
	header:SizeToContents()

	return header
end

--[[ Selección apuntando ]]

function PANEL:StartPick(mode, callback)
	self.tagCounter = self.tagCounter + 1

	local tag = tostring(self.tagCounter)

	self.pickCallbacks[tag] = callback
	self:SetVisible(false)

	hook.Add("PlayerBindPress", "ixSkillCheckPick", function(client, bind, pressed)
		if (!pressed) then
			return
		end

		if (bind:find("+attack2", 1, true)) then
			self:StopPick()
			return true
		elseif (bind:find("+attack", 1, true)) then
			ix.skillcheck.RequestPick(mode, tag)
			self:StopPick()
			return true
		end
	end)

	hook.Add("HUDPaint", "ixSkillCheckPick", function()
		local x, y = ScrW() * 0.5, ScrH() * 0.5

		surface.SetDrawColor(Accent())
		surface.DrawRect(x - 10, y, 21, 1)
		surface.DrawRect(x, y - 10, 1, 21)

		local text = mode == "place" and L("scElementPlace") or (mode == "target" and L("scParamTarget") or L("scElementPick"))

		draw.SimpleTextOutlined(text .. "  —  LMB / RMB: " .. L("scCancel"), "ixMediumFont", x, y + 40,
			color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, color_black)
	end)
end

function PANEL:StopPick()
	hook.Remove("PlayerBindPress", "ixSkillCheckPick")
	hook.Remove("HUDPaint", "ixSkillCheckPick")

	if (IsValid(self) and !self:IsVisible()) then
		self:SetVisible(true)
		self:MakePopup()
	end
end

function PANEL:OnPicked(mode, tag, result)
	local callback = self.pickCallbacks[tag]
	self.pickCallbacks[tag] = nil

	if (callback) then
		callback(result)
	end
end

--[[ Elemento ]]

function PANEL:ApplyPickedElement(result)
	local element = self.current.element
	local preset = element.kind == "spawned" and element.preset or "point"
	local effect = element.kind == "spawned" and element.effect or "none"

	if (result.kind == "map") then
		self.current.element = {kind = "map", mapID = result.mapID, class = result.class, model = result.model,
			label = result.label}
	elseif (result.kind == "link") then
		self.current.element = {kind = "link", id = result.id}
	elseif (result.kind == "spawned") then
		-- aim: se copia un objeto y el elemento aparece donde mires al guardar
		-- place: "Colocar donde apunto", la posición ya viene elegida
		self.current.element = {
			kind = "spawned",
			preset = result.preset or preset,
			model = result.model or element.model or "",
			effect = result.effect or effect,
			skin = result.skin or element.skin or 0,
			pos = result.pos,
			ang = result.ang,
			snap = result.snap,
			place = result.aim != true,
			aim = result.aim == true
		}
	end

	self:SetDirty()
	self:BuildElement()
end

function PANEL:GetElementText(element)
	if (element.kind == "map") then
		return L("scKindMap") .. ": " .. (element.label or ("#" .. tostring(element.mapID)))
	elseif (element.kind == "link") then
		return L("scKindLink") .. ": " .. self:GetInteractionLabel(element.id)
	elseif (element.kind == "spawned") then
		local preset = ix.skillcheck.presets[element.preset]
		local name = preset and L(preset.name) or tostring(element.preset)

		if (preset and preset.custom) then
			name = name .. " (" .. (element.model or "") .. ")"
		end

		if (element.aim) then
			return L("scKindSpawned") .. ": " .. name .. "  " .. L("scElementAimPos")
		end

		local pos = ix.skillcheck.TableToVector(element.pos)

		return L("scKindSpawned") .. ": " .. name .. string.format("  [%d, %d, %d]", pos.x, pos.y, pos.z)
	end

	return L("scElementNone")
end

function PANEL:BuildElement()
	local parent = self.elementPanel

	if (!IsValid(parent)) then
		return
	end

	parent:Clear()

	local element = self.current.element
	local info = Label(parent, self:GetElementText(element), "ixSmallBoldFont",
		element.kind == "none" and Color(240, 120, 100) or color_white)
	info:Dock(TOP)
	info:DockMargin(0, 0, 0, SPACING)

	local buttons = parent:Add("Panel")
	buttons:Dock(TOP)
	buttons:SetTall(ROW_CONTROL)
	buttons:DockMargin(0, 0, 0, SPACING)

	local pick = buttons:Add("DButton")
	pick:Dock(LEFT)
	pick:SetWide(200)
	pick:SetText(L("scElementPick"))
	pick.DoClick = function()
		self:StartPick("element", function(result)
			self:ApplyPickedElement(result)
		end)
	end

	local place = buttons:Add("DButton")
	place:Dock(LEFT)
	place:DockMargin(6, 0, 0, 0)
	place:SetWide(200)
	place:SetText(L("scElementPlace"))
	place.DoClick = function()
		self:StartPick("place", function(result)
			self:ApplyPickedElement(result)
		end)
	end

	-- pegar directamente la ruta de un modelo: igual que apuntar a un objeto, aparece donde mires al guardar
	local modelRow = self:Field(parent, L("scElementModelPath"))

	local modelEntry = modelRow:Add("DTextEntry")
	modelEntry:Dock(FILL)
	modelEntry:SetPlaceholderText("models/props_c17/oildrum001.mdl")

	local modelInfo = modelRow:Add("DLabel")
	modelInfo:Dock(RIGHT)
	modelInfo:SetWide(24)
	modelInfo:SetFont("ixSmallBoldFont")
	modelInfo:SetContentAlignment(5)
	modelInfo:SetText("")

	local modelButton = modelRow:Add("DButton")
	modelButton:Dock(RIGHT)
	modelButton:DockMargin(4, 0, 4, 0)
	modelButton:SetWide(120)
	modelButton:SetText(L("scElementUseModel"))
	modelButton:SetEnabled(false)

	local function CleanPath(text)
		-- admite rutas con comillas o barras invertidas, tal y como se copian de la consola o del menú Q
		text = string.lower(string.Trim(text or "")):gsub("\\", "/"):gsub("^[\"']+", ""):gsub("[\"']+$", "")
		return string.Trim(text)
	end

	modelEntry:SetUpdateOnType(true)
	modelEntry.OnValueChange = function(this, text)
		local path = CleanPath(text)
		local bValid = path:find("^models/.+%.mdl$") != nil and util.IsValidModel(path)

		modelInfo:SetText(path == "" and "" or (bValid and "✓" or "✗"))
		modelInfo:SetTextColor(bValid and Color(140, 220, 140) or Color(240, 100, 90))
		modelButton:SetEnabled(bValid)
	end

	local function UseModel()
		local path = CleanPath(modelEntry:GetValue())

		if (!path:find("^models/.+%.mdl$") or !util.IsValidModel(path)) then
			return
		end

		self:ApplyPickedElement({kind = "spawned", preset = "custom", model = path, skin = 0, aim = true})
	end

	modelButton.DoClick = UseModel
	modelEntry.OnEnter = UseModel

	-- compartir el elemento de otra interacción (varias opciones en el mismo objeto)
	local linkOptions = {{0, L("scNone")}}

	for _, id in ipairs(self.order) do
		local other = self.interactions[id]

		if (id != self.current.id and other.element and (other.element.kind == "map" or other.element.kind == "spawned")) then
			linkOptions[#linkOptions + 1] = {id, self:GetInteractionLabel(id)}
		end
	end

	self:ComboField(parent, L("scKindLink"), linkOptions, element.kind == "link" and element.id or 0, function(id)
		if (id and id > 0) then
			self.current.element = {kind = "link", id = id}
		elseif (self.current.element.kind == "link") then
			self.current.element = {kind = "none"}
		end

		self:BuildElement()
	end)

	if (element.kind != "spawned") then
		return
	end

	local presetOptions = {}

	for _, id in ipairs(ix.skillcheck.presetOrder) do
		presetOptions[#presetOptions + 1] = {id, L(ix.skillcheck.presets[id].name)}
	end

	self:ComboField(parent, L("scElementPreset"), presetOptions, element.preset, function(id)
		element.preset = id

		local preset = ix.skillcheck.presets[id]

		if (preset and preset.effect) then
			element.effect = preset.effect
		end

		self:BuildElement()
	end)

	if (ix.skillcheck.presets[element.preset] and ix.skillcheck.presets[element.preset].custom) then
		self:ModelField(parent, L("scElementModel"), element.model, function(model)
			element.model = model
		end)
	end

	local effectOptions = {}

	for _, id in ipairs(ix.skillcheck.effectOrder) do
		effectOptions[#effectOptions + 1] = {id, L(ix.skillcheck.effects[id].name)}
	end

	self:ComboField(parent, L("scElementEffect"), effectOptions, element.effect or "none", function(id)
		element.effect = id
	end)

	local hint = Label(parent, element.aim and L("scElementAim") or L("scElementMove"), "ixSmallFont",
		Color(180, 180, 180))
	hint:Dock(TOP)
	hint:SetWrap(true)
	hint:SetAutoStretchVertical(true)
end

--[[ Resultados ]]

function PANEL:BuildParams(parent, definition, params)
	for _, def in ipairs(definition.params) do
		local label = L(def.label)
		local value = params[def.key]
		local function Set(new)
			params[def.key] = new
		end

		if (def.type == "text") then
			self:TextField(parent, label, value, Set, def.maxLength)
		elseif (def.type == "number") then
			self:NumberField(parent, label, value, def.min or 0, def.max or 1000, def.decimals, Set)
		elseif (def.type == "bool") then
			self:CheckField(parent, label, value, Set)
		elseif (def.type == "choice") then
			local options = {}

			for _, option in ipairs(def.options) do
				options[#options + 1] = {option[1], L(option[2])}
			end

			self:ComboField(parent, label, options, value, Set)
		elseif (def.type == "item") then
			self:ItemField(parent, label, value, Set)
		elseif (def.type == "sound") then
			self:SoundField(parent, label, value, Set)
		elseif (def.type == "model") then
			self:ModelField(parent, label, value, Set)
		elseif (def.type == "target") then
			self:TargetField(parent, label, value, Set)
		elseif (def.type == "interaction") then
			self:InteractionField(parent, label, value, Set)
		end
	end
end

function PANEL:BuildActionList(parent, key)
	local list = self.current.results[key]

	for index, action in ipairs(list) do
		local definition = ix.skillcheck.actions[action.type]

		if (definition) then
			action.params = action.params or ix.skillcheck.DefaultParams(action.type)

			local box = AutoPanel(parent, 6)
			box:DockMargin(0, 0, 0, 4)
			box:DockPadding(8, 6, 8, 0)
			box.Paint = function(this, width, height)
				surface.SetDrawColor(0, 0, 0, 110)
				surface.DrawRect(0, 0, width, height)

				surface.SetDrawColor(Accent())
				surface.DrawRect(0, 0, 2, height)
			end

			local header = box:Add("Panel")
			header:Dock(TOP)
			header:SetTall(ROW_CONTROL)
			header:DockMargin(0, 0, 0, 4)

			local title = Label(header, index .. ". " .. L(definition.name), "ixSmallBoldFont")
			title:Dock(FILL)

			local remove = header:Add("DButton")
			remove:Dock(RIGHT)
			remove:SetWide(70)
			remove:SetText(L("scRemove"))
			remove.DoClick = function()
				table.remove(list, index)
				self:SetDirty()
				self:BuildResults()
			end

			local down = header:Add("DButton")
			down:Dock(RIGHT)
			down:DockMargin(0, 0, 4, 0)
			down:SetWide(60)
			down:SetText(L("scMoveDown"))
			down:SetEnabled(index < #list)
			down.DoClick = function()
				list[index], list[index + 1] = list[index + 1], list[index]
				self:SetDirty()
				self:BuildResults()
			end

			local up = header:Add("DButton")
			up:Dock(RIGHT)
			up:DockMargin(0, 0, 4, 0)
			up:SetWide(60)
			up:SetText(L("scMoveUp"))
			up:SetEnabled(index > 1)
			up.DoClick = function()
				list[index], list[index - 1] = list[index - 1], list[index]
				self:SetDirty()
				self:BuildResults()
			end

			self:BuildParams(box, definition, action.params)
		end
	end

	local add = parent:Add("DButton")
	add:Dock(TOP)
	add:SetTall(ROW_CONTROL)
	add:DockMargin(0, 2, 0, SPACING)
	add:SetText("+ " .. L("scAddAction"))
	add:SetEnabled(#list < ix.skillcheck.MAX_ACTIONS)
	add.DoClick = function()
		local menu = DermaMenu()

		for _, id in ipairs(ix.skillcheck.actionOrder) do
			menu:AddOption(L(ix.skillcheck.actions[id].name), function()
				list[#list + 1] = {type = id, params = ix.skillcheck.DefaultParams(id)}
				self:SetDirty()
				self:BuildResults()
			end)
		end

		menu:Open()
	end
end

function PANEL:BuildResults()
	local parent = self.resultsPanel

	if (!IsValid(parent)) then
		return
	end

	parent:Clear()

	local titles = {success = "scResultSuccess", failure = "scResultFailure", fumble = "scResultFumble"}

	for _, key in ipairs(ix.skillcheck.RESULT_KEYS) do
		local header = Label(parent, L(titles[key]), "ixSmallBoldFont", ix.skillcheck.TIER_COLORS[key])
		header:Dock(TOP)
		header:DockMargin(0, 6, 0, 4)

		local container = AutoPanel(parent)
		self:BuildActionList(container, key)
	end
end

--[[ Formulario ]]

function PANEL:BuildForm()
	self.form:Clear()
	self:UpdateStatus()

	local current = self.current

	self.saveButton:SetEnabled(current != nil)
	self.deleteButton:SetEnabled(current != nil and (current.id or 0) > 0)
	self.duplicateButton:SetEnabled(current != nil)
	self.teleportButton:SetEnabled(current != nil and (current.id or 0) > 0)

	if (!current) then
		local empty = Label(self.form, L("scNoSelection"), "ixMediumFont", Color(180, 180, 180))
		empty:Dock(TOP)
		empty:DockMargin(0, 20, 0, 0)
		empty:SetContentAlignment(5)
		return
	end

	local body = AutoPanel(self.form, 10)
	body:DockPadding(4, 0, 12, 0)

	-- General
	self:Header(body, L("scSectionGeneral"))
	self:TextField(body, L("scName"), current.name, function(text) current.name = text end, 64)
	self:TextField(body, L("scDescription"), current.description, function(text) current.description = text end, 512, true)
	self:CheckField(body, L("scEnabled"), current.enabled, function(value) current.enabled = value end)
	self:TextField(body, L("scActionText"), current.actionText, function(text) current.actionText = text end, 64)

	-- Elemento
	self:Header(body, L("scSectionElement"))
	self.elementPanel = AutoPanel(body)
	self:BuildElement()
	self:CheckField(body, L("scBlockUse"), current.blockUse, function(value) current.blockUse = value end)

	-- Prueba
	self:Header(body, L("scSectionCheck"))

	local skillOptions = {}

	for _, skill in ipairs(ix.skills and ix.skills.GetSorted() or {}) do
		skillOptions[#skillOptions + 1] = {skill.uniqueID, L(skill.name)}
	end

	self:ComboField(body, L("scSkill"), skillOptions, current.skill, function(id) current.skill = id end)
	self:NumberField(body, L("scDifficultyField"), current.difficulty, 1, 300, 0, function(value) current.difficulty = value end)
	self:NumberField(body, L("scDurationField"), current.duration, 0, 600, 1, function(value) current.duration = value end)
	self:NumberField(body, L("scCooldownField"), current.cooldown, 0, 86400, 0, function(value) current.cooldown = value end)
	self:CheckField(body, L("scCooldownPerPlayer"), current.cooldownPerPlayer, function(value) current.cooldownPerPlayer = value end)
	self:ItemField(body, L("scRequiredItemField"), current.requiredItem, function(text) current.requiredItem = text end)

	-- Resultados
	self:Header(body, L("scSectionResults"))
	self.resultsPanel = AutoPanel(body)
	self:BuildResults()
end

vgui.Register("ixSkillCheckEditor", PANEL, "DFrame")

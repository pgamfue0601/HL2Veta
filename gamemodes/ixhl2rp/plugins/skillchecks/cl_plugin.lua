
local PLUGIN = PLUGIN

-- Interacciones activas que el servidor ha enviado: {id, name, description, skill, difficulty?, duration,
-- requiredItem?, entities (índices)}
ix.skillcheck.public = ix.skillcheck.public or {}
ix.skillcheck.byEntity = ix.skillcheck.byEntity or {}

local INDICATOR_DISTANCE = 300
local USE_TRACE = 96 -- el mismo alcance que usa Helix para la tecla E

net.Receive("ixSkillCheckPublic", function()
	local list = ix.skillcheck.ReadTable() or {}

	ix.skillcheck.public = {}
	ix.skillcheck.byEntity = {}

	-- una interacción puede estar en varios elementos (copias, entidades del mapa...)
	for _, entry in ipairs(list) do
		ix.skillcheck.public[entry.id] = entry

		for _, index in ipairs(entry.entities or {}) do
			local byEntity = ix.skillcheck.byEntity[index] or {}
			byEntity[#byEntity + 1] = entry
			ix.skillcheck.byEntity[index] = byEntity
		end
	end

	if (IsValid(ix.gui.skillCheckPrompt)) then
		ix.gui.skillCheckPrompt:Refresh()
	end
end)

function ix.skillcheck.GetForEntity(entity)
	return IsValid(entity) and ix.skillcheck.byEntity[entity:EntIndex()] or nil
end

--- Abre la ventana de la prueba antes de tirar.
function ix.skillcheck.OpenPrompt(entry, entity)
	if (IsValid(ix.gui.skillCheckPrompt)) then
		ix.gui.skillCheckPrompt:Remove()
	end

	local panel = vgui.Create("ixSkillCheckPrompt")
	panel:Setup(entry, entity)
end

function ix.skillcheck.Attempt(id, entity)
	net.Start("ixSkillCheckUse")
		net.WriteUInt(id, 32)
		net.WriteEntity(entity)
	net.SendToServer()
end

--- Opciones del menú E: una por interacción. Devuelven false para que Helix no envíe su propio mensaje.
function ix.skillcheck.BuildMenu(entity)
	local options = {}

	for _, entry in ipairs(ix.skillcheck.GetForEntity(entity) or {}) do
		local label = entry.name
		local suffix = 2

		while (options[label]) do
			label = entry.name .. " (" .. suffix .. ")"
			suffix = suffix + 1
		end

		options[label] = function()
			ix.skillcheck.OpenPrompt(entry, entity)
			return false
		end
	end

	return options
end

-- Entidades del mapa: no tienen GetEntityMenu, así que el menú se abre desde aquí.
function PLUGIN:KeyRelease(client, key)
	if (key != IN_USE or !IsFirstTimePredicted() or ix.menu.IsOpen()) then
		return
	end

	local start = client:GetShootPos()
	local entity = util.TraceLine({
		start = start,
		endpos = start + client:GetAimVector() * USE_TRACE,
		filter = client
	}).Entity

	if (!IsValid(entity) or isfunction(entity.GetEntityMenu) or !ix.skillcheck.GetForEntity(entity)) then
		return
	end

	local options = ix.skillcheck.BuildMenu(entity)

	if (!table.IsEmpty(options)) then
		ix.menu.Open(options, entity)
	end
end

--[[ Información al mirar ]]

function ix.skillcheck.PopulateInfo(entity, container)
	local entries = ix.skillcheck.GetForEntity(entity)

	if (!entries) then
		return
	end

	local names = {}

	for _, entry in ipairs(entries) do
		names[#names + 1] = entry.name
	end

	local title = container:AddRow("skillCheckName")
	title:SetImportant()
	title:SetText(table.concat(names, " · "))
	title:SetBackgroundColor(ix.config.Get("color"))
	title:SizeToContents()

	local hint = container:AddRow("skillCheckHint")
	hint:SetText(L("scPressUse"))
	hint:SizeToContents()
end

function PLUGIN:PopulateEntityInfo(entity, container)
	if (entity:GetClass() != "ix_interaction") then
		ix.skillcheck.PopulateInfo(entity, container)
	end
end

-- Un elemento del editor sin interacciones activas no muestra un recuadro vacío.
function PLUGIN:ShouldPopulateEntityInfo(entity)
	if (entity:GetClass() == "ix_interaction" and !ix.skillcheck.GetForEntity(entity)) then
		return false
	end
end

--[[ Indicador en pantalla de las interacciones cercanas ]]

local visibility = {}

local function IsVisible(entity, eye)
	local cache = visibility[entity]
	local time = RealTime()

	if (cache and cache.time > time) then
		return cache.visible
	end

	local trace = util.TraceLine({
		start = eye,
		endpos = entity:WorldSpaceCenter(),
		filter = {LocalPlayer(), entity},
		mask = MASK_VISIBLE
	})

	cache = {visible = !trace.Hit, time = time + 0.25}
	visibility[entity] = cache

	return cache.visible
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()

	if (!IsValid(client) or !client:GetCharacter() or !client:Alive() or next(ix.skillcheck.byEntity) == nil) then
		return
	end

	local eye = client:EyePos()
	local looking = IsValid(ix.gui.entityInfo) and ix.gui.entityInfo:GetEntity()
	local color = ix.config.Get("color")
	local time = RealTime()

	for index in pairs(ix.skillcheck.byEntity) do
		local entity = Entity(index)

		if (IsValid(entity) and entity != looking) then
			local center = entity:WorldSpaceCenter()
			local distance = eye:Distance(center)

			if (distance < INDICATOR_DISTANCE and IsVisible(entity, eye)) then
				local screen = center:ToScreen()

				if (screen.visible) then
					local alpha = math.Clamp((INDICATOR_DISTANCE - distance) / 120, 0, 1) * 200
					local size = 5 + math.sin(time * 3 + index) * 1

					draw.NoTexture()
					surface.SetDrawColor(color.r, color.g, color.b, alpha)
					surface.DrawPoly({
						{x = screen.x, y = screen.y - size},
						{x = screen.x + size, y = screen.y},
						{x = screen.x, y = screen.y + size},
						{x = screen.x - size, y = screen.y}
					})

					surface.SetDrawColor(0, 0, 0, alpha * 0.6)
					surface.DrawOutlinedRect(screen.x - 1, screen.y - 1, 2, 2)
				end
			end
		end
	end
end

function PLUGIN:EntityRemoved(entity)
	visibility[entity] = nil
end

--[[ Editor ]]

net.Receive("ixSkillCheckEditor", function()
	local list = ix.skillcheck.ReadTable() or {}

	if (IsValid(ix.gui.skillCheckEditor)) then
		ix.gui.skillCheckEditor:SetInteractions(list)
		ix.gui.skillCheckEditor:MakePopup()
		return
	end

	local editor = vgui.Create("ixSkillCheckEditor")
	editor:SetInteractions(list)
end)

net.Receive("ixSkillCheckEditorSync", function()
	local list = ix.skillcheck.ReadTable() or {}

	if (IsValid(ix.gui.skillCheckEditor)) then
		ix.gui.skillCheckEditor:SetInteractions(list)
	end
end)

net.Receive("ixSkillCheckSaved", function()
	local id = net.ReadUInt(32)

	if (IsValid(ix.gui.skillCheckEditor)) then
		ix.gui.skillCheckEditor:OnSaved(id)
	end
end)

net.Receive("ixSkillCheckPicked", function()
	local mode = net.ReadString()
	local tag = net.ReadString()
	local result = ix.skillcheck.ReadTable()

	if (result and IsValid(ix.gui.skillCheckEditor)) then
		ix.gui.skillCheckEditor:OnPicked(mode, tag, result)
	end
end)

function ix.skillcheck.RequestPick(mode, tag)
	net.Start("ixSkillCheckPick")
		net.WriteString(mode)
		net.WriteString(tag or "")
	net.SendToServer()
end

local PLUGIN = PLUGIN

PLUGIN.name = "Gender"
PLUGIN.description = "Permite elegir el género del personaje al crearlo y separa los modelos masculinos y femeninos."
PLUGIN.author = "HL2Veta"
PLUGIN.schema = "Any"

ix.gender = ix.gender or {}

-- Género de modelos cuya ruta no lo indica. Los modelos se detectan solos: si la ruta contiene "female" o Helix los
-- anima como "citizen_female" son femeninos; el resto, masculinos. Añade aquí los que se detecten mal, por ejemplo:
--   ["models/alyx.mdl"] = "female",
ix.gender.modelGenders = {
	["models/alyx.mdl"] = "female",
	["models/mossman.mdl"] = "female",
	["models/player/alyx.mdl"] = "female",
	["models/player/mossman.mdl"] = "female"
}

ix.lang.AddTable("english", {
	gender = "Gender",
	genderMale = "Male",
	genderFemale = "Female",
	needGender = "You need to choose a gender.",
	genderModelMismatch = "The selected model does not match the selected gender."
})

ix.lang.AddTable("spanish", {
	gender = "Género",
	genderMale = "Masculino",
	genderFemale = "Femenino",
	needGender = "Debes elegir un género.",
	genderModelMismatch = "El modelo elegido no corresponde al género seleccionado."
})

-- Devuelve "male" o "female" para un modelo (ruta o la tabla {ruta, skin, bodygroups} de las facciones).
function ix.gender.GetModelGender(model)
	if (istable(model)) then
		model = model[1]
	end

	if (!isstring(model)) then
		return
	end

	model = model:lower()

	local override = ix.gender.modelGenders[model]

	if (override) then
		return override
	end

	if (model:find("female", 1, true) or ix.anim.GetModelClass(model) == "citizen_female") then
		return "female"
	end

	return "male"
end

-- Si una lista de modelos tiene de los dos géneros (solo entonces se deja elegir).
function ix.gender.HasBothGenders(models)
	local found = {}

	for _, model in pairs(models or {}) do
		local gender = ix.gender.GetModelGender(model)

		if (gender) then
			found[gender] = true
		end

		if (found.male and found.female) then
			return true
		end
	end

	return false
end

-- Índices (dentro de la lista de la facción) de los modelos de un género.
function ix.gender.GetModelIndices(models, gender)
	local indices = {}

	for index, model in SortedPairs(models or {}) do
		if (ix.gender.GetModelGender(model) == gender) then
			indices[#indices + 1] = index
		end
	end

	return indices
end

--- Devuelve el género del personaje ("male" o "female"). Los personajes creados antes de este plugin no lo tienen
-- guardado, así que se deduce de su modelo.
-- @function GetGender
ix.char.RegisterVar("gender", {
	field = "gender",
	fieldType = ix.type.string,
	index = 2.5, -- entre la descripción (2) y el modelo (3) en la creación de personajes
	OnGet = function(character, default)
		return character.vars.gender or ix.gender.GetModelGender(character.vars.model) or default
	end,
	ShouldDisplay = function(self, container, payload)
		local faction = ix.faction.indices[payload.faction]

		return faction != nil and ix.gender.HasBothGenders(faction:GetModels(LocalPlayer()))
	end,
	OnValidate = function(self, value, payload, client)
		local faction = ix.faction.indices[payload.faction]

		-- la facción la valida su propia variable
		if (!faction) then
			return
		end

		local models = faction:GetModels(client)
		local modelGender = payload.model and ix.gender.GetModelGender(models[payload.model])

		-- Facción con modelos de un solo género: no se elige, se toma el del modelo.
		if (!ix.gender.HasBothGenders(models)) then
			return modelGender or "male"
		end

		if (value != "male" and value != "female") then
			return false, "needGender"
		end

		if (modelGender and modelGender != value) then
			return false, "genderModelMismatch"
		end

		return value
	end
})

if (SERVER) then
	-- ix.char.Create solo guarda en la base de datos los campos propios de Helix; se guarda otra vez para que el género
	-- quede guardado desde el principio.
	function PLUGIN:OnCharacterCreated(client, character)
		character:Save()
	end

	return
end

-- Si el modelo elegido no es del género elegido, elige uno al azar que sí lo sea.
local function EnsureModelGender(payload, models)
	if (!payload.gender or ix.gender.GetModelGender(models[payload.model]) == payload.gender) then
		return
	end

	local indices = ix.gender.GetModelIndices(models, payload.gender)

	if (#indices > 0) then
		payload:Set("model", indices[math.random(#indices)])
	end
end

-- Selector de género: dos botones, el elegido resaltado con el color del servidor.
ix.char.vars.gender.OnDisplay = function(self, container, payload)
	local faction = ix.faction.indices[payload.faction]
	local models = faction:GetModels(LocalPlayer())

	-- Por defecto, el género del modelo que se eligió al azar al escoger la facción.
	if (payload.gender != "male" and payload.gender != "female") then
		payload:Set("gender", ix.gender.GetModelGender(models[payload.model]) or "male")
	end

	EnsureModelGender(payload, models)

	local panel = container:Add("Panel")
	panel:Dock(TOP)

	local buttons = {}

	for _, option in ipairs({{"male", "genderMale"}, {"female", "genderFemale"}}) do
		local gender, phrase = option[1], option[2]
		local button = panel:Add("ixMenuButton")

		button:SetText(phrase)
		button:SetContentAlignment(5)
		button:SizeToContents()
		button.DoClick = function()
			if (payload.gender == gender) then
				return
			end

			-- primero el modelo, para que la lista nueva ya salga con el suyo marcado
			local oldGender = payload.gender
			payload.gender = gender
			EnsureModelGender(payload, models)
			payload.gender = oldGender

			payload:Set("gender", gender)
		end
		button.PaintOver = function(this, width, height)
			if (payload.gender == gender) then
				local color = ix.config.Get("color", color_white)

				surface.SetDrawColor(color.r, color.g, color.b, 40)
				surface.DrawRect(0, 0, width, height)

				surface.SetDrawColor(color.r, color.g, color.b, 255)
				surface.DrawRect(0, height - 2, width, 2)
			end
		end

		buttons[#buttons + 1] = button
	end

	buttons[1]:Dock(LEFT)
	buttons[2]:Dock(FILL)

	panel:SetTall(buttons[1]:GetTall())
	panel.PerformLayout = function(this, width, height)
		buttons[1]:SetWide(width * 0.5)
	end

	return panel
end

-- Lista de modelos: igual que la de Helix, pero si la facción tiene de los dos géneros solo muestra los del elegido.
-- Los índices siguen siendo los de la lista completa de la facción, así el servidor los valida igual que siempre.
ix.char.vars.model.OnDisplay = function(self, container, payload)
	local scroll = container:Add("DScrollPanel")
	scroll:Dock(FILL)
	scroll.Paint = function(panel, width, height)
		derma.SkinFunc("DrawImportantBackground", 0, 0, width, height, Color(255, 255, 255, 25))
	end

	local layout = scroll:Add("DIconLayout")
	layout:Dock(FILL)
	layout:SetSpaceX(1)
	layout:SetSpaceY(1)

	local function Populate()
		if (!IsValid(layout)) then
			return
		end

		layout:Clear()

		local faction = ix.faction.indices[payload.faction]

		if (!faction) then
			return
		end

		local models = faction:GetModels(LocalPlayer())
		local filterGender = ix.gender.HasBothGenders(models) and payload.gender or nil

		for k, v in SortedPairs(models) do
			if (filterGender and ix.gender.GetModelGender(v) != filterGender) then
				continue
			end

			local icon = layout:Add("SpawnIcon")
			icon:SetSize(64, 128)
			icon:InvalidateLayout(true)
			icon.DoClick = function(this)
				payload:Set("model", k)
			end
			icon.PaintOver = function(this, w, h)
				if (payload.model == k) then
					local color = ix.config.Get("color", color_white)

					surface.SetDrawColor(color.r, color.g, color.b, 200)

					for i = 1, 3 do
						local i2 = i * 2
						surface.DrawOutlinedRect(i, i, w - i2, h - i2)
					end
				end
			end

			if (isstring(v)) then
				icon:SetModel(v)
			else
				icon:SetModel(v[1], v[2] or 0, v[3])
			end
		end

		layout:InvalidateLayout(true)
		scroll:InvalidateLayout(true)
	end

	Populate()

	-- volver a montar la lista al cambiar de género
	payload:AddHook("gender", Populate)

	return scroll
end

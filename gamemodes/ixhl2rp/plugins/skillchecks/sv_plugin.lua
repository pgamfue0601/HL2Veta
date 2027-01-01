
local PLUGIN = PLUGIN

util.AddNetworkString("ixSkillCheckPublic")
util.AddNetworkString("ixSkillCheckUse")
util.AddNetworkString("ixSkillCheckEditor")
util.AddNetworkString("ixSkillCheckEditorSync")
util.AddNetworkString("ixSkillCheckEditorClose")
util.AddNetworkString("ixSkillCheckSave")
util.AddNetworkString("ixSkillCheckSaved")
util.AddNetworkString("ixSkillCheckDelete")
util.AddNetworkString("ixSkillCheckPick")
util.AddNetworkString("ixSkillCheckPicked")
util.AddNetworkString("ixSkillCheckTeleport")

local MAX_INTERACTIONS = 512
local PICK_DISTANCE = 4096

-- El estado vive en ix.skillcheck para sobrevivir a la recarga en caliente de Lua.
ix.skillcheck.state = ix.skillcheck.state or {
	nextID = 1,
	interactions = {}, -- [id] = datos guardados
	elements = {},     -- [id] = entidad ix_interaction creada para esa interacción
	bound = {},        -- [id] = entidad a la que está unida (mapa, propia o enlazada)
	blockUse = {},     -- [entidad] = true si alguna interacción bloquea su uso normal
	cooldowns = {},    -- [id] = {global = tiempo, chars = {[charID] = tiempo}}
	active = {},       -- [jugador] = acción en curso
	busy = {},         -- [id] = jugador que la está haciendo
	editors = {}       -- [jugador] = true con el editor abierto
}

local state = ix.skillcheck.state

--[[ Utilidades para las acciones ]]

function ix.skillcheck.GetOrigin(context)
	if (IsValid(context.entity)) then
		return context.entity:WorldSpaceCenter()
	elseif (IsValid(context.client)) then
		return context.client:WorldSpaceCenter()
	end

	return vector_origin
end

function ix.skillcheck.ResolveTarget(ref, context)
	if (!istable(ref) or ref.kind == "element") then
		return context.entity
	elseif (ref.kind == "map") then
		return ents.GetMapCreatedEntity(ref.mapID)
	elseif (ref.kind == "interaction") then
		return state.bound[ref.id]
	end
end

function ix.skillcheck.SetEnabled(id, mode)
	local interaction = state.interactions[id]

	if (!interaction) then
		return
	end

	if (mode == "enable") then
		interaction.enabled = true
	elseif (mode == "disable") then
		interaction.enabled = false
	else
		interaction.enabled = !interaction.enabled
	end

	-- quien la estuviera haciendo la deja
	if (!interaction.enabled and IsValid(state.busy[id])) then
		PLUGIN:CancelAction(state.busy[id], true)
	end

	PLUGIN:Rebuild()
	PLUGIN:SaveData()
end

--[[ Guardado ]]

function PLUGIN:SaveData()
	local list = {}

	for _, interaction in SortedPairs(state.interactions) do
		list[#list + 1] = interaction
	end

	self:SetData({nextID = state.nextID, list = list})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	state.interactions = {}
	state.nextID = math.max(tonumber(data.nextID) or 1, 1)

	for _, interaction in ipairs(istable(data.list) and data.list or {}) do
		local id = istable(interaction) and tonumber(interaction.id)

		if (id and istable(interaction)) then
			-- por si el archivo se editó a mano: campos mínimos para no romper nada al usarla
			interaction.id = id
			interaction.name = isstring(interaction.name) and interaction.name or ("#" .. id)
			interaction.description = isstring(interaction.description) and interaction.description or ""
			interaction.requiredItem = isstring(interaction.requiredItem) and interaction.requiredItem or ""
			interaction.actionText = isstring(interaction.actionText) and interaction.actionText or ""
			interaction.difficulty = tonumber(interaction.difficulty) or 50
			interaction.duration = tonumber(interaction.duration) or 0
			interaction.cooldown = tonumber(interaction.cooldown) or 0
			interaction.element = istable(interaction.element) and interaction.element or {kind = "none"}
			interaction.results = istable(interaction.results) and interaction.results or {}

			for _, key in ipairs(ix.skillcheck.RESULT_KEYS) do
				interaction.results[key] = ix.skillcheck.SanitizeActions(interaction.results[key])
			end

			state.interactions[id] = interaction
			state.nextID = math.max(state.nextID, id + 1)
		end
	end

	self:SpawnAll()
end

--[[ Elementos ]]

function PLUGIN:GetElementModel(element)
	local preset = ix.skillcheck.presets[element.preset]

	if (preset and !preset.custom) then
		return preset.model or ""
	end

	return element.model or ""
end

function PLUGIN:SpawnElement(interaction)
	local id = interaction.id
	local element = interaction.element

	if (IsValid(state.elements[id])) then
		state.elements[id].ixSkillCheckRemoving = true
		state.elements[id]:Remove()
	end

	state.elements[id] = nil

	if (!element or element.kind != "spawned") then
		return
	end

	local entity = ents.Create("ix_interaction")

	if (!IsValid(entity)) then
		return
	end

	entity:SetPos(ix.skillcheck.TableToVector(element.pos))
	entity:SetAngles(ix.skillcheck.TableToAngle(element.ang))
	entity:Spawn()
	entity:SetupElement(self:GetElementModel(element), element.effect, id)
	entity.ixSkillCheckID = id

	if ((element.skin or 0) > 0 and element.skin < entity:SkinCount()) then
		entity:SetSkin(element.skin)
	end

	-- Recién colocado con "Colocar donde apunto": se apoya en la superficie apuntada.
	if (element.snap) then
		local normal = ix.skillcheck.TableToVector(element.snap)
		local offset = math.abs(normal.z) > 0.7 and -entity:OBBMins().z or -entity:OBBMins().x

		entity:SetPos(entity:GetPos() + normal * offset)
		element.pos = ix.skillcheck.VectorToTable(entity:GetPos())
		element.snap = nil
	end

	state.elements[id] = entity
end

function PLUGIN:SpawnAll()
	for _, interaction in pairs(state.interactions) do
		self:SpawnElement(interaction)
	end

	self:Rebuild()
end

function PLUGIN:ResolveElement(interaction, depth)
	local element = interaction and interaction.element

	if (!element) then
		return
	end

	if (element.kind == "map") then
		local entity = ents.GetMapCreatedEntity(element.mapID)
		return IsValid(entity) and entity or nil
	elseif (element.kind == "spawned") then
		local entity = state.elements[interaction.id]
		return IsValid(entity) and entity or nil
	elseif (element.kind == "link" and (depth or 0) < 1) then
		return self:ResolveElement(state.interactions[element.id], (depth or 0) + 1)
	end
end

-- Recalcula a qué entidad va unida cada interacción y lo envía a los jugadores.
function PLUGIN:Rebuild()
	state.bound = {}
	state.blockUse = {}

	for id, interaction in pairs(state.interactions) do
		local entity = self:ResolveElement(interaction)

		if (entity) then
			state.bound[id] = entity

			if (interaction.enabled and interaction.blockUse) then
				state.blockUse[entity] = true
			end
		end
	end

	self:SendPublic()
	self:SyncEditors()
end

function PLUGIN:GetPublicData()
	local list = {}
	local showDifficulty = ix.config.Get("skillCheckShowDifficulty", true)

	for id, interaction in SortedPairs(state.interactions) do
		local entity = state.bound[id]

		if (interaction.enabled and IsValid(entity)) then
			list[#list + 1] = {
				id = id,
				name = interaction.name,
				description = interaction.description,
				skill = interaction.skill,
				difficulty = showDifficulty and interaction.difficulty or nil,
				duration = interaction.duration,
				requiredItem = interaction.requiredItem != "" and interaction.requiredItem or nil,
				entity = entity:EntIndex()
			}
		end
	end

	return list
end

function PLUGIN:SendPublic(receiver)
	net.Start("ixSkillCheckPublic")
		ix.skillcheck.WriteTable(self:GetPublicData())

	if (receiver) then
		net.Send(receiver)
	else
		net.Broadcast()
	end
end

-- Agrupa varias peticiones de reconstrucción en una (p. ej. al eliminar varias entidades a la vez).
function PLUGIN:QueueRebuild()
	timer.Create("ixSkillCheckRebuild", 0.2, 1, function()
		self:Rebuild()
	end)
end

function PLUGIN:PlayerLoadedCharacter(client)
	self:CancelAction(client)
	self:SendPublic(client)
end

function PLUGIN:EntityRemoved(entity)
	if (entity.ixSkillCheckRemoving or ix.shuttingDown) then
		return
	end

	for _, bound in pairs(state.bound) do
		if (bound == entity) then
			self:QueueRebuild()
			return
		end
	end
end

-- game.CleanUpMap borra los elementos: se vuelven a crear.
function PLUGIN:PostCleanupMap()
	self:SpawnAll()
end

function PLUGIN:OnReloaded()
	-- recarga en caliente: los elementos siguen ahí, solo hay que volver a enviar los datos
	if (next(state.interactions)) then
		self:Rebuild()
	end
end

--[[ Uso normal y pistola física ]]

function PLUGIN:PlayerUse(client, entity)
	if (state.blockUse[entity]) then
		return false
	end
end

function PLUGIN:PhysgunPickup(client, entity)
	if (entity:GetClass() == "ix_interaction") then
		return ix.skillcheck.CanEdit(client)
	end
end

function PLUGIN:PhysgunDrop(client, entity)
	local interaction = entity.ixSkillCheckID and state.interactions[entity.ixSkillCheckID]

	if (!interaction or interaction.element.kind != "spawned") then
		return
	end

	local physics = entity:GetPhysicsObject()

	if (IsValid(physics)) then
		physics:EnableMotion(false)
		physics:Sleep()
	end

	interaction.element.pos = ix.skillcheck.VectorToTable(entity:GetPos())
	interaction.element.ang = ix.skillcheck.AngleToTable(entity:GetAngles())

	self:SaveData()
	self:SyncEditors()
end

function PLUGIN:CanPlayerUnfreeze(client, entity)
	if (entity:GetClass() == "ix_interaction") then
		return false
	end
end

--[[ Pruebas ]]

local function CooldownLeft(interaction, character)
	local data = state.cooldowns[interaction.id]

	if (!data) then
		return 0
	end

	local finish = interaction.cooldownPerPlayer and data.chars[character:GetID()] or data.global or 0

	return math.max(finish - CurTime(), 0)
end

local function SetCooldown(interaction, character)
	if ((interaction.cooldown or 0) <= 0) then
		return
	end

	local data = state.cooldowns[interaction.id] or {chars = {}}
	local finish = CurTime() + interaction.cooldown

	if (interaction.cooldownPerPlayer) then
		data.chars[character:GetID()] = finish
	else
		data.global = finish
	end

	state.cooldowns[interaction.id] = data
end

local function IsIncapacitated(client)
	return !client:Alive() or client:IsRestricted() or IsValid(client.ixRagdoll)
end

-- Distancia del ojo del jugador a la superficie del elemento (no a su centro: cuenta con objetos grandes).
local function GetUseDistance(client, entity)
	local eye = client:EyePos()

	return eye:Distance(entity:NearestPoint(eye))
end

-- Sigue con la acción mientras mira al elemento (o casi, para puntos pequeños) y está cerca.
local function IsStillUsing(client, entity)
	if (GetUseDistance(client, entity) > ix.skillcheck.USE_DISTANCE) then
		return false
	end

	local start = client:GetShootPos()
	local aim = client:GetAimVector()
	local trace = util.TraceLine({
		start = start,
		endpos = start + aim * ix.skillcheck.USE_DISTANCE,
		filter = client
	})

	if (trace.Entity == entity) then
		return true
	end

	return aim:Dot((entity:WorldSpaceCenter() - start):GetNormalized()) >= 0.85
end

function PLUGIN:TryInteraction(client, id, entity)
	local character = client:GetCharacter()
	local interaction = state.interactions[id]

	if (!character or IsIncapacitated(client)) then
		return client:NotifyLocalized("scNotAvailable")
	end

	if (!interaction or !interaction.enabled) then
		return client:NotifyLocalized("scDisabled")
	end

	if (!IsValid(entity) or state.bound[id] != entity) then
		return client:NotifyLocalized("scNotAvailable")
	end

	if (GetUseDistance(client, entity) > ix.skillcheck.USE_DISTANCE) then
		return client:NotifyLocalized("scTooFar")
	end

	if (state.active[client]) then
		return client:NotifyLocalized("scBusy")
	end

	if (IsValid(state.busy[id]) and state.busy[id] != client) then
		return client:NotifyLocalized("scInUse")
	end

	local wait = CooldownLeft(interaction, character)

	if (wait > 0) then
		if (wait > 120) then
			return client:NotifyLocalized("scCooldownMinutes", math.ceil(wait / 60))
		end

		return client:NotifyLocalized("scCooldown", math.ceil(wait))
	end

	if (interaction.requiredItem != "" and !character:GetInventory():HasItem(interaction.requiredItem)) then
		local item = ix.item.list[interaction.requiredItem]
		return client:NotifyLocalized("scMissingItem", item and item.name or interaction.requiredItem)
	end

	if (!ix.skills or !ix.skills.Get(interaction.skill)) then
		return client:NotifyLocalized("scNotAvailable")
	end

	if (hook.Run("CanPlayerAttemptSkillCheck", client, interaction, entity) == false) then
		return client:NotifyLocalized("scNotAvailable")
	end

	-- La tirada la hace siempre el servidor.
	local result = ix.skillcheck.Roll(character, interaction.skill, interaction.difficulty)

	SetCooldown(interaction, character)

	ix.chat.Send(client, "skillcheck", interaction.name, false, nil, {
		name = interaction.name,
		skill = interaction.skill,
		roll = result.roll,
		modifier = result.modifier,
		total = result.total,
		difficulty = ix.config.Get("skillCheckShowDifficulty", true) and interaction.difficulty or nil,
		tier = result.tier
	})

	hook.Run("PlayerSkillCheckRolled", client, interaction, result, entity)

	local context = {
		client = client,
		character = character,
		interaction = interaction,
		entity = entity,
		result = result
	}

	if (!result.success) then
		local actions = interaction.results.failure

		if (result.fumble and #interaction.results.fumble > 0) then
			actions = interaction.results.fumble
		end

		self:RunActions(actions, context, 1)

		local xp = ix.config.Get("skillCheckXPFailure", 2)

		if (xp > 0) then
			ix.skills.AddXP(character, interaction.skill, xp)
		end

		return
	end

	local duration = ix.skillcheck.GetDuration(interaction.duration, result)

	if (duration <= 0) then
		self:CompleteAction(context)
	else
		self:StartAction(context, duration)
	end
end

function PLUGIN:StartAction(context, duration)
	local client = context.client
	local interaction = context.interaction
	-- El texto "@frase" de la barra se traduce sin argumentos: el de por defecto se formatea aquí.
	local text = interaction.actionText != "" and interaction.actionText or L("scDefaultAction", client, interaction.name)

	context.finish = CurTime() + duration
	state.active[client] = context
	state.busy[interaction.id] = client

	client:SetAction(text, duration)

	timer.Create("ixSkillCheck" .. client:SteamID64(), 0.1, 0, function()
		if (!IsValid(client)) then
			return
		end

		local current = state.active[client]

		if (current != context) then
			timer.Remove("ixSkillCheck" .. client:SteamID64())
			return
		end

		if (IsIncapacitated(client) or client:GetCharacter() != context.character or !IsValid(context.entity)
			or !IsStillUsing(client, context.entity) or !context.interaction.enabled) then
			self:CancelAction(client, true)
		elseif (CurTime() >= context.finish) then
			self:CompleteAction(context)
		end
	end)
end

--- Corta la acción en curso sin aplicar consecuencias. bNotify avisa al jugador.
function PLUGIN:CancelAction(client, bNotify)
	local context = state.active[client]

	if (!context) then
		return
	end

	self:ClearAction(client, context)

	if (IsValid(client)) then
		client:SetAction(false)

		if (bNotify) then
			client:NotifyLocalized("scInterrupted")
		end
	end

	hook.Run("PlayerSkillCheckCancelled", client, context.interaction)
end

function PLUGIN:ClearAction(client, context)
	state.active[client] = nil

	if (state.busy[context.interaction.id] == client) then
		state.busy[context.interaction.id] = nil
	end

	if (IsValid(client)) then
		timer.Remove("ixSkillCheck" .. client:SteamID64())
	end
end

function PLUGIN:CompleteAction(context)
	local client = context.client

	if (state.active[client] == context) then
		self:ClearAction(client, context)
		client:SetAction(false)
	end

	self:RunActions(context.interaction.results.success, context, 1)

	local xp = ix.config.Get("skillCheckXPSuccess", 5)

	if (xp > 0 and context.character) then
		ix.skills.AddXP(context.character, context.interaction.skill, xp)
	end

	hook.Run("PlayerSkillCheckCompleted", client, context.interaction, context.result)
end

--- Ejecuta las acciones en orden. "Esperar" deja el resto para más tarde.
function PLUGIN:RunActions(list, context, first)
	for index = first, #list do
		local action = list[index]
		local definition = ix.skillcheck.actions[action.type]

		if (action.type == "wait") then
			timer.Simple(action.params.seconds or 1, function()
				self:RunActions(list, context, index + 1)
			end)

			return
		end

		if (definition and definition.Run) then
			local bSuccess, message = pcall(definition.Run, context, action.params)

			if (!bSuccess) then
				ErrorNoHalt(string.format("[skillchecks] Error en la acción \"%s\" de la interacción %d: %s\n",
					action.type, context.interaction.id, tostring(message)))
			end
		end
	end
end

function PLUGIN:PlayerDeath(client)
	self:CancelAction(client, true)
end

function PLUGIN:PlayerDisconnected(client)
	self:CancelAction(client)
	state.editors[client] = nil
end

net.Receive("ixSkillCheckUse", function(length, client)
	if ((client.ixNextSkillCheck or 0) > CurTime()) then
		return
	end

	client.ixNextSkillCheck = CurTime() + 0.5

	local id = net.ReadUInt(32)
	local entity = net.ReadEntity()

	PLUGIN:TryInteraction(client, id, entity)
end)

--[[ Editor ]]

local function CopyInteractions()
	local list = {}

	for id, interaction in SortedPairs(state.interactions) do
		-- copia con un dato extra para el editor: si su elemento existe ahora mismo
		local copy = table.Copy(interaction)
		copy.bound = IsValid(state.bound[id])

		list[#list + 1] = copy
	end

	return list
end

function PLUGIN:OpenEditor(client)
	if (!ix.skillcheck.CanEdit(client)) then
		return
	end

	state.editors[client] = true

	net.Start("ixSkillCheckEditor")
		ix.skillcheck.WriteTable(CopyInteractions())
	net.Send(client)
end

function PLUGIN:SyncEditors()
	local receivers = {}

	for client in pairs(state.editors) do
		if (IsValid(client) and ix.skillcheck.CanEdit(client)) then
			receivers[#receivers + 1] = client
		else
			state.editors[client] = nil
		end
	end

	if (#receivers == 0) then
		return
	end

	net.Start("ixSkillCheckEditorSync")
		ix.skillcheck.WriteTable(CopyInteractions())
	net.Send(receivers)
end

local function Trim(value, maxLength)
	return string.sub(isstring(value) and string.Trim(value) or "", 1, maxLength)
end

--- Dónde colocar un elemento según hacia dónde mira el administrador. Devuelve pos, ángulos y la normal de la
-- superficie (para apoyarlo en ella al crearlo), o nada si no apunta a ninguna superficie.
local function GetAimPlacement(client)
	local start = client:GetShootPos()
	local trace = util.TraceLine({
		start = start,
		endpos = start + client:GetAimVector() * PICK_DISTANCE,
		filter = client
	})

	if (!trace.Hit or trace.HitSky) then
		return
	end

	local normal = trace.HitNormal
	local angles

	if (math.abs(normal.z) > 0.7) then
		-- suelo (o techo): de frente al administrador
		angles = Angle(0, client:EyeAngles().y + 180, 0)
	else
		-- pared: el frente del modelo (+X) hacia fuera
		angles = normal:Angle()
	end

	return trace.HitPos, angles, normal.z >= -0.7 and normal or nil
end

local function MapEntityLabel(entity)
	local name = entity:GetName()
	local label = entity:GetClass()

	if (name and name != "") then
		label = label .. " «" .. name .. "»"
	end

	return label .. " #" .. entity:MapCreationID()
end

--- Valida una interacción enviada por el editor. Devuelve los datos limpios o nil y la frase del error.
function PLUGIN:SanitizeInteraction(client, input, existing)
	if (!istable(input)) then
		return nil, "scInvalidData"
	end

	local data = {}

	data.name = Trim(input.name, 64)
	data.description = Trim(input.description, 512)
	data.enabled = input.enabled != false
	data.skill = isstring(input.skill) and input.skill or ""
	data.difficulty = math.Clamp(math.floor(tonumber(input.difficulty) or 50), 1, 300)
	data.duration = math.Clamp(math.Round(tonumber(input.duration) or 0, 1), 0, 600)
	data.cooldown = math.Clamp(math.floor(tonumber(input.cooldown) or 0), 0, 86400)
	data.cooldownPerPlayer = input.cooldownPerPlayer == true
	data.actionText = Trim(input.actionText, 64)
	data.blockUse = input.blockUse == true
	data.requiredItem = ix.skillcheck.SanitizeParam({type = "item"}, input.requiredItem)

	if (data.name == "") then
		return nil, "scErrorName"
	end

	if (!ix.skills or !ix.skills.Get(data.skill)) then
		return nil, "scErrorSkill"
	end

	-- Elemento
	local element = istable(input.element) and input.element or {}

	if (element.kind == "map") then
		local entity = ents.GetMapCreatedEntity(math.floor(tonumber(element.mapID) or -1))

		if (!IsValid(entity)) then
			return nil, "scErrorMapEntity"
		end

		data.element = {
			kind = "map",
			mapID = entity:MapCreationID(),
			class = entity:GetClass(),
			model = entity:GetModel() or "",
			label = MapEntityLabel(entity)
		}
	elseif (element.kind == "link") then
		local id = math.floor(tonumber(element.id) or 0)
		local linked = state.interactions[id]

		if (!linked or linked.element.kind == "link" or (existing and existing.id == id)) then
			return nil, "scErrorLink"
		end

		data.element = {kind = "link", id = id}
	elseif (element.kind == "spawned") then
		local preset = ix.skillcheck.presets[element.preset] and element.preset or "point"
		local model = ""

		if (ix.skillcheck.presets[preset].custom) then
			model = ix.skillcheck.SanitizeParam({type = "model", default = ""}, element.model)

			if (model == "" or !util.IsValidModel(model)) then
				return nil, "scErrorModel"
			end
		end

		local effect = ix.skillcheck.effects[element.effect] and element.effect or
			(ix.skillcheck.presets[preset].effect or "none")

		data.element = {
			kind = "spawned",
			preset = preset,
			model = model,
			effect = effect,
			skin = math.Clamp(math.floor(tonumber(element.skin) or 0), 0, 31)
		}

		-- La posición solo cambia al colocarlo; si no, se conserva (puede haberse movido con la pistola física).
		local old = existing and existing.element

		if (element.aim) then
			-- "Usar lo que apunto" con un objeto, o "Duplicar": aparece donde mira el administrador al guardar.
			local pos, angles, normal = GetAimPlacement(client)

			if (!pos) then
				return nil, "scErrorAim"
			end

			data.element.pos = ix.skillcheck.VectorToTable(pos)
			data.element.ang = ix.skillcheck.AngleToTable(angles)
			data.element.snap = normal and ix.skillcheck.VectorToTable(normal) or nil
		elseif (element.place or !old or old.kind != "spawned") then
			local pos = ix.skillcheck.TableToVector(element.pos)

			if (!util.IsInWorld(pos)) then
				return nil, "scErrorElement"
			end

			data.element.pos = ix.skillcheck.VectorToTable(pos)
			data.element.ang = ix.skillcheck.AngleToTable(ix.skillcheck.TableToAngle(element.ang))

			if (istable(element.snap)) then
				local normal = ix.skillcheck.TableToVector(element.snap):GetNormalized()
				data.element.snap = ix.skillcheck.VectorToTable(normal)
			end
		else
			data.element.pos = old.pos
			data.element.ang = old.ang
		end
	else
		return nil, "scErrorElement"
	end

	-- Resultados
	local results = istable(input.results) and input.results or {}

	data.results = {}

	for _, key in ipairs(ix.skillcheck.RESULT_KEYS) do
		data.results[key] = ix.skillcheck.SanitizeActions(results[key])
	end

	return data
end

net.Receive("ixSkillCheckSave", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return client:NotifyLocalized("scNoPermission")
	end

	local id = net.ReadUInt(32)
	local input = ix.skillcheck.ReadTable()
	local existing = id > 0 and state.interactions[id] or nil

	if (id > 0 and !existing) then
		return client:NotifyLocalized("scInvalidData", "id")
	end

	if (!existing and table.Count(state.interactions) >= MAX_INTERACTIONS) then
		return client:NotifyLocalized("scInvalidData", L("scErrorLimit", client))
	end

	local data, problem = PLUGIN:SanitizeInteraction(client, input, existing)

	if (!data) then
		return client:NotifyLocalized("scInvalidData", L(problem, client))
	end

	if (!existing) then
		id = state.nextID
		state.nextID = state.nextID + 1
	elseif (IsValid(state.busy[id])) then
		PLUGIN:CancelAction(state.busy[id], true)
	end

	data.id = id
	state.interactions[id] = data

	PLUGIN:SpawnElement(data)

	PLUGIN:SaveData()
	PLUGIN:Rebuild()

	ix.log.AddRaw(string.format("%s guardó la interacción #%d \"%s\".", client:Name(), id, data.name))
	client:NotifyLocalized("scSaved")

	net.Start("ixSkillCheckSaved")
		net.WriteUInt(id, 32)
	net.Send(client)
end)

net.Receive("ixSkillCheckDelete", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return client:NotifyLocalized("scNoPermission")
	end

	local id = net.ReadUInt(32)
	local interaction = state.interactions[id]

	if (!interaction) then
		return
	end

	if (IsValid(state.busy[id])) then
		PLUGIN:CancelAction(state.busy[id], true)
	end

	-- Las interacciones enlazadas a este elemento pasan a no tener elemento (se ven en el editor).
	state.interactions[id] = nil
	interaction.element = {kind = "none"}
	PLUGIN:SpawnElement(interaction)
	state.cooldowns[id] = nil

	PLUGIN:SaveData()
	PLUGIN:Rebuild()

	ix.log.AddRaw(string.format("%s eliminó la interacción #%d \"%s\".", client:Name(), id, interaction.name))
	client:NotifyLocalized("scDeleted")
end)

net.Receive("ixSkillCheckEditorClose", function(length, client)
	state.editors[client] = nil
end)

-- Herramienta de selección: lo que el administrador tiene delante.
net.Receive("ixSkillCheckPick", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return
	end

	local mode = net.ReadString()
	local tag = net.ReadString()
	local start = client:GetShootPos()
	local trace = util.TraceLine({
		start = start,
		endpos = start + client:GetAimVector() * PICK_DISTANCE,
		filter = client
	})

	local entity = trace.Entity
	local result

	if (mode == "place") then
		local pos, angles, normal = GetAimPlacement(client)

		if (pos) then
			result = {
				kind = "spawned",
				pos = ix.skillcheck.VectorToTable(pos),
				ang = ix.skillcheck.AngleToTable(angles),
				snap = normal and ix.skillcheck.VectorToTable(normal) or nil
			}
		end
	elseif (IsValid(entity) and !entity:IsPlayer()) then
		local interactionID = entity.ixSkillCheckID

		if (mode == "target") then
			if (interactionID) then
				result = {kind = "interaction", id = interactionID}
			elseif (entity:MapCreationID() > 0) then
				result = {kind = "map", mapID = entity:MapCreationID(), label = MapEntityLabel(entity)}
			end
		elseif (interactionID and state.interactions[interactionID]) then
			-- otro elemento del editor: se copia su modelo (para compartirlo está el desplegable del editor)
			local other = state.interactions[interactionID].element

			result = {
				kind = "spawned",
				preset = other.preset,
				model = other.model,
				effect = other.effect,
				skin = entity:GetSkin(),
				aim = true
			}
		elseif (entity:GetClass():find("^prop_") and !entity:IsDoor() and util.IsValidModel(entity:GetModel() or "")) then
			-- cualquier objeto (del mapa o no, salvo puertas): solo se toma su modelo; el original se queda donde está
			result = {
				kind = "spawned",
				preset = "custom",
				model = entity:GetModel(),
				skin = entity:GetSkin(),
				aim = true
			}
		elseif (entity:MapCreationID() > 0) then
			-- puertas, botones y demás entidades del mapa: la interacción va unida a esa entidad
			result = {
				kind = "map",
				mapID = entity:MapCreationID(),
				class = entity:GetClass(),
				model = entity:GetModel() or "",
				label = MapEntityLabel(entity)
			}
		end
	elseif (mode == "element" and trace.HitWorld) then
		-- La geometría del mapa no es una entidad: se propone un punto en la superficie.
		result = {
			kind = "spawned",
			preset = "point",
			pos = ix.skillcheck.VectorToTable(trace.HitPos + trace.HitNormal * 8),
			ang = {0, 0, 0}
		}
	end

	if (!result) then
		return client:NotifyLocalized(mode == "target" and "scPickNotTarget" or "scPickNothing")
	end

	net.Start("ixSkillCheckPicked")
		net.WriteString(mode)
		net.WriteString(tag)
		ix.skillcheck.WriteTable(result)
	net.Send(client)
end)

net.Receive("ixSkillCheckTeleport", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return
	end

	local entity = state.bound[net.ReadUInt(32)]

	if (!IsValid(entity)) then
		return client:NotifyLocalized("scPickNothing")
	end

	-- delante del elemento, en el suelo más cercano
	local center = entity:WorldSpaceCenter()
	local forward = entity:GetForward()
	local target = center + forward * (entity:BoundingRadius() + 32)
	local ground = util.TraceLine({start = target, endpos = target - Vector(0, 0, 256), filter = entity})

	client:SetPos(ground.Hit and ground.HitPos or target)
	client:SetEyeAngles((center - client:EyePos()):Angle())
end)

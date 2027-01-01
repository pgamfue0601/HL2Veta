
local PLUGIN = PLUGIN

util.AddNetworkString("ixSkillCheckPublic")
util.AddNetworkString("ixSkillCheckUse")
util.AddNetworkString("ixSkillCheckEditor")
util.AddNetworkString("ixSkillCheckEditorSync")
util.AddNetworkString("ixSkillCheckEditorClose")
util.AddNetworkString("ixSkillCheckSave")
util.AddNetworkString("ixSkillCheckSaved")
util.AddNetworkString("ixSkillCheckDelete")
util.AddNetworkString("ixSkillCheckElements")
util.AddNetworkString("ixSkillCheckPick")
util.AddNetworkString("ixSkillCheckPicked")
util.AddNetworkString("ixSkillCheckTeleport")

local MAX_INTERACTIONS = 512
local MAX_INSTANCES = 64
local MAX_MAP_ENTITIES = 32
local PICK_DISTANCE = 4096

--[[
	Datos de una interacción (se guardan por mapa):
	{
		id, name, description, enabled, skill, difficulty, duration, cooldown, cooldownPerPlayer,
		requiredItem, actionText, blockUse,
		appearance = {preset, model, effect, skin},  -- aspecto de sus copias ("point" = punto invisible)
		instances = {{uid, pos, ang}, ...},          -- copias colocadas en el mapa
		nextInstance,
		mapEntities = {{mapID, class, model, label}, ...}, -- entidades del mapa en las que también está
		link,                                        -- también en todos los elementos de otra interacción (0 = no)
		results = {success = {...}, failure = {...}, fumble = {...}}
	}
	Cada elemento (copia o entidad del mapa) funciona por separado: lo usa una persona a la vez y tiene su propio
	tiempo de espera (salvo que el tiempo de espera sea por personaje).
]]

-- El estado vive en ix.skillcheck para sobrevivir a la recarga en caliente de Lua.
ix.skillcheck.state = ix.skillcheck.state or {}

local state = ix.skillcheck.state
state.nextID = state.nextID or 1
state.interactions = state.interactions or {} -- [id] = datos guardados
state.entities = state.entities or {}         -- [id] = {[uid] = entidad ix_interaction de cada copia}
state.bound = state.bound or {}               -- [id] = {entidad, ...} donde está disponible
state.boundSet = state.boundSet or {}         -- [id] = {[entidad] = true}
state.blockUse = state.blockUse or {}         -- [entidad] = true si alguna interacción bloquea su uso normal
state.cooldowns = state.cooldowns or {}       -- [id] = {entities = {[entidad] = fin}, chars = {[charID] = fin}}
state.active = state.active or {}             -- [jugador] = acción en curso
state.busy = state.busy or {}                 -- [entidad] = jugador que la está usando
state.editors = state.editors or {}           -- [jugador] = true con el editor abierto

--[[ Utilidades para las acciones ]]

function ix.skillcheck.GetOrigin(context)
	if (IsValid(context.entity)) then
		return context.entity:WorldSpaceCenter()
	elseif (IsValid(context.client)) then
		return context.client:WorldSpaceCenter()
	end

	return vector_origin
end

--- Entidades a las que apunta un parámetro "objetivo" (puede ser más de una si es otra interacción con copias).
function ix.skillcheck.ResolveTargets(ref, context)
	local result = {}

	if (!istable(ref) or ref.kind == "element") then
		result[1] = context.entity
	elseif (ref.kind == "map") then
		result[1] = ents.GetMapCreatedEntity(ref.mapID)
	elseif (ref.kind == "interaction") then
		for _, entity in ipairs(state.bound[ref.id] or {}) do
			result[#result + 1] = entity
		end
	end

	for i = #result, 1, -1 do
		if (!IsValid(result[i]) or result[i]:IsPlayer()) then
			table.remove(result, i)
		end
	end

	return result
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
	if (!interaction.enabled) then
		PLUGIN:CancelInteractionUsers(id)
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

-- Completa los campos que falten y convierte el formato antiguo (un único "element") al actual.
local function Normalize(interaction, id)
	interaction.id = id
	interaction.name = isstring(interaction.name) and interaction.name or ("#" .. id)
	interaction.description = isstring(interaction.description) and interaction.description or ""
	interaction.requiredItem = isstring(interaction.requiredItem) and interaction.requiredItem or ""
	interaction.actionText = isstring(interaction.actionText) and interaction.actionText or ""
	interaction.skill = isstring(interaction.skill) and interaction.skill or ""
	interaction.enabled = interaction.enabled != false
	interaction.difficulty = tonumber(interaction.difficulty) or 50
	interaction.duration = tonumber(interaction.duration) or 0
	interaction.cooldown = tonumber(interaction.cooldown) or 0

	local element = interaction.element

	if (istable(element)) then
		if (element.kind == "spawned") then
			interaction.appearance = {preset = element.preset, model = element.model, effect = element.effect,
				skin = element.skin}

			if (element.pos) then
				interaction.instances = {{uid = 1, pos = element.pos, ang = element.ang}}
			end
		elseif (element.kind == "map") then
			interaction.mapEntities = {{mapID = element.mapID, class = element.class, model = element.model,
				label = element.label}}
		elseif (element.kind == "link") then
			interaction.link = element.id
		end

		interaction.element = nil
	end

	local appearance = istable(interaction.appearance) and interaction.appearance or {}
	appearance.preset = ix.skillcheck.presets[appearance.preset] and appearance.preset or "point"
	appearance.model = isstring(appearance.model) and appearance.model or ""
	appearance.effect = ix.skillcheck.effects[appearance.effect] and appearance.effect or "none"
	appearance.skin = math.floor(tonumber(appearance.skin) or 0)
	interaction.appearance = appearance

	local instances = {}
	local nextInstance = math.floor(tonumber(interaction.nextInstance) or 1)

	for _, instance in ipairs(istable(interaction.instances) and interaction.instances or {}) do
		if (istable(instance) and istable(instance.pos)) then
			instance.uid = math.floor(tonumber(instance.uid) or nextInstance)
			nextInstance = math.max(nextInstance, instance.uid + 1)
			instances[#instances + 1] = instance
		end
	end

	interaction.instances = instances
	interaction.nextInstance = nextInstance

	local mapEntities = {}

	for _, entry in ipairs(istable(interaction.mapEntities) and interaction.mapEntities or {}) do
		if (istable(entry) and tonumber(entry.mapID)) then
			mapEntities[#mapEntities + 1] = entry
		end
	end

	interaction.mapEntities = mapEntities
	interaction.link = math.floor(tonumber(interaction.link) or 0)
	interaction.results = istable(interaction.results) and interaction.results or {}

	for _, key in ipairs(ix.skillcheck.RESULT_KEYS) do
		interaction.results[key] = ix.skillcheck.SanitizeActions(interaction.results[key])
	end
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	state.interactions = {}
	state.nextID = math.max(tonumber(data.nextID) or 1, 1)

	for _, interaction in ipairs(istable(data.list) and data.list or {}) do
		local id = istable(interaction) and tonumber(interaction.id)

		if (id) then
			Normalize(interaction, id)
			state.interactions[id] = interaction
			state.nextID = math.max(state.nextID, id + 1)
		end
	end

	self:SpawnAll()
end

--[[ Copias ]]

local function GetAppearanceModel(appearance)
	local preset = ix.skillcheck.presets[appearance.preset]

	if (preset and !preset.custom) then
		return preset.model or ""
	end

	return appearance.model or ""
end

local function FindInstance(interaction, uid)
	for index, instance in ipairs(interaction.instances) do
		if (instance.uid == uid) then
			return instance, index
		end
	end
end

--- Crea la entidad de una copia. snapNormal: recién colocada, se apoya en la superficie apuntada.
function PLUGIN:SpawnInstance(interaction, instance, snapNormal)
	local entity = ents.Create("ix_interaction")

	if (!IsValid(entity)) then
		return
	end

	local appearance = interaction.appearance

	entity:SetPos(ix.skillcheck.TableToVector(instance.pos))
	entity:SetAngles(ix.skillcheck.TableToAngle(instance.ang))
	entity:Spawn()
	entity:SetupElement(GetAppearanceModel(appearance), appearance.effect, interaction.id)
	entity.ixSkillCheckID = interaction.id
	entity.ixSkillCheckUID = instance.uid

	if (appearance.skin > 0 and appearance.skin < entity:SkinCount()) then
		entity:SetSkin(appearance.skin)
	end

	if (snapNormal) then
		local offset = math.abs(snapNormal.z) > 0.7 and -entity:OBBMins().z or -entity:OBBMins().x

		entity:SetPos(entity:GetPos() + snapNormal * offset)
		instance.pos = ix.skillcheck.VectorToTable(entity:GetPos())
	end

	state.entities[interaction.id] = state.entities[interaction.id] or {}
	state.entities[interaction.id][instance.uid] = entity

	return entity
end

local function RemoveEntity(entity)
	if (IsValid(entity)) then
		entity.ixSkillCheckRemoving = true
		entity:Remove()
	end
end

function PLUGIN:RemoveInstances(id)
	for _, entity in pairs(state.entities[id] or {}) do
		RemoveEntity(entity)
	end

	state.entities[id] = nil
end

function PLUGIN:RespawnInteraction(interaction)
	self:RemoveInstances(interaction.id)

	for _, instance in ipairs(interaction.instances) do
		self:SpawnInstance(interaction, instance)
	end
end

function PLUGIN:SpawnAll()
	-- se borra cualquier elemento que hubiera (también los que hayan quedado de una recarga) y se crean de nuevo
	for _, entity in ipairs(ents.FindByClass("ix_interaction")) do
		RemoveEntity(entity)
	end

	state.entities = {}

	for _, interaction in pairs(state.interactions) do
		for _, instance in ipairs(interaction.instances) do
			self:SpawnInstance(interaction, instance)
		end
	end

	self:Rebuild()
end

-- Copias y entidades del mapa propias de una interacción (sin contar el enlace).
function PLUGIN:GetOwnEntities(interaction)
	local list = {}

	for _, instance in ipairs(interaction.instances) do
		local entity = state.entities[interaction.id] and state.entities[interaction.id][instance.uid]

		if (IsValid(entity)) then
			list[#list + 1] = entity
		end
	end

	for _, entry in ipairs(interaction.mapEntities) do
		local entity = ents.GetMapCreatedEntity(entry.mapID)

		if (IsValid(entity)) then
			list[#list + 1] = entity
		end
	end

	return list
end

-- Recalcula dónde está cada interacción y lo envía a los jugadores.
function PLUGIN:Rebuild()
	local own = {}

	for id, interaction in pairs(state.interactions) do
		own[id] = self:GetOwnEntities(interaction)
	end

	state.bound = {}
	state.boundSet = {}
	state.blockUse = {}

	for id, interaction in pairs(state.interactions) do
		local list = {}
		local set = {}

		local function Add(entity)
			if (!set[entity]) then
				set[entity] = true
				list[#list + 1] = entity
			end
		end

		for _, entity in ipairs(own[id]) do
			Add(entity)
		end

		if (interaction.link > 0 and interaction.link != id and own[interaction.link]) then
			for _, entity in ipairs(own[interaction.link]) do
				Add(entity)
			end
		end

		state.bound[id] = list
		state.boundSet[id] = set

		if (interaction.enabled and interaction.blockUse) then
			for _, entity in ipairs(list) do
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
		local indices = {}

		for _, entity in ipairs(state.bound[id] or {}) do
			if (IsValid(entity)) then
				indices[#indices + 1] = entity:EntIndex()
			end
		end

		if (interaction.enabled and #indices > 0) then
			list[#list + 1] = {
				id = id,
				name = interaction.name,
				description = interaction.description,
				skill = interaction.skill,
				difficulty = showDifficulty and interaction.difficulty or nil,
				duration = interaction.duration,
				requiredItem = interaction.requiredItem != "" and interaction.requiredItem or nil,
				entities = indices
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

	local id, uid = entity.ixSkillCheckID, entity.ixSkillCheckUID

	if (id and uid) then
		if (state.entities[id] and state.entities[id][uid] == entity) then
			state.entities[id][uid] = nil
		end

		-- borrada por un administrador con la herramienta de borrar: la copia deja de existir
		local interaction = state.interactions[id]

		if (entity.ixSkillCheckDeleteOnRemove and interaction) then
			local _, index = FindInstance(interaction, uid)

			if (index) then
				table.remove(interaction.instances, index)
				self:SaveData()
			end
		end

		self:QueueRebuild()
		return
	end

	for _, set in pairs(state.boundSet) do
		if (set[entity]) then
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
	-- recarga en caliente: se normalizan los datos en memoria (por si cambió el formato) y se recrean las copias
	if (next(state.interactions)) then
		for id, interaction in pairs(state.interactions) do
			Normalize(interaction, id)
		end

		self:SpawnAll()
	end
end

--[[ Uso normal, pistola física y herramientas ]]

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
	local instance = interaction and FindInstance(interaction, entity.ixSkillCheckUID)

	if (!instance) then
		return
	end

	local physics = entity:GetPhysicsObject()

	if (IsValid(physics)) then
		physics:EnableMotion(false)
		physics:Sleep()
	end

	instance.pos = ix.skillcheck.VectorToTable(entity:GetPos())
	instance.ang = ix.skillcheck.AngleToTable(entity:GetAngles())

	self:SaveData()
	self:SyncEditors()
end

function PLUGIN:CanPlayerUnfreeze(client, entity)
	if (entity:GetClass() == "ix_interaction") then
		return false
	end
end

function PLUGIN:CanTool(client, trace, tool)
	local entity = trace.Entity

	if (IsValid(entity) and entity:GetClass() == "ix_interaction") then
		if (!ix.skillcheck.CanEdit(client)) then
			return false
		end

		if (tool == "remover") then
			entity.ixSkillCheckDeleteOnRemove = true
		end
	end
end

--[[ Pruebas ]]

local function CooldownLeft(interaction, character, entity)
	local data = state.cooldowns[interaction.id]

	if (!data) then
		return 0
	end

	local finish

	if (interaction.cooldownPerPlayer) then
		finish = data.chars[character:GetID()]
	else
		finish = data.entities[entity]
	end

	return math.max((finish or 0) - CurTime(), 0)
end

local function SetCooldown(interaction, character, entity)
	if ((interaction.cooldown or 0) <= 0) then
		return
	end

	local data = state.cooldowns[interaction.id] or {entities = {}, chars = {}}
	local finish = CurTime() + interaction.cooldown

	if (interaction.cooldownPerPlayer) then
		data.chars[character:GetID()] = finish
	else
		data.entities[entity] = finish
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

	if (!IsValid(entity) or !state.boundSet[id] or !state.boundSet[id][entity]) then
		return client:NotifyLocalized("scNotAvailable")
	end

	if (GetUseDistance(client, entity) > ix.skillcheck.USE_DISTANCE) then
		return client:NotifyLocalized("scTooFar")
	end

	if (state.active[client]) then
		return client:NotifyLocalized("scBusy")
	end

	if (IsValid(state.busy[entity]) and state.busy[entity] != client) then
		return client:NotifyLocalized("scInUse")
	end

	local wait = CooldownLeft(interaction, character, entity)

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

	SetCooldown(interaction, character, entity)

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
	state.busy[context.entity] = client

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

--- Corta a todos los que estén haciendo una interacción (al desactivarla, editarla o borrarla).
function PLUGIN:CancelInteractionUsers(id)
	for client, context in pairs(state.active) do
		if (context.interaction.id == id) then
			self:CancelAction(client, true)
		end
	end
end

function PLUGIN:ClearAction(client, context)
	state.active[client] = nil

	if (state.busy[context.entity] == client) then
		state.busy[context.entity] = nil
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
		-- copia con un dato extra para el editor: en cuántos sitios está disponible ahora mismo
		local copy = table.Copy(interaction)
		copy.bound = #(state.bound[id] or {})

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

local function AimTrace(client)
	local start = client:GetShootPos()

	return util.TraceLine({
		start = start,
		endpos = start + client:GetAimVector() * PICK_DISTANCE,
		filter = client
	})
end

--- Dónde colocar una copia según hacia dónde mira el administrador. Devuelve pos, ángulos y la normal de la
-- superficie (para apoyarla en ella), o nada si no apunta a ninguna superficie.
local function GetAimPlacement(client)
	local trace = AimTrace(client)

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

--- Valida lo que envía el formulario del editor. Las copias y entidades del mapa no vienen del formulario:
-- se gestionan al momento con ixSkillCheckElements y se conservan.
function PLUGIN:SanitizeInteraction(input, existing)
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

	-- Aspecto de las copias
	local appearance = istable(input.appearance) and input.appearance or {}
	local preset = ix.skillcheck.presets[appearance.preset] and appearance.preset or "point"
	local model = ""

	if (ix.skillcheck.presets[preset].custom) then
		model = ix.skillcheck.SanitizeParam({type = "model", default = ""}, appearance.model)

		if (model == "" or !util.IsValidModel(model)) then
			return nil, "scErrorModel"
		end
	end

	data.appearance = {
		preset = preset,
		model = model,
		effect = ix.skillcheck.effects[appearance.effect] and appearance.effect or "none",
		skin = math.Clamp(math.floor(tonumber(appearance.skin) or 0), 0, 31)
	}

	-- También en los elementos de otra interacción
	local link = math.floor(tonumber(input.link) or 0)

	if (link > 0 and (!state.interactions[link] or (existing and existing.id == link))) then
		link = 0
	end

	data.link = link

	-- Se conservan las copias y entidades del mapa que ya tuviera
	data.instances = existing and existing.instances or {}
	data.nextInstance = existing and existing.nextInstance or 1
	data.mapEntities = existing and existing.mapEntities or {}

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

	local data, problem = PLUGIN:SanitizeInteraction(input, existing)

	if (!data) then
		return client:NotifyLocalized("scInvalidData", L(problem, client))
	end

	if (!existing) then
		id = state.nextID
		state.nextID = state.nextID + 1
	else
		PLUGIN:CancelInteractionUsers(id)
	end

	data.id = id
	state.interactions[id] = data

	-- las copias solo se recrean si ha cambiado su aspecto
	if (existing and util.TableToJSON(existing.appearance) != util.TableToJSON(data.appearance)) then
		PLUGIN:RespawnInteraction(data)
	end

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

	PLUGIN:CancelInteractionUsers(id)
	PLUGIN:RemoveInstances(id)

	-- las interacciones enlazadas a esta se quedan solo con sus propios elementos
	state.interactions[id] = nil
	state.cooldowns[id] = nil

	PLUGIN:SaveData()
	PLUGIN:Rebuild()

	ix.log.AddRaw(string.format("%s eliminó la interacción #%d \"%s\".", client:Name(), id, interaction.name))
	client:NotifyLocalized("scDeleted")
end)

net.Receive("ixSkillCheckEditorClose", function(length, client)
	state.editors[client] = nil
end)

-- Copias y entidades del mapa: se aplican al momento, sin pasar por "Guardar".
net.Receive("ixSkillCheckElements", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return client:NotifyLocalized("scNoPermission")
	end

	if ((client.ixNextSkillCheckEdit or 0) > CurTime()) then
		return
	end

	client.ixNextSkillCheckEdit = CurTime() + 0.15

	local operation = net.ReadString()
	local id = net.ReadUInt(32)
	local interaction = state.interactions[id]

	if (!interaction) then
		return
	end

	if (operation == "place") then
		if (#interaction.instances >= MAX_INSTANCES) then
			return client:NotifyLocalized("scErrorInstanceLimit")
		end

		local pos, angles, normal = GetAimPlacement(client)

		if (!pos) then
			return client:NotifyLocalized("scPickNothing")
		end

		local instance = {
			uid = interaction.nextInstance,
			pos = ix.skillcheck.VectorToTable(pos),
			ang = ix.skillcheck.AngleToTable(angles)
		}

		interaction.nextInstance = interaction.nextInstance + 1
		interaction.instances[#interaction.instances + 1] = instance

		PLUGIN:SpawnInstance(interaction, instance, normal)
	elseif (operation == "remove") then
		local uid = net.ReadUInt(32)
		local _, index = FindInstance(interaction, uid)

		if (!index) then
			return
		end

		table.remove(interaction.instances, index)

		if (state.entities[id]) then
			RemoveEntity(state.entities[id][uid])
			state.entities[id][uid] = nil
		end
	elseif (operation == "addmap") then
		local entity = AimTrace(client).Entity

		if (!IsValid(entity) or entity:IsPlayer() or entity.ixSkillCheckID or entity:MapCreationID() <= 0) then
			return client:NotifyLocalized("scNotMapEntity")
		end

		if (#interaction.mapEntities >= MAX_MAP_ENTITIES) then
			return client:NotifyLocalized("scErrorInstanceLimit")
		end

		for _, entry in ipairs(interaction.mapEntities) do
			if (entry.mapID == entity:MapCreationID()) then
				return client:NotifyLocalized("scAlreadyAdded")
			end
		end

		interaction.mapEntities[#interaction.mapEntities + 1] = {
			mapID = entity:MapCreationID(),
			class = entity:GetClass(),
			model = entity:GetModel() or "",
			label = MapEntityLabel(entity)
		}
	elseif (operation == "removemap") then
		local mapID = net.ReadUInt(32)

		for index, entry in ipairs(interaction.mapEntities) do
			if (entry.mapID == mapID) then
				table.remove(interaction.mapEntities, index)
				break
			end
		end
	else
		return
	end

	PLUGIN:SaveData()
	PLUGIN:Rebuild()
end)

-- Herramienta de selección: copiar el aspecto de algo, o elegir el objetivo de una acción.
net.Receive("ixSkillCheckPick", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return
	end

	local mode = net.ReadString()
	local tag = net.ReadString()
	local entity = AimTrace(client).Entity
	local result

	if (IsValid(entity) and !entity:IsPlayer()) then
		local interactionID = entity.ixSkillCheckID

		if (mode == "target") then
			if (interactionID) then
				result = {kind = "interaction", id = interactionID}
			elseif (entity:MapCreationID() > 0) then
				result = {kind = "map", mapID = entity:MapCreationID(), label = MapEntityLabel(entity)}
			end
		elseif (mode == "appearance") then
			if (interactionID and state.interactions[interactionID]) then
				result = table.Copy(state.interactions[interactionID].appearance)
				result.skin = entity:GetSkin()
			elseif (util.IsValidModel(entity:GetModel() or "")) then
				result = {preset = "custom", model = string.lower(entity:GetModel()), skin = entity:GetSkin()}
			end
		end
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

-- Ir a un elemento: "instance" (uid de la copia), "map" (id de mapa) o "any" (el primero disponible).
net.Receive("ixSkillCheckTeleport", function(length, client)
	if (!ix.skillcheck.CanEdit(client)) then
		return
	end

	local id = net.ReadUInt(32)
	local kind = net.ReadString()
	local key = net.ReadUInt(32)
	local entity

	if (kind == "instance") then
		entity = state.entities[id] and state.entities[id][key]
	elseif (kind == "map") then
		entity = ents.GetMapCreatedEntity(key)
	else
		entity = state.bound[id] and state.bound[id][1]
	end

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

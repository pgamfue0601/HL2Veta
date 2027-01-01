
local PLUGIN = PLUGIN

PLUGIN.name = "Skill Checks"
PLUGIN.author = "HL2Veta"
PLUGIN.description = "Interacciones con el escenario resueltas con pruebas de habilidad, configurables desde un editor."

--[[
	Resumen
	-------
	- Los administradores crean interacciones con /SkillCheckEditor (o /EditorInteracciones). Cada una es una
	  plantilla que puede estar en varios elementos a la vez: copias colocadas con su modelo (o puntos
	  invisibles), entidades del mapa y los elementos de otra interacción. Cada elemento funciona por separado.
	- Los jugadores miran el elemento, pulsan E y eligen la interacción. El servidor tira
	  d100 + nivel de la habilidad contra la dificultad (la misma convención que /SkillRoll).
	- Éxito: barra de acción de Helix; al completarla se aplican las consecuencias de éxito. Cuanto mayor es el
	  margen, más corta es la barra. Si el jugador muere, se desconecta, cambia de personaje, aparta la vista o
	  se aleja, la acción se cancela sin consecuencias.
	- Fracaso o pifia: se aplican al momento las consecuencias de fracaso (o de pifia, si las tiene).
	- Las consecuencias son acciones predefinidas (sh_actions.lua) que el servidor valida; no hay Lua libre.
]]

ix.util.Include("sh_actions.lua")
ix.util.Include("sh_presets.lua")
ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")

ix.skillcheck.PRIVILEGE = "Helix - Manage Skill Checks"

CAMI.RegisterPrivilege({
	Name = ix.skillcheck.PRIVILEGE,
	MinAccess = "admin"
})

function ix.skillcheck.CanEdit(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, ix.skillcheck.PRIVILEGE, nil) == true
end

--[[ Configuración ]]
local CATEGORY = "Pruebas de habilidad"

ix.config.Add("skillCheckDice", 100, "Caras del dado de las pruebas (por defecto d100, como /SkillRoll).", nil, {
	data = {min = 2, max = 1000},
	category = CATEGORY
})

ix.config.Add("skillCheckCriticalMin", 96, "Tirada natural a partir de la cual es crítico (éxito automático). 0 = sin críticos.", nil, {
	data = {min = 0, max = 1000},
	category = CATEGORY
})

ix.config.Add("skillCheckFumbleMax", 5, "Tirada natural hasta la cual es pifia (fracaso automático). 0 = sin pifias.", nil, {
	data = {min = 0, max = 1000},
	category = CATEGORY
})

ix.config.Add("skillCheckGreatMargin", 20, "Margen sobre la dificultad para un éxito amplio.", nil, {
	data = {min = 1, max = 500},
	category = CATEGORY
})

ix.config.Add("skillCheckGreatDuration", 50, "Duración de la acción con un éxito amplio (% de la original).", nil, {
	data = {min = 1, max = 100},
	category = CATEGORY
})

ix.config.Add("skillCheckExceptionalMargin", 40, "Margen sobre la dificultad para un éxito excepcional.", nil, {
	data = {min = 1, max = 500},
	category = CATEGORY
})

ix.config.Add("skillCheckExceptionalDuration", 25, "Duración de la acción con un éxito excepcional (% de la original).", nil, {
	data = {min = 1, max = 100},
	category = CATEGORY
})

ix.config.Add("skillCheckCriticalDuration", 10, "Duración de la acción con un crítico (% de la original).", nil, {
	data = {min = 1, max = 100},
	category = CATEGORY
})

ix.config.Add("skillCheckMinDuration", 1, "Duración mínima de la acción en segundos, por mucho que se reduzca.", nil, {
	data = {min = 0.1, max = 30, decimals = 1},
	category = CATEGORY
})

ix.config.Add("skillCheckShowDifficulty", true, "Mostrar la dificultad a los jugadores (en el menú y en el chat).", nil, {
	category = CATEGORY
})

ix.config.Add("skillCheckXPSuccess", 5, "Experiencia de la habilidad al completar una acción con éxito. 0 = ninguna.", nil, {
	data = {min = 0, max = 200},
	category = CATEGORY
})

ix.config.Add("skillCheckXPFailure", 2, "Experiencia de la habilidad al fallar una prueba. 0 = ninguna.", nil, {
	data = {min = 0, max = 200},
	category = CATEGORY
})

--[[ Frases ]]
ix.lang.AddTable("spanish", {
	-- jugador
	scInteract = "Interactuar",
	scPressUse = "E para interactuar",
	scAttempt = "Intentar",
	scCancel = "Cancelar",
	scSkill = "Habilidad",
	scYourModifier = "Tu modificador",
	scDifficulty = "Dificultad",
	scDuration = "Duración",
	scRequiredItem = "Necesitas",
	scSeconds = "%s s",
	scChance = "Probabilidad aproximada",
	scDefaultAction = "Realizando: %s...",
	scNotAvailable = "Ahora mismo no puedes hacer eso.",
	scDisabled = "Esta interacción no está disponible.",
	scTooFar = "Estás demasiado lejos.",
	scBusy = "Ya estás haciendo otra cosa.",
	scInUse = "Otra persona ya lo está intentando.",
	scCooldown = "Tienes que esperar %d s antes de volver a intentarlo.",
	scCooldownMinutes = "Tienes que esperar %d min antes de volver a intentarlo.",
	scMissingItem = "Te hace falta: %s.",
	scInterrupted = "Has dejado la acción a medias.",
	scActionDone = "Has terminado: %s.",
	scRollFormat = "%s intenta «%s» (%s): %d + %d = %d%s. %s",
	scRollAgainst = " contra %d",
	scTierCritical = "¡Crítico!",
	scTierExceptional = "Éxito excepcional.",
	scTierGreat = "Éxito amplio.",
	scTierSuccess = "Éxito.",
	scTierFailure = "Fracaso.",
	scTierFumble = "¡Pifia!",

	-- editor
	cmdSkillCheckEditor = "Abre el editor de interacciones con pruebas de habilidad.",
	scEditorTitle = "Editor de interacciones",
	scNew = "Nueva",
	scSave = "Guardar",
	scDelete = "Eliminar",
	scDuplicate = "Duplicar",
	scTeleport = "Ir",
	scDeleteConfirm = "¿Eliminar la interacción «%s»?",
	scYes = "Sí",
	scNo = "No",
	scNoSelection = "Selecciona una interacción o crea una nueva.",
	scUnsaved = "(sin guardar)",
	scSaved = "Interacción guardada.",
	scDeleted = "Interacción eliminada.",
	scNoPermission = "No tienes permiso para editar interacciones.",
	scInvalidData = "Los datos de la interacción no son válidos: %s",
	scErrorName = "falta el nombre",
	scErrorSkill = "la habilidad no existe",
	scErrorModel = "el modelo no existe en el servidor",
	scErrorLimit = "se ha alcanzado el máximo de interacciones",
	scPickNothing = "No estás apuntando a nada utilizable.",
	scPickNotTarget = "Eso no se puede usar como objetivo (apunta a una entidad del mapa o a otro elemento).",

	scSectionGeneral = "General",
	scSectionCheck = "Prueba",
	scSectionResults = "Resultados",
	scName = "Nombre",
	scDescription = "Descripción",
	scEnabled = "Activada",
	scActionText = "Texto de la barra (vacío = «Realizando: nombre...»)",
	scBlockUse = "Bloquear el uso normal (E) de la entidad",
	scCooldownField = "Tiempo de espera (s, 0 = ninguno)",
	scCooldownPerPlayer = "Tiempo de espera por personaje (si no, cada elemento tiene el suyo)",
	scDurationField = "Duración de la acción (s, 0 = instantánea)",
	scDifficultyField = "Dificultad",
	scRequiredItemField = "Objeto necesario (no se gasta)",
	scNone = "(ninguno)",

	scKindMap = "Entidad del mapa",
	scSectionAppearance = "Aspecto de las copias",
	scSectionElements = "Dónde está",
	scElementSkin = "Skin",
	scAppearanceCopy = "Copiar de lo que apunto",
	scAppearanceHint = "Puedes elegir un predefinido, pegar la ruta de un modelo o copiarlo de cualquier objeto. Sin modelo, las copias son puntos invisibles (los administradores ven un marcador). Los cambios de aspecto se aplican a todas las copias al guardar.",
	scPlaceCopies = "Colocar copias",
	scAddMapEntity = "Añadir entidad del mapa",
	scPlacing = "Clic izquierdo: colocar una copia donde apuntas  —  Clic derecho: terminar",
	scPickingMap = "Clic izquierdo: añadir la entidad del mapa apuntada  —  Clic derecho: cancelar",
	scPickingAppearance = "Clic izquierdo: copiar el modelo apuntado  —  Clic derecho: cancelar",
	scPickingTarget = "Clic izquierdo: elegir el objetivo apuntado  —  Clic derecho: cancelar",
	scPlaceHint = "Las copias y entidades del mapa se añaden y quitan al momento, sin «Guardar». Cada una funciona por separado (una persona a la vez y su propio tiempo de espera). Las copias se mueven con la pistola física y se pueden borrar con la herramienta de borrar.",
	scCopyLabel = "Copia %d",
	scElementsNone = "Todavía no está en ningún sitio: coloca copias o añade una entidad del mapa.",
	scElementsSaveFirst = "Guarda la interacción para poder colocarla en el mapa.",
	scLinkField = "También en los elementos de",
	scErrorInstanceLimit = "Se ha alcanzado el máximo de elementos de esta interacción.",
	scNotMapEntity = "Eso no es una entidad del mapa (para objetos, usa «Colocar copias» con su modelo).",
	scAlreadyAdded = "Esa entidad ya está añadida.",
	scElementPreset = "Predefinido",
	scElementModel = "Modelo (ruta)",
	scElementEffect = "Efecto continuo",

	scResultSuccess = "Éxito (al completar la barra)",
	scResultFailure = "Fracaso",
	scResultFumble = "Pifia (vacío = usa las de fracaso)",
	scAddAction = "Añadir acción",
	scMoveUp = "Subir",
	scMoveDown = "Bajar",
	scRemove = "Quitar",
	scUseAim = "Apuntar",
	scTargetElement = "El propio elemento",
	scTargetMap = "Mapa: %s",
	scTargetInteraction = "Elemento de: %s",
	scThisInteraction = "(esta interacción)",

	-- acciones
	scActionMessagePlayer = "Mensaje al jugador",
	scActionMessageEnvironment = "Mensaje al entorno (/it)",
	scActionSound = "Sonido",
	scActionEffect = "Efecto visual",
	scActionGiveItem = "Dar objeto",
	scActionTakeItem = "Quitar objeto",
	scActionSpawnProp = "Crear objeto físico",
	scActionRemoveEntity = "Eliminar entidad",
	scActionEntityInput = "Cambiar estado de entidad",
	scActionEntitySkin = "Cambiar aspecto de entidad",
	scActionSetInteraction = "Activar/desactivar interacción",
	scActionDamage = "Daño al jugador",
	scActionWait = "Esperar",

	scParamText = "Texto",
	scParamStyle = "Forma",
	scParamSound = "Sonido",
	scParamLevel = "Volumen (dB)",
	scParamPitch = "Tono",
	scParamEffect = "Efecto",
	scParamScale = "Escala",
	scParamItem = "Objeto",
	scParamAmount = "Cantidad",
	scParamModel = "Modelo",
	scParamLifetime = "Desaparece tras (s, 0 = nunca)",
	scParamFrozen = "Congelado",
	scParamTarget = "Objetivo",
	scParamInput = "Orden",
	scParamSkin = "Skin",
	scParamBodygroup = "Bodygroup (índice, -1 = ninguno)",
	scParamBodygroupValue = "Valor del bodygroup",
	scParamInteraction = "Interacción",
	scParamState = "Estado",
	scParamSeconds = "Segundos",

	scStyleNotify = "Notificación",
	scStyleChat = "Chat privado",
	scStateEnable = "Activar",
	scStateDisable = "Desactivar",
	scStateToggle = "Alternar",

	scEffectSparks = "Chispas",
	scEffectElectric = "Descarga eléctrica",
	scEffectEnergy = "Destello de energía",
	scEffectDust = "Polvo",
	scEffectGlass = "Cristales",
	scEffectExplosion = "Explosión (sin daño)",

	scInputUnlock = "Desbloquear",
	scInputLock = "Bloquear",
	scInputOpen = "Abrir",
	scInputClose = "Cerrar",
	scInputToggle = "Alternar",
	scInputEnable = "Activar",
	scInputDisable = "Desactivar",
	scInputTurnOn = "Encender",
	scInputTurnOff = "Apagar",
	scInputPress = "Pulsar",
	scInputBreak = "Romper",

	-- elementos y efectos
	scEffectNone = "Ninguno",
	scEffectIdleSparks = "Chispas ocasionales",
	scEffectIdleSmoke = "Humo",
	scEffectIdleElectric = "Chisporroteo eléctrico",
	scEffectIdleGlow = "Brillo",
	scPresetCustom = "Modelo personalizado",
	scPresetPoint = "Punto invisible (sin modelo)",
	scPresetPowerbox = "Caja eléctrica",
	scPresetPowerboxSmall = "Caja eléctrica pequeña",
	scPresetKeypad = "Teclado numérico",
	scPresetCombineLock = "Cerradura Combine",
	scPresetCombineInterface = "Terminal Combine",
	scPresetConsole = "Consola",
	scPresetConsoleBox = "Caja de consola",
	scPresetServers = "Servidores",
	scPresetMonitor = "Monitor",
	scPresetRadio = "Radio",
	scPresetLockers = "Taquillas",
	scPresetFileCabinet = "Archivador",
	scPresetDresser = "Cómoda",
	scPresetFridge = "Nevera",
	scPresetVending = "Máquina expendedora",
	scPresetCrate = "Caja de madera",
	scPresetDumpster = "Contenedor",
	scPresetDrum = "Bidón",
	scPresetEngine = "Motor",
	scPresetSafe = "Caja fuerte"
})

ix.lang.AddTable("english", {
	scInteract = "Interact",
	scPressUse = "E to interact",
	scAttempt = "Attempt",
	scCancel = "Cancel",
	scSkill = "Skill",
	scYourModifier = "Your modifier",
	scDifficulty = "Difficulty",
	scDuration = "Duration",
	scRequiredItem = "Requires",
	scSeconds = "%s s",
	scChance = "Approximate chance",
	scDefaultAction = "Doing: %s...",
	scNotAvailable = "You can't do that right now.",
	scDisabled = "This interaction is not available.",
	scTooFar = "You are too far away.",
	scBusy = "You are already doing something else.",
	scInUse = "Someone else is already trying.",
	scCooldown = "You must wait %d s before trying again.",
	scCooldownMinutes = "You must wait %d min before trying again.",
	scMissingItem = "You need: %s.",
	scInterrupted = "You stopped halfway.",
	scActionDone = "You finished: %s.",
	scRollFormat = "%s attempts \"%s\" (%s): %d + %d = %d%s. %s",
	scRollAgainst = " vs %d",
	scTierCritical = "Critical!",
	scTierExceptional = "Exceptional success.",
	scTierGreat = "Great success.",
	scTierSuccess = "Success.",
	scTierFailure = "Failure.",
	scTierFumble = "Fumble!",

	cmdSkillCheckEditor = "Opens the skill check interaction editor.",
	scEditorTitle = "Interaction editor",
	scNew = "New",
	scSave = "Save",
	scDelete = "Delete",
	scDuplicate = "Duplicate",
	scTeleport = "Go",
	scDeleteConfirm = "Delete the interaction \"%s\"?",
	scYes = "Yes",
	scNo = "No",
	scNoSelection = "Select an interaction or create a new one.",
	scUnsaved = "(unsaved)",
	scSaved = "Interaction saved.",
	scDeleted = "Interaction deleted.",
	scNoPermission = "You are not allowed to edit interactions.",
	scInvalidData = "Invalid interaction data: %s",
	scErrorName = "missing name",
	scErrorSkill = "the skill does not exist",
	scErrorModel = "the model does not exist on the server",
	scErrorLimit = "the interaction limit has been reached",
	scPickNothing = "You are not aiming at anything usable.",
	scPickNotTarget = "That can't be used as a target (aim at a map entity or another element).",

	scSectionGeneral = "General",
	scSectionCheck = "Check",
	scSectionResults = "Results",
	scName = "Name",
	scDescription = "Description",
	scEnabled = "Enabled",
	scActionText = "Bar text (empty = \"Doing: name...\")",
	scBlockUse = "Block the entity's normal use (E)",
	scCooldownField = "Cooldown (s, 0 = none)",
	scCooldownPerPlayer = "Cooldown per character (otherwise each element has its own)",
	scDurationField = "Action duration (s, 0 = instant)",
	scDifficultyField = "Difficulty",
	scRequiredItemField = "Required item (not consumed)",
	scNone = "(none)",

	scKindMap = "Map entity",
	scSectionAppearance = "Appearance of the copies",
	scSectionElements = "Where it is",
	scElementSkin = "Skin",
	scAppearanceCopy = "Copy from what I aim at",
	scAppearanceHint = "Pick a preset, paste a model path or copy it from any prop. Without a model, copies are invisible points (admins see a marker). Appearance changes apply to every copy on save.",
	scPlaceCopies = "Place copies",
	scAddMapEntity = "Add map entity",
	scPlacing = "Left click: place a copy where you aim  —  Right click: finish",
	scPickingMap = "Left click: add the aimed map entity  —  Right click: cancel",
	scPickingAppearance = "Left click: copy the aimed model  —  Right click: cancel",
	scPickingTarget = "Left click: choose the aimed target  —  Right click: cancel",
	scPlaceHint = "Copies and map entities are added and removed instantly, without Save. Each one works separately (one person at a time and its own cooldown). Copies can be moved with the physgun and deleted with the remover tool.",
	scCopyLabel = "Copy %d",
	scElementsNone = "It isn't anywhere yet: place copies or add a map entity.",
	scElementsSaveFirst = "Save the interaction to place it in the map.",
	scLinkField = "Also on the elements of",
	scErrorInstanceLimit = "This interaction has reached its element limit.",
	scNotMapEntity = "That is not a map entity (for props, use Place copies with its model).",
	scAlreadyAdded = "That entity is already added.",
	scElementPreset = "Preset",
	scElementModel = "Model (path)",
	scElementEffect = "Idle effect",

	scResultSuccess = "Success (when the bar completes)",
	scResultFailure = "Failure",
	scResultFumble = "Fumble (empty = uses failure)",
	scAddAction = "Add action",
	scMoveUp = "Up",
	scMoveDown = "Down",
	scRemove = "Remove",
	scUseAim = "Aim",
	scTargetElement = "The element itself",
	scTargetMap = "Map: %s",
	scTargetInteraction = "Element of: %s",
	scThisInteraction = "(this interaction)",

	scActionMessagePlayer = "Message to player",
	scActionMessageEnvironment = "Message to surroundings (/it)",
	scActionSound = "Sound",
	scActionEffect = "Visual effect",
	scActionGiveItem = "Give item",
	scActionTakeItem = "Take item",
	scActionSpawnProp = "Spawn physics prop",
	scActionRemoveEntity = "Remove entity",
	scActionEntityInput = "Change entity state",
	scActionEntitySkin = "Change entity appearance",
	scActionSetInteraction = "Enable/disable interaction",
	scActionDamage = "Damage player",
	scActionWait = "Wait",

	scParamText = "Text",
	scParamStyle = "Style",
	scParamSound = "Sound",
	scParamLevel = "Volume (dB)",
	scParamPitch = "Pitch",
	scParamEffect = "Effect",
	scParamScale = "Scale",
	scParamItem = "Item",
	scParamAmount = "Amount",
	scParamModel = "Model",
	scParamLifetime = "Removed after (s, 0 = never)",
	scParamFrozen = "Frozen",
	scParamTarget = "Target",
	scParamInput = "Input",
	scParamSkin = "Skin",
	scParamBodygroup = "Bodygroup (index, -1 = none)",
	scParamBodygroupValue = "Bodygroup value",
	scParamInteraction = "Interaction",
	scParamState = "State",
	scParamSeconds = "Seconds",

	scStyleNotify = "Notification",
	scStyleChat = "Private chat",
	scStateEnable = "Enable",
	scStateDisable = "Disable",
	scStateToggle = "Toggle",

	scEffectSparks = "Sparks",
	scEffectElectric = "Electric discharge",
	scEffectEnergy = "Energy flash",
	scEffectDust = "Dust",
	scEffectGlass = "Glass",
	scEffectExplosion = "Explosion (no damage)",

	scInputUnlock = "Unlock",
	scInputLock = "Lock",
	scInputOpen = "Open",
	scInputClose = "Close",
	scInputToggle = "Toggle",
	scInputEnable = "Enable",
	scInputDisable = "Disable",
	scInputTurnOn = "Turn on",
	scInputTurnOff = "Turn off",
	scInputPress = "Press",
	scInputBreak = "Break",

	scEffectNone = "None",
	scEffectIdleSparks = "Occasional sparks",
	scEffectIdleSmoke = "Smoke",
	scEffectIdleElectric = "Electric crackle",
	scEffectIdleGlow = "Glow",
	scPresetCustom = "Custom model",
	scPresetPoint = "Invisible point (no model)",
	scPresetPowerbox = "Power box",
	scPresetPowerboxSmall = "Small power box",
	scPresetKeypad = "Keypad",
	scPresetCombineLock = "Combine lock",
	scPresetCombineInterface = "Combine terminal",
	scPresetConsole = "Console",
	scPresetConsoleBox = "Console box",
	scPresetServers = "Servers",
	scPresetMonitor = "Monitor",
	scPresetRadio = "Radio",
	scPresetLockers = "Lockers",
	scPresetFileCabinet = "File cabinet",
	scPresetDresser = "Dresser",
	scPresetFridge = "Fridge",
	scPresetVending = "Vending machine",
	scPresetCrate = "Wooden crate",
	scPresetDumpster = "Dumpster",
	scPresetDrum = "Drum",
	scPresetEngine = "Engine",
	scPresetSafe = "Safe"
})

--[[ Chat ]]
ix.skillcheck.TIER_PHRASES = {
	critical = "scTierCritical",
	exceptional = "scTierExceptional",
	great = "scTierGreat",
	success = "scTierSuccess",
	failure = "scTierFailure",
	fumble = "scTierFumble"
}

ix.skillcheck.TIER_COLORS = {
	critical = Color(255, 215, 90),
	exceptional = Color(140, 230, 140),
	great = Color(120, 210, 150),
	success = Color(110, 190, 150),
	failure = Color(220, 130, 110),
	fumble = Color(230, 70, 60)
}

-- Tirada visible para los que están cerca (mismo alcance que /SkillRoll).
ix.chat.Register("skillcheck", {
	color = Color(155, 111, 176),
	CanHear = ix.config.Get("chatRange", 280),
	deadCanChat = true,
	OnChatAdd = function(self, speaker, text, bAnonymous, data)
		data = data or {}

		local tier = ix.skillcheck.TIER_PHRASES[data.tier] and data.tier or "failure"
		local against = data.difficulty and L("scRollAgainst", data.difficulty) or ""

		chat.AddText(self.color, "** " .. L("scRollFormat",
			IsValid(speaker) and speaker:Name() or "?",
			tostring(data.name or "?"),
			ix.skillcheck.GetSkillName(data.skill),
			tonumber(data.roll) or 0, tonumber(data.modifier) or 0, tonumber(data.total) or 0,
			against, ""
		), ix.skillcheck.TIER_COLORS[tier], L(ix.skillcheck.TIER_PHRASES[tier]))
	end
})

-- Mensajes privados de las consecuencias ("Mensaje al jugador" con forma de chat).
ix.chat.Register("skillchecknotice", {
	color = Color(200, 190, 160),
	CanHear = function()
		return false
	end,
	deadCanChat = true,
	OnChatAdd = function(self, speaker, text)
		chat.AddText(self.color, "** " .. text)
	end
})

--[[ Comandos ]]
ix.command.Add("SkillCheckEditor", {
	description = "@cmdSkillCheckEditor",
	alias = {"EditorInteracciones", "InteractionEditor"},
	OnCheckAccess = function(self, client)
		return ix.skillcheck.CanEdit(client)
	end,
	OnRun = function(self, client)
		PLUGIN:OpenEditor(client)
	end
})

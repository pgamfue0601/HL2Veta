local PLUGIN = PLUGIN

PLUGIN.name = "Lip Sync"
PLUGIN.description = "Anima la cara, la cabeza y los brazos del personaje cuando habla, susurra o grita por el chat."
PLUGIN.author = "HL2Veta"
PLUGIN.schema = "Any"

-- Tipos de chat que animan al personaje.
--   amplitude: cuánto se abre la boca (1 = normal).
--   arms: fuerza de los gestos de brazos y manos (0 = sin gestos de brazos).
--   head: si hace gestos con la cabeza (asentir, negar...).
--   mood: gesto de la cara que se mantiene mientras dura la frase (nombres de flex; "*x" = left_x y right_x).
-- "scream" es el /Scream del plugin betterchat.
local shout = {
	amplitude = 1.35,
	arms = 1,
	head = true,
	shout = true,
	mood = {["*lowerer"] = 0.6, ["*upper_raiser"] = 0.45, wrinkler = 0.35, ["*cheek_raiser"] = 0.3}
}

PLUGIN.chatTypes = {
	ic = {amplitude = 1, arms = 0.85, head = true},
	w = {amplitude = 0.55, arms = 0, head = true, mood = {["*puckerer"] = 0.15}},
	y = shout,
	scream = shout
}

-- Gestos de HL2 (los de los ciudadanos en la campaña). Solo se usan los que existan en el modelo del jugador;
-- usa el comando de consola "ix_lipsync_gestures" para ver cuáles tiene tu modelo.
PLUGIN.gestures = {
	normal = {
		"g_palm_out_l", "g_palm_out_high_l", "g_palm_up_l", "g_palm_up_high_l", "g_puncuate", "g_present",
		"g_mid_relaxed_fist_accent", "g_lookatthis", "g_chestup", "g_point_l"
	},
	question = {"g_shrug", "g_open_shrug", "g_what", "g_palm_up_l", "g_palm_up_high_l", "g_armsout"},
	exclaim = {
		"g_armsout_high", "g_point", "g_point_swing", "g_fist_l", "g_fist_swing_across", "g_noway_big",
		"g_frustrated_point_l"
	},
	negate = {"g_noway_small", "g_noway_big"},
	head = {"hg_nod_left", "hg_nod_right", "hg_puncuate_down", "hg_nod_yes"},
	headYes = {"hg_nod_yes"},
	headNo = {"hg_headshake"}
}

-- Primeras palabras que cuentan como "sí" o "no" para asentir o negar con la cabeza.
PLUGIN.affirmWords = {
	["sí"] = true, si = true, sip = true, vale = true, claro = true, ok = true, okay = true, exacto = true,
	afirmativo = true, correcto = true, yes = true, yeah = true
}

PLUGIN.negateWords = {
	no = true, nop = true, nope = true, nah = true, nunca = true, ["jamás"] = true, jamas = true, negativo = true
}

ix.config.Add("lipSyncEnabled", true, "Si los personajes mueven la boca al hablar por el chat.", nil, {
	category = "Lip Sync"
})

ix.config.Add("lipSyncCharTime", 0.07, "Segundos que se mueve la boca por cada carácter del mensaje.", nil, {
	data = {min = 0.01, max = 0.3, decimals = 2},
	category = "Lip Sync"
})

ix.config.Add("lipSyncMinTime", 0.6, "Tiempo mínimo (en segundos) que se mueve la boca, aunque el mensaje sea muy corto.", nil, {
	data = {min = 0.1, max = 5, decimals = 1},
	category = "Lip Sync"
})

ix.config.Add("lipSyncMaxTime", 10, "Tiempo máximo (en segundos) que se mueve la boca, aunque el mensaje sea muy largo.", nil, {
	data = {min = 1, max = 60, decimals = 1},
	category = "Lip Sync"
})

ix.config.Add("lipSyncFaceScale", 1.3, "Cuánto se exageran las expresiones de la cara y la boca (1 = natural).", nil, {
	data = {min = 0.5, max = 2, decimals = 1},
	category = "Lip Sync"
})

ix.config.Add("lipSyncGestures", true, "Si los personajes gesticulan con brazos, manos y cabeza al hablar por el chat.", nil, {
	category = "Lip Sync"
})

ix.config.Add("lipSyncGestureScale", 1, "Fuerza de los gestos de brazos, manos y cabeza.", nil, {
	data = {min = 0.1, max = 1, decimals = 1},
	category = "Lip Sync"
})

if (CLIENT) then
	local GESTURE_ARMS = GESTURE_SLOT_CUSTOM
	local GESTURE_HEAD = GESTURE_SLOT_VCD

	-- Convierte {["*part"] = 0.5} en {left_part = 0.5, right_part = 0.5}.
	local function ExpandFlexes(flexes)
		local result = {}

		for name, weight in pairs(flexes or {}) do
			if (name:sub(1, 1) == "*") then
				result["left_" .. name:sub(2)] = weight
				result["right_" .. name:sub(2)] = weight
			else
				result[name] = weight
			end
		end

		return result
	end

	-- Formas de la boca (visemas). Usan los flex faciales de los modelos de HL2; si un modelo no tiene alguno, se ignora.
	local visemes = {
		A = {jaw_drop = 0.9, ["*part"] = 0.75, ["*mouth_drop"] = 0.5},
		E = {jaw_drop = 0.5, ["*part"] = 0.6, ["*stretcher"] = 0.65, ["*upper_raiser"] = 0.25, ["*corner_puller"] = 0.15},
		I = {jaw_drop = 0.25, ["*part"] = 0.55, ["*stretcher"] = 0.75, ["*corner_puller"] = 0.4, ["*cheek_raiser"] = 0.15},
		O = {jaw_drop = 0.65, ["*part"] = 0.6, ["*funneler"] = 0.8, ["*puckerer"] = 0.35},
		U = {jaw_drop = 0.25, ["*part"] = 0.35, ["*puckerer"] = 0.9, ["*funneler"] = 0.55},
		M = {presser = 0.7, chin_raiser = 0.2}, -- m, b, p, v: labios cerrados
		F = {jaw_drop = 0.12, ["*part"] = 0.3, bite = 0.7, ["*upper_raiser"] = 0.15}, -- f: labio inferior contra los dientes
		S = {jaw_drop = 0.15, ["*part"] = 0.5, ["*stretcher"] = 0.4}, -- s, z, c, x: dientes casi juntos
		C = {jaw_drop = 0.3, ["*part"] = 0.45}, -- resto de consonantes
		[" "] = {jaw_drop = 0.06, ["*part"] = 0.12}, -- entre palabras
		["."] = {} -- pausa por puntuación: boca cerrada
	}

	for key, flexes in pairs(visemes) do
		visemes[key] = ExpandFlexes(flexes)
	end

	for _, data in pairs(PLUGIN.chatTypes) do
		data.expandedMood = ExpandFlexes(data.mood)
	end

	-- Qué visema corresponde a cada letra. Lo que no esté aquí se trata como consonante ("C").
	local charVisemes = {}

	local function MapChars(chars, viseme)
		for char in string.gmatch(chars, utf8.charpattern) do
			charVisemes[char] = viseme
		end
	end

	MapChars("aáàâäAÁÀÂÄ", "A")
	MapChars("eéèêëEÉÈÊË", "E")
	MapChars("iíìîïyIÍÌÎÏY", "I")
	MapChars("oóòôöOÓÒÔÖ", "O")
	MapChars("uúùûüwUÚÙÛÜW", "U")
	MapChars("mbpvMBPV", "M")
	MapChars("fF", "F")
	MapChars("szcxSZCX", "S")
	MapChars(" \t", " ")
	MapChars(".,;:!?¡¿…", ".")

	-- Cejas y gestos de la cara se mueven más despacio que la boca.
	local slowFlexes = {}

	for _, name in ipairs({
		"left_inner_raiser", "right_inner_raiser", "left_outer_raiser", "right_outer_raiser",
		"left_lowerer", "right_lowerer", "wrinkler", "left_cheek_raiser", "right_cheek_raiser"
	}) do
		slowFlexes[name] = true
	end

	-- Flex de la boca que también mueve el chat de voz.
	local voiceFlexes = {"jaw_drop", "left_part", "right_part", "left_mouth_drop", "right_mouth_drop"}

	local mouthSpeed = 22
	local slowSpeed = 6

	-- IDs de flex y de secuencia por modelo (false si el modelo no lo tiene).
	local flexCache = {}
	local sequenceCache = {}

	local function GetFlexID(client, name)
		local model = client:GetModel()
		local cache = flexCache[model]

		if (!cache) then
			cache = {}
			flexCache[model] = cache
		end

		local id = cache[name]

		if (id == nil) then
			id = client:GetFlexIDByName(name) or false
			cache[name] = id
		end

		return id or nil
	end

	local function GetSequenceID(client, name)
		local model = client:GetModel()
		local cache = sequenceCache[model]

		if (!cache) then
			cache = {}
			sequenceCache[model] = cache
		end

		local id = cache[name]

		if (id == nil) then
			id = client:LookupSequence(name)
			id = (id and id > 0) and id or false
			cache[name] = id
		end

		return id or nil
	end

	-- Elige un gesto al azar de la lista que exista en el modelo, intentando no repetir el anterior.
	local function PickGesture(client, poolName, lastSequence)
		local available = {}

		for _, name in ipairs(PLUGIN.gestures[poolName] or {}) do
			local sequence = GetSequenceID(client, name)

			if (sequence and sequence != lastSequence) then
				available[#available + 1] = sequence
			end
		end

		if (#available == 0) then
			return
		end

		return available[math.random(#available)]
	end

	local function CanGesture(client)
		return client:Alive() and !client:InVehicle() and !client:IsWepRaised()
			and !client:GetNetVar("actEnterAngle") and client:GetMoveType() != MOVETYPE_NOCLIP
	end

	local function StartGesture(client, state, slot, sequence, weight)
		local duration = client:SequenceDuration(sequence)

		if (!duration or duration <= 0) then
			return
		end

		client:AddVCDSequenceToGestureSlot(slot, sequence, 0, true)
		client:AnimSetGestureWeight(slot, 0)

		state.gestures[slot] = {
			start = CurTime(),
			duration = duration,
			weight = weight,
			sequence = sequence
		}

		state.lastSequence[slot] = sequence

		return duration
	end

	-- Primera palabra del mensaje, en minúsculas y sin signos.
	local function GetFirstWord(text)
		text = text:gsub("[¡¿]", ""):lower()

		local word = text:match("^[%s%p]*([^%s]+)")

		return word and word:gsub("%p+$", "") or ""
	end

	-- Convierte el texto en una secuencia de visemas, uno por carácter, con fuerza ligeramente aleatoria y algunas
	-- palabras enfatizadas.
	local function BuildSequence(text, emphasisChance)
		local sequence = {}
		local wordStart = true

		for char in string.gmatch(text, utf8.charpattern) do
			local viseme = charVisemes[char] or "C"
			local entry = {viseme = viseme, strength = math.Rand(0.75, 1.15)}

			if (viseme == " " or viseme == ".") then
				wordStart = true
			elseif (wordStart) then
				wordStart = false

				if (math.random() < emphasisChance) then
					entry.emphasis = true
					entry.strength = entry.strength * 1.25
				end
			end

			sequence[#sequence + 1] = entry

			-- Las pausas de puntuación duran el doble.
			if (viseme == ".") then
				sequence[#sequence + 1] = entry
			end
		end

		-- Cerrar la boca al terminar la frase.
		sequence[#sequence + 1] = {viseme = ".", strength = 0}

		return sequence
	end

	-- Solo llega a los jugadores que están en rango de oír el mensaje, así que no hace falta red extra.
	function PLUGIN:MessageReceived(client, info)
		if (!ix.config.Get("lipSyncEnabled", true)) then
			return
		end

		local chatData = self.chatTypes[info.chatType]

		if (!chatData or !IsValid(client) or !client:Alive()) then
			return
		end

		local text = info.text or ""
		local length = text:utf8len() or #text
		local maxTime = ix.config.Get("lipSyncMaxTime", 10)
		local duration = math.Clamp(
			length * ix.config.Get("lipSyncCharTime", 0.07),
			ix.config.Get("lipSyncMinTime", 0.6),
			maxTime
		)

		local state = client.ixLipSync
		local curTime = CurTime()

		if (!state) then
			state = {
				queue = {},
				weights = {},
				gestures = {},
				lastSequence = {},
				offset = math.Rand(0, 100),
				lastUpdate = RealTime()
			}

			client.ixLipSync = state
		end

		if (#state.queue == 0) then
			state.start = curTime

			-- Los gestos empiezan un poco después que la voz, como al hablar de verdad.
			state.nextArms = math.max(state.nextArms or 0, curTime + math.Rand(0.15, 0.4))
			state.nextHead = math.max(state.nextHead or 0, curTime + math.Rand(0.25, 0.6))
		end

		-- Si ya estaba hablando, la frase nueva se encadena detrás, sin pasar del tiempo máximo en total.
		local queued = state.start - curTime

		for _, item in ipairs(state.queue) do
			queued = queued + item.duration
		end

		duration = math.min(duration, maxTime - queued)

		if (duration < 0.3) then
			return
		end

		local question = text:find("?", 1, true) != nil
		local exclaim = text:find("!", 1, true) != nil
		local firstWord = GetFirstWord(text)
		local affirm = self.affirmWords[firstWord]
		local negate = self.negateWords[firstWord]

		-- Primer gesto de brazos según lo que se dice.
		local armsSpecial

		if (negate) then
			armsSpecial = "negate"
		elseif (chatData.shout or exclaim) then
			armsSpecial = "exclaim"
		elseif (question) then
			armsSpecial = "question"
		end

		state.queue[#state.queue + 1] = {
			sequence = BuildSequence(text, chatData.shout and 0.5 or 0.3),
			duration = duration,
			amplitude = chatData.amplitude or 1,
			mood = chatData.expandedMood,
			question = question,
			exclaim = exclaim,
			arms = chatData.arms or 0,
			armsSpecial = armsSpecial,
			armsPool = chatData.shout and "exclaim" or "normal",
			head = chatData.head,
			headSpecial = (affirm and "headYes") or (negate and "headNo") or nil,

			-- Pequeña asimetría por frase: nadie mueve los dos lados de la cara exactamente igual.
			left = math.Rand(0.88, 1.12),
			right = math.Rand(0.88, 1.12)
		}
	end

	-- Gestos de brazos, manos y cabeza.
	function PLUGIN:UpdateGestures(client, state, item, curTime, remaining)
		local canGesture = CanGesture(client)
		local gestureScale = ix.config.Get("lipSyncGestureScale", 1)

		if (item and canGesture and ix.config.Get("lipSyncGestures", true)) then
			-- Brazos y manos: un gesto, una pausa, otro gesto... mientras quede frase por delante.
			if (item.arms > 0 and !state.gestures[GESTURE_ARMS] and curTime >= (state.nextArms or 0) and remaining > 0.8) then
				local poolName = item.armsPool

				if (item.armsSpecial and !item.usedArmsSpecial) then
					poolName = item.armsSpecial
					item.usedArmsSpecial = true
				end

				local sequence = PickGesture(client, poolName, state.lastSequence[GESTURE_ARMS])
					or PickGesture(client, "normal", state.lastSequence[GESTURE_ARMS])
				local duration = sequence and StartGesture(client, state, GESTURE_ARMS, sequence, item.arms * gestureScale)

				state.nextArms = curTime + (duration or 1) + math.Rand(0.3, 1.2)
			end

			-- Cabeza: asentir/negar si la frase empieza por "sí"/"no"; si no, algún cabeceo suelto. Espera a que termine el
			-- gesto de llevarse la mano a la oreja que GMod hace mientras se escribe, porque usa el mismo slot.
			local earGesture = client:IsTyping() or (client:GetTable().ChatGestureWeight or 0) > 0

			if (item.head and !earGesture and !state.gestures[GESTURE_HEAD] and curTime >= (state.nextHead or 0)) then
				local poolName

				if (item.headSpecial and !item.usedHeadSpecial) then
					poolName = item.headSpecial
					item.usedHeadSpecial = true
				elseif (remaining > 0.6 and math.random() < 0.7) then
					poolName = "head"
				end

				local sequence = poolName and PickGesture(client, poolName, state.lastSequence[GESTURE_HEAD])
				local duration = sequence and StartGesture(client, state, GESTURE_HEAD, sequence, gestureScale)

				state.nextHead = curTime + (duration or 0.5) + math.Rand(1, 2.5)
			end
		end

		-- Peso de cada gesto: entra y sale suavemente. Si deja de poder gesticular (saca el arma, se sube a un vehículo...)
		-- el gesto se corta con un fundido rápido.
		for slot, gesture in pairs(state.gestures) do
			local elapsed = curTime - gesture.start

			if (!canGesture) then
				gesture.duration = math.min(gesture.duration, elapsed + 0.25)
			end

			if (elapsed >= gesture.duration) then
				client:AnimSetGestureWeight(slot, 0)
				state.gestures[slot] = nil
			else
				local envelope = math.Clamp(math.min(elapsed / 0.25, (gesture.duration - elapsed) / 0.3), 0, 1)

				client:AnimSetGestureWeight(slot, gesture.weight * envelope)
			end
		end
	end

	-- Calcula y aplica la animación de este frame. Devuelve false si el jugador no está hablando por chat.
	function PLUGIN:UpdateLipSync(client)
		local state = client.ixLipSync

		if (!state) then
			return false
		end

		local curTime = CurTime()
		local realTime = RealTime()
		local delta = math.min(realTime - state.lastUpdate, 0.1)
		local queue = state.queue

		state.lastUpdate = realTime

		if (!client:Alive()) then
			table.Empty(queue)
		end

		-- Pasar a la siguiente frase cuando termina la actual.
		local item = queue[1]

		while (item and curTime >= state.start + item.duration) do
			table.remove(queue, 1)
			state.start = state.start + item.duration
			item = queue[1]
		end

		local targets = {}
		local remaining = 0

		if (item) then
			local faceScale = ix.config.Get("lipSyncFaceScale", 1.3)
			local progress = math.max(curTime - state.start, 0) / item.duration
			local entry = item.sequence[math.min(math.floor(progress * #item.sequence) + 1, #item.sequence)]
			local scale = item.amplitude * entry.strength

			remaining = state.start + item.duration - curTime

			for i = 2, #queue do
				remaining = remaining + queue[i].duration
			end

			-- Boca: el visema del carácter actual.
			for name, weight in pairs(visemes[entry.viseme]) do
				targets[name] = weight * scale
			end

			-- Gesto según el tipo de chat (gritar, susurrar...).
			if (item.mood) then
				for name, weight in pairs(item.mood) do
					targets[name] = math.max(targets[name] or 0, weight)
				end
			end

			-- Cejas: se mueven al hablar, saltan en las palabras enfatizadas, se levantan al final de una pregunta y al
			-- exclamar.
			local time = curTime + state.offset
			local wander = math.max(math.sin(time * 1.9) * math.sin(time * 0.7 + 1), 0)
			local inner = 0.35 * wander * item.amplitude
			local outer = 0.25 * wander * item.amplitude

			if (entry.emphasis) then
				inner = inner + 0.15
				outer = outer + 0.3
			end

			if (item.question and progress > 0.6) then
				inner = inner + 0.55
				outer = outer + 0.4
			end

			if (item.exclaim and progress > 0.7) then
				outer = outer + 0.35
			end

			targets.left_inner_raiser = math.max(targets.left_inner_raiser or 0, inner)
			targets.right_inner_raiser = math.max(targets.right_inner_raiser or 0, inner)
			targets.left_outer_raiser = math.max(targets.left_outer_raiser or 0, outer)
			targets.right_outer_raiser = math.max(targets.right_outer_raiser or 0, outer)

			-- Exageración y asimetría izquierda/derecha.
			for name, weight in pairs(targets) do
				if (name:sub(1, 5) == "left_") then
					weight = weight * item.left
				elseif (name:sub(1, 6) == "right_") then
					weight = weight * item.right
				end

				targets[name] = math.min(weight * faceScale, 1)
			end
		end

		self:UpdateGestures(client, state, item, curTime, remaining)

		-- Suavizado: cada flex va hacia su objetivo poco a poco, así las formas se mezclan como al hablar de verdad.
		local weights = state.weights
		local mouthFactor = 1 - math.exp(-delta * mouthSpeed)
		local slowFactor = 1 - math.exp(-delta * slowSpeed)
		local active = next(state.gestures) != nil

		for name in pairs(targets) do
			weights[name] = weights[name] or 0
		end

		for name, weight in pairs(weights) do
			local factor = slowFlexes[name] and slowFactor or mouthFactor
			local newWeight = Lerp(factor, weight, targets[name] or 0)

			weights[name] = newWeight

			if (newWeight > 0.005) then
				active = true
			end
		end

		-- Ha terminado y todo está relajado: se deja la cara a cero y vuelve el comportamiento normal (voz).
		if (!item and !active) then
			for name in pairs(weights) do
				local id = GetFlexID(client, name)

				if (id) then
					client:SetFlexWeight(id, 0)
				end
			end

			client.ixLipSync = nil
			return false
		end

		for name, weight in pairs(weights) do
			local id = GetFlexID(client, name)

			if (id) then
				client:SetFlexWeight(id, weight)
			end
		end

		-- Si además habla por voz más fuerte, la voz manda en la boca.
		if (client:IsSpeaking()) then
			local voice = math.Clamp(client:VoiceVolume() * 2, 0, 2)

			for _, name in ipairs(voiceFlexes) do
				local id = GetFlexID(client, name)

				if (id and voice > (weights[name] or 0)) then
					client:SetFlexWeight(id, voice)
				end
			end
		end

		return true
	end

	-- GMod mueve la boca en GM:MouthMoveAnimation (pensado para el chat de voz). Se llama directamente y no pasa por
	-- hook.Run, así que hay que envolver la función del gamemode.
	function PLUGIN:InitializedPlugins()
		local gamemode = GAMEMODE

		gamemode.ixLipSyncBaseMouth = gamemode.ixLipSyncBaseMouth or gamemode.MouthMoveAnimation

		function gamemode:MouthMoveAnimation(client)
			if (!PLUGIN:UpdateLipSync(client)) then
				return self.ixLipSyncBaseMouth(self, client)
			end
		end
	end

	-- Lista los gestos que tiene el modelo de tu personaje y cuáles de la lista del plugin existen.
	concommand.Add("ix_lipsync_gestures", function(client)
		if (!IsValid(client)) then
			return
		end

		local found = {}

		for _, name in pairs(client:GetSequenceList() or {}) do
			if (name:find("^g_") or name:find("^hg_") or name:find("^bg_") or name:find("^p_")) then
				found[#found + 1] = name
			end
		end

		table.sort(found)

		MsgN("[Lip Sync] Modelo: ", client:GetModel())
		MsgN("[Lip Sync] Gestos del modelo (", #found, "): ", table.concat(found, ", "))

		for poolName, names in SortedPairs(PLUGIN.gestures) do
			local available, missing = {}, {}

			for _, name in ipairs(names) do
				if (GetSequenceID(client, name)) then
					available[#available + 1] = name
				else
					missing[#missing + 1] = name
				end
			end

			MsgN(string.format("[Lip Sync] %s -> usa: %s | no existen: %s", poolName,
				#available > 0 and table.concat(available, ", ") or "-",
				#missing > 0 and table.concat(missing, ", ") or "-"))
		end
	end)
end


local PLUGIN = PLUGIN

--[[
	Dibujado del cigarrillo en la boca (solo en el cliente).

	Cada cliente crea un ClientsideModel por jugador que fuma y lo coloca en PostPlayerDraw a partir de la
	matriz de ValveBiped.Bip01_Head1, así que sigue a la cabeza en cualquier animación. Se borra en cuanto
	el jugador deja de fumar, desaparece o el plugin se recarga.

	Modelo models/phycinnew.mdl, tal como se dibuja (con su animación "idle"): un cilindro de 4,385 x 0,4
	unidades a lo largo del eje X local, centrado en el origen, con el filtro en -X y la punta en +X.
]]

local SCALE = 0.65            -- escala del cigarrillo respecto al modelo original (largo y grosor)
local HALF_LENGTH = 2.1924 * SCALE -- mitad del largo ya escalado
local INSERT_DEPTH = 0.35    -- parte del filtro que queda entre los labios
local DROOP = 12             -- grados que cae hacia abajo respecto a la dirección de la cara
local OUTWARD = 15           -- grados que se abre hacia el lado en el que está (sigue la curva de la boca)
local BURNT_LENGTH = 0.45    -- fracción del largo que queda al consumirse (filtro y colilla)
local SMOKE_DISTANCE = 1024  -- a partir de esta distancia no se emite humo
local FIRST_PERSON_DISTANCE = 15 -- si la cámara está así de cerca de la boca propia, no se dibuja

-- Dirección del cigarrillo en el espacio de Head1 (+X hacia la coronilla, -Y hacia delante de la cara,
-- +Z hacia el lado de la boca en el que se coloca, ver LIPS_SIDE en sh_plugin.lua).
local DIRECTION = Vector(
	-math.sin(math.rad(DROOP)),
	-math.cos(math.rad(DROOP)) * math.cos(math.rad(OUTWARD)),
	math.cos(math.rad(DROOP)) * math.sin(math.rad(OUTWARD))
)
local LOCAL_ANGLE = DIRECTION:Angle()

local EMBER_MATERIAL = Material("sprites/light_glow02_add")
local SMOKE_MATERIALS = {}

for i = 1, 9 do
	SMOKE_MATERIALS[i] = "particle/smokesprites_000" .. i
end

-- Al recargar el plugin, quita los modelos de la carga anterior para que no queden huérfanos.
if (IX_SMOKING_MODELS) then
	for _, model in pairs(IX_SMOKING_MODELS) do
		if (IsValid(model)) then
			model:Remove()
		end
	end
end

IX_SMOKING_MODELS = {}

local models = IX_SMOKING_MODELS
local states = {}
local emitter

local function RemoveCigarette(client)
	local model = models[client]

	if (IsValid(model)) then
		model:Remove()
	end

	models[client] = nil
	states[client] = nil
end

local function GetCigarette(client, path)
	local model = models[client]

	-- Si cambia el tipo de cigarrillo, se vuelve a crear con el modelo nuevo.
	if (IsValid(model) and string.lower(model:GetModel() or "") != string.lower(path)) then
		model:Remove()
		model = nil
	end

	if (!IsValid(model)) then
		model = ClientsideModel(path, RENDERGROUP_OPAQUE)

		if (!IsValid(model)) then
			return
		end

		model:SetNoDraw(true)
		models[client] = model
	end

	return model
end

local function GetEmitter()
	if (!emitter) then
		emitter = ParticleEmitter(vector_origin)
	end

	return emitter
end

local function SmokeParticle(position, velocity, startSize, endSize, alpha, dieTime)
	local particle = GetEmitter():Add(SMOKE_MATERIALS[math.random(#SMOKE_MATERIALS)], position)

	if (particle) then
		particle:SetVelocity(velocity)
		particle:SetDieTime(dieTime)
		particle:SetStartAlpha(alpha)
		particle:SetEndAlpha(0)
		particle:SetStartSize(startSize)
		particle:SetEndSize(endSize)
		particle:SetRoll(math.Rand(0, 360))
		particle:SetRollDelta(math.Rand(-0.5, 0.5))
		particle:SetColor(200, 200, 200)
		particle:SetAirResistance(60)
		particle:SetGravity(Vector(0, 0, math.Rand(4, 8)))
	end
end

function PLUGIN:PostPlayerDraw(client)
	local cigarette = client:GetNetVar("cigarette")

	if (!cigarette) then
		if (models[client]) then
			RemoveCigarette(client)
		end

		return
	end

	local head = client:LookupBone(self.headBone)
	local matrix = head and client:GetBoneMatrix(head)
	local lips = self:GetLipPosition(client)

	if (!matrix or !lips) then
		return
	end

	local origin, angles = matrix:GetTranslation(), matrix:GetAngles()
	local lipsWorld = LocalToWorld(lips, angle_zero, origin, angles)

	-- En primera persona (cámara pegada a la boca propia) el cigarrillo taparía la vista.
	if (client == LocalPlayer() and EyePos():DistToSqr(lipsWorld) < FIRST_PERSON_DISTANCE * FIRST_PERSON_DISTANCE) then
		return
	end

	local model = GetCigarette(client, cigarette[3] or self.cigaretteModel)

	if (!model) then
		return
	end

	-- Se va consumiendo desde la punta: el filtro se queda fijo entre los labios.
	local startTime, endTime = cigarette[1] or 0, cigarette[2] or 1
	local progress = math.Clamp((CurTime() - startTime) / math.max(endTime - startTime, 1), 0, 1)
	local length = Lerp(progress, 1, BURNT_LENGTH)

	local filter = lips - DIRECTION * INSERT_DEPTH
	local position, angle = LocalToWorld(filter + DIRECTION * (HALF_LENGTH * length), LOCAL_ANGLE, origin, angles)

	local scale = Matrix()
	scale:Scale(Vector(SCALE * length, SCALE, SCALE))
	model:EnableMatrix("RenderMultiply", scale)

	model:SetPos(position)
	model:SetAngles(angle)
	model:SetupBones()
	model:DrawModel()

	local state = states[client]

	if (!state) then
		state = {nextDrag = CurTime() + math.Rand(2, 6)}
		states[client] = state
	end

	local tip = LocalToWorld(filter + DIRECTION * (HALF_LENGTH * 2 * length), angle_zero, origin, angles)

	-- Brasa: más viva mientras da una calada.
	local dragging = state.dragEnd and CurTime() < state.dragEnd
	local size = (dragging and 1.6 or 0.9) + math.sin(CurTime() * 12) * 0.15

	render.SetMaterial(EMBER_MATERIAL)
	render.DrawSprite(tip, size, size, dragging and Color(255, 120, 40) or Color(255, 80, 20, 200))

	state.tip = tip
	state.lips = lipsWorld
	state.forward = angle:Forward()
	state.drawn = CurTime()
end

function PLUGIN:Think()
	local now = CurTime()
	local eyePos = EyePos()

	for client, model in pairs(models) do
		if (!IsValid(client) or !client:GetNetVar("cigarette")) then
			RemoveCigarette(client)
			continue
		end

		local state = states[client]

		-- Solo hay humo si el jugador se ha dibujado hace poco (visible y cerca).
		if (!state or !state.drawn or now - state.drawn > 0.25 or eyePos:DistToSqr(state.tip) > SMOKE_DISTANCE * SMOKE_DISTANCE) then
			continue
		end

		-- Hilo de humo de la punta: suave y espaciado para no tapar la cara.
		if ((state.nextWisp or 0) < now) then
			state.nextWisp = now + math.Rand(0.8, 1.4)
			SmokeParticle(state.tip, VectorRand() * 0.8 + Vector(0, 0, math.Rand(2, 4)), 0.3, math.Rand(1.5, 2.5), 18, math.Rand(1.5, 2.2))
		end

		-- Calada: la brasa se aviva y después sale una bocanada por la boca.
		if (now > state.nextDrag) then
			state.dragEnd = now + 1.5
			state.exhaleAt = now + 2.3
			state.nextDrag = now + math.Rand(9, 16)
		end

		if (state.exhaleAt and now > state.exhaleAt) then
			state.exhaleAt = nil

			for _ = 1, 8 do
				local velocity = state.forward * math.Rand(10, 18) + VectorRand() * 3 + Vector(0, 0, -2)
				SmokeParticle(state.lips, velocity, 1, math.Rand(6, 10), 45, math.Rand(2.5, 3.5))
			end
		end
	end
end

function PLUGIN:EntityRemoved(entity)
	if (models[entity]) then
		RemoveCigarette(entity)
	end
end

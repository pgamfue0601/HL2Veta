
-- Elemento colocado por el editor de interacciones (con modelo o como punto invisible).
-- Lo crea y lo guarda el plugin "skillchecks": no se genera desde el menú Q.

ENT.Type = "anim"
ENT.PrintName = "Interacción"
ENT.Category = "Helix"
ENT.Spawnable = false
ENT.AdminOnly = true
ENT.bNoPersist = true
ENT.RenderGroup = RENDERGROUP_BOTH

local POINT_SIZE = 6

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "InteractionID")
	self:NetworkVar("Bool", 0, "IsPoint")
	self:NetworkVar("String", 0, "EffectID")
end

function ENT:GetEntityMenu(client)
	return ix.skillcheck.BuildMenu and ix.skillcheck.BuildMenu(self) or {}
end

if (SERVER) then
	function ENT:Initialize()
		-- El modelo y la física los pone ENT:SetupElement; aquí solo un estado seguro por si falla.
		if (self:GetModel() == nil or self:GetModel() == "") then
			self:SetModel("models/props_junk/popcan01a.mdl")
		end
	end

	--- Prepara el elemento: model = "" lo convierte en un punto invisible.
	function ENT:SetupElement(model, effect, interactionID)
		self:SetInteractionID(interactionID or 0)
		self:SetEffectID(effect or "none")

		if (model == "" or !util.IsValidModel(model)) then
			self:SetIsPoint(true)
			self:SetModel("models/props_junk/popcan01a.mdl")
			self:SetMoveType(MOVETYPE_NONE)
			self:SetSolid(SOLID_BBOX)
			self:SetCollisionBounds(Vector(-POINT_SIZE, -POINT_SIZE, -POINT_SIZE), Vector(POINT_SIZE, POINT_SIZE, POINT_SIZE))
			self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
			self:DrawShadow(false)

			return
		end

		self:SetIsPoint(false)
		self:SetModel(model)
		self:SetMoveType(MOVETYPE_VPHYSICS)

		if (self:PhysicsInit(SOLID_VPHYSICS)) then
			local physics = self:GetPhysicsObject()

			if (IsValid(physics)) then
				physics:EnableMotion(false)
				physics:Sleep()
			end
		else
			-- modelo sin física: caja con su tamaño
			self:SetMoveType(MOVETYPE_NONE)
			self:SetSolid(SOLID_BBOX)
			self:SetCollisionBounds(self:OBBMins(), self:OBBMaxs())
		end
	end

	function ENT:OnTakeDamage()
	end

	function ENT:CanTool(client)
		return ix.skillcheck.CanEdit(client)
	end

	function ENT:CanProperty(client)
		return ix.skillcheck.CanEdit(client)
	end
else
	local markerMaterial = Material("sprites/light_glow02_add")
	local markerColor = Color(120, 200, 255)
	local glowColor = Color(255, 220, 150)

	-- Material totalmente transparente para el modelo de relleno de los puntos. En GMod las funciones del motor
	-- (como DrawModel) no se pueden sustituir desde la entidad, y el menú E de Helix llama a DrawModel
	-- directamente: con este material tampoco se ve ahí.
	local INVISIBLE = "ixSkillCheckInvisible"

	CreateMaterial(INVISIBLE, "VertexLitGeneric", {
		["$basetexture"] = "color/white",
		["$translucent"] = "1",
		["$alpha"] = "0",
		["$nocull"] = "1"
	})

	function ENT:UpdatePointMaterial()
		local material = self:GetIsPoint() and ("!" .. INVISIBLE) or ""

		if (self:GetMaterial() != material) then
			self:SetMaterial(material)
		end
	end

	function ENT:Draw()
		self:UpdatePointMaterial()

		if (!self:GetIsPoint()) then
			self:DrawModel()
		end
	end

	function ENT:DrawTranslucent()
		local center = self:WorldSpaceCenter()

		-- Los puntos invisibles solo se marcan para quien puede editarlos.
		if (self:GetIsPoint() and ix.skillcheck.CanEdit(LocalPlayer())) then
			local pulse = 18 + math.sin(CurTime() * 3) * 4

			render.SetMaterial(markerMaterial)
			render.DrawSprite(center, pulse, pulse, markerColor)
		end

		if (self:GetEffectID() == "glow") then
			local size = 24 + math.sin(CurTime() * 2) * 6

			render.SetMaterial(markerMaterial)
			render.DrawSprite(center, size, size, glowColor)
		end
	end

	function ENT:Think()
		self:UpdatePointMaterial()

		local effect = ix.skillcheck.effects[self:GetEffectID()]

		if (!effect or !effect.Think or !effect.interval) then
			return
		end

		-- solo cerca del jugador, para no gastar en efectos que nadie ve
		local time = CurTime()

		if ((self.ixNextEffect or 0) <= time) then
			self.ixNextEffect = time + math.Rand(effect.interval[1], effect.interval[2])

			if (LocalPlayer():GetPos():DistToSqr(self:GetPos()) < 1048576) then
				effect.Think(self)
			end
		end

		self:SetNextClientThink(time + 0.05)

		return true
	end

	function ENT:OnRemove()
		if (self.ixSkillCheckEmitter) then
			self.ixSkillCheckEmitter:Finish()
			self.ixSkillCheckEmitter = nil
		end
	end

	function ENT:OnPopulateEntityInfo(container)
		if (ix.skillcheck.PopulateInfo) then
			ix.skillcheck.PopulateInfo(self, container)
		end
	end
end

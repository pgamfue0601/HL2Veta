
--[[
	Elementos predefinidos que el editor puede colocar en el escenario, y efectos continuos que pueden llevar.
	Para añadir uno: ix.skillcheck.RegisterPreset("id", {name = "frase o texto", model = "models/...mdl", effect = "id"})
	model = "" crea un punto invisible (interacción abstracta: los jugadores ven el indicador, los admins un marcador).
	Todos los modelos de esta lista vienen con Half-Life 2 (comprobados en los VPK del juego).
]]

--[[ Efectos continuos (solo visuales, en el cliente) ]]
ix.skillcheck.RegisterEffect("none", {name = "scEffectNone"})

local function EffectOrigin(entity)
	return entity:WorldSpaceCenter()
end

ix.skillcheck.RegisterEffect("sparks", {
	name = "scEffectIdleSparks",
	interval = {2, 6},
	Think = CLIENT and function(entity)
		local data = EffectData()
		data:SetOrigin(EffectOrigin(entity) + VectorRand() * 4)
		data:SetNormal(VectorRand():GetNormalized())
		data:SetMagnitude(1)
		data:SetScale(1)
		data:SetRadius(2)

		util.Effect("ManhackSparks", data)
		entity:EmitSound("ambient/energy/spark" .. math.random(1, 6) .. ".wav", 60, math.random(90, 110), 0.4)
	end or nil
})

ix.skillcheck.RegisterEffect("electric", {
	name = "scEffectIdleElectric",
	interval = {0.6, 2.5},
	Think = CLIENT and function(entity)
		local data = EffectData()
		data:SetOrigin(EffectOrigin(entity) + VectorRand() * 6)
		data:SetNormal(VectorRand():GetNormalized())
		data:SetMagnitude(1)
		data:SetScale(0.5)

		util.Effect("StunstickImpact", data)

		if (math.random() < 0.4) then
			entity:EmitSound("ambient/energy/zap" .. math.random(1, 3) .. ".wav", 55, math.random(95, 110), 0.3)
		end
	end or nil
})

ix.skillcheck.RegisterEffect("smoke", {
	name = "scEffectIdleSmoke",
	interval = {0.15, 0.3},
	Think = CLIENT and function(entity)
		local emitter = entity.ixSkillCheckEmitter

		if (!emitter) then
			emitter = ParticleEmitter(entity:GetPos())
			entity.ixSkillCheckEmitter = emitter
		end

		local top = entity:GetPos() + Vector(0, 0, entity:OBBMaxs().z)
		local particle = emitter:Add("particle/smokesprites_000" .. math.random(1, 9), top + VectorRand() * 3)

		if (particle) then
			particle:SetVelocity(Vector(math.Rand(-4, 4), math.Rand(-4, 4), math.Rand(18, 30)))
			particle:SetDieTime(math.Rand(2.5, 4))
			particle:SetStartAlpha(40)
			particle:SetEndAlpha(0)
			particle:SetStartSize(math.Rand(3, 6))
			particle:SetEndSize(math.Rand(18, 28))
			particle:SetRoll(math.Rand(0, 360))
			particle:SetRollDelta(math.Rand(-0.5, 0.5))
			particle:SetColor(90, 90, 90)
			particle:SetAirResistance(20)
		end
	end or nil
})

ix.skillcheck.RegisterEffect("glow", {
	name = "scEffectIdleGlow",
	-- se dibuja en ENT:DrawTranslucent, sin Think
})

--[[ Elementos ]]
ix.skillcheck.RegisterPreset("point", {name = "scPresetPoint", model = ""})
ix.skillcheck.RegisterPreset("custom", {name = "scPresetCustom", custom = true})

ix.skillcheck.RegisterPreset("powerbox", {name = "scPresetPowerbox", model = "models/props_lab/powerbox01a.mdl", effect = "sparks"})
ix.skillcheck.RegisterPreset("powerbox_small", {name = "scPresetPowerboxSmall", model = "models/props_lab/powerbox02a.mdl"})
ix.skillcheck.RegisterPreset("keypad", {name = "scPresetKeypad", model = "models/props_lab/keypad.mdl"})
ix.skillcheck.RegisterPreset("combine_lock", {name = "scPresetCombineLock", model = "models/props_combine/combine_lock01.mdl"})
ix.skillcheck.RegisterPreset("combine_interface", {name = "scPresetCombineInterface", model = "models/props_combine/combine_interface001.mdl"})
ix.skillcheck.RegisterPreset("console", {name = "scPresetConsole", model = "models/props_combine/breenconsole.mdl"})
ix.skillcheck.RegisterPreset("console_box", {name = "scPresetConsoleBox", model = "models/props_c17/consolebox01a.mdl"})
ix.skillcheck.RegisterPreset("servers", {name = "scPresetServers", model = "models/props_lab/servers.mdl"})
ix.skillcheck.RegisterPreset("monitor", {name = "scPresetMonitor", model = "models/props_lab/monitor01a.mdl"})
ix.skillcheck.RegisterPreset("radio", {name = "scPresetRadio", model = "models/props_lab/reciever01a.mdl"})
ix.skillcheck.RegisterPreset("lockers", {name = "scPresetLockers", model = "models/props_c17/lockers001a.mdl"})
ix.skillcheck.RegisterPreset("file_cabinet", {name = "scPresetFileCabinet", model = "models/props_wasteland/controlroom_filecabinet002a.mdl"})
ix.skillcheck.RegisterPreset("dresser", {name = "scPresetDresser", model = "models/props_c17/furnituredresser001a.mdl"})
ix.skillcheck.RegisterPreset("fridge", {name = "scPresetFridge", model = "models/props_c17/furniturefridge001a.mdl"})
ix.skillcheck.RegisterPreset("vending", {name = "scPresetVending", model = "models/props_interiors/vendingmachinesoda01a.mdl"})
ix.skillcheck.RegisterPreset("crate", {name = "scPresetCrate", model = "models/props_junk/wood_crate001a.mdl"})
ix.skillcheck.RegisterPreset("dumpster", {name = "scPresetDumpster", model = "models/props_junk/trashdumpster01a.mdl"})
ix.skillcheck.RegisterPreset("drum", {name = "scPresetDrum", model = "models/props_c17/oildrum001.mdl"})
ix.skillcheck.RegisterPreset("engine", {name = "scPresetEngine", model = "models/props_c17/trappropeller_engine.mdl", effect = "smoke"})
ix.skillcheck.RegisterPreset("safe", {name = "scPresetSafe", model = "models/props_lab/securitybank.mdl"})

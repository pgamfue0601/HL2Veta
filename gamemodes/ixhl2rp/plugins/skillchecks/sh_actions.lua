
--[[
	Acciones que se pueden encadenar en los resultados (éxito, fracaso y pifia) de una interacción.
	El editor genera sus campos a partir de "params" y el servidor valida cada valor con
	ix.skillcheck.SanitizeParam antes de guardarlo. Para añadir una acción nueva basta con registrarla aquí.

	Tipos de parámetro: text, number, bool, choice, item, sound, model, target (entidad), interaction.
	Run(context, params) solo existe en el servidor; context = {client, character, interaction, entity, result}.
	La acción "wait" la gestiona directamente el ejecutor (retrasa las siguientes).
]]

local function Origin(context)
	return ix.skillcheck.GetOrigin(context)
end

ix.skillcheck.RegisterAction("message_player", {
	name = "scActionMessagePlayer",
	params = {
		{key = "text", type = "text", label = "scParamText", default = "", maxLength = 256},
		{key = "style", type = "choice", label = "scParamStyle", default = "notify", options = {
			{"notify", "scStyleNotify"},
			{"chat", "scStyleChat"}
		}}
	},
	Run = SERVER and function(context, params)
		if (!IsValid(context.client) or params.text == "") then
			return
		end

		if (params.style == "chat") then
			ix.chat.Send(context.client, "skillchecknotice", params.text, false, {context.client})
		else
			context.client:Notify(params.text)
		end
	end or nil
})

ix.skillcheck.RegisterAction("message_environment", {
	name = "scActionMessageEnvironment",
	params = {
		{key = "text", type = "text", label = "scParamText", default = "", maxLength = 256}
	},
	Run = SERVER and function(context, params)
		-- Se usa el chat "it" de Helix: lo oyen los que están cerca del personaje.
		if (IsValid(context.client) and params.text != "") then
			ix.chat.Send(context.client, "it", params.text)
		end
	end or nil
})

ix.skillcheck.RegisterAction("play_sound", {
	name = "scActionSound",
	params = {
		{key = "sound", type = "sound", label = "scParamSound", default = "buttons/button9.wav"},
		{key = "level", type = "number", label = "scParamLevel", default = 75, min = 50, max = 140},
		{key = "pitch", type = "number", label = "scParamPitch", default = 100, min = 50, max = 200}
	},
	Run = SERVER and function(context, params)
		if (params.sound != "") then
			sound.Play(params.sound, Origin(context), params.level, params.pitch, 1)
		end
	end or nil
})

-- Efectos del motor permitidos (util.Effect); no hacen daño.
ix.skillcheck.ENGINE_EFFECTS = {
	{"ManhackSparks", "scEffectSparks"},
	{"StunstickImpact", "scEffectElectric"},
	{"cball_explode", "scEffectEnergy"},
	{"ThumperDust", "scEffectDust"},
	{"GlassImpact", "scEffectGlass"},
	{"Explosion", "scEffectExplosion"}
}

ix.skillcheck.RegisterAction("effect", {
	name = "scActionEffect",
	params = {
		{key = "effect", type = "choice", label = "scParamEffect", default = "ManhackSparks", options = ix.skillcheck.ENGINE_EFFECTS},
		{key = "scale", type = "number", label = "scParamScale", default = 1, min = 0.1, max = 5, decimals = 1}
	},
	Run = SERVER and function(context, params)
		local data = EffectData()
		data:SetOrigin(Origin(context))
		data:SetNormal(Vector(0, 0, 1))
		data:SetMagnitude(params.scale)
		data:SetScale(params.scale)
		data:SetRadius(16 * params.scale)

		util.Effect(params.effect, data, true, true)
	end or nil
})

ix.skillcheck.RegisterAction("give_item", {
	name = "scActionGiveItem",
	params = {
		{key = "item", type = "item", label = "scParamItem", default = ""},
		{key = "amount", type = "number", label = "scParamAmount", default = 1, min = 1, max = 20}
	},
	Run = SERVER and function(context, params)
		local character = context.character

		if (params.item == "" or !character or !IsValid(context.client)) then
			return
		end

		local inventory = character:GetInventory()

		-- Si no cabe en el inventario, se deja en el suelo junto al personaje.
		for _ = 1, params.amount do
			if (!inventory:Add(params.item)) then
				ix.item.Spawn(params.item, context.client)
			end
		end
	end or nil
})

ix.skillcheck.RegisterAction("take_item", {
	name = "scActionTakeItem",
	params = {
		{key = "item", type = "item", label = "scParamItem", default = ""},
		{key = "amount", type = "number", label = "scParamAmount", default = 1, min = 1, max = 20}
	},
	Run = SERVER and function(context, params)
		local character = context.character

		if (params.item == "" or !character) then
			return
		end

		local removed = 0

		for _, item in ipairs(character:GetInventory():GetItemsByUniqueID(params.item)) do
			if (removed >= params.amount) then
				break
			end

			item:Remove()
			removed = removed + 1
		end
	end or nil
})

ix.skillcheck.RegisterAction("spawn_prop", {
	name = "scActionSpawnProp",
	params = {
		{key = "model", type = "model", label = "scParamModel", default = "models/props_junk/cardboard_box004a.mdl"},
		{key = "lifetime", type = "number", label = "scParamLifetime", default = 0, min = 0, max = 3600},
		{key = "frozen", type = "bool", label = "scParamFrozen", default = false}
	},
	Run = SERVER and function(context, params)
		if (params.model == "" or !util.IsValidModel(params.model)) then
			return
		end

		local prop = ents.Create("prop_physics")
		prop:SetModel(params.model)
		prop:SetPos(Origin(context) + Vector(0, 0, 16))
		prop:Spawn()

		local physics = prop:GetPhysicsObject()

		if (IsValid(physics) and params.frozen) then
			physics:EnableMotion(false)
		end

		if (params.lifetime > 0) then
			SafeRemoveEntityDelayed(prop, params.lifetime)
		end
	end or nil
})

ix.skillcheck.RegisterAction("remove_entity", {
	name = "scActionRemoveEntity",
	params = {
		{key = "target", type = "target", label = "scParamTarget"}
	},
	Run = SERVER and function(context, params)
		local entity = ix.skillcheck.ResolveTarget(params.target, context)

		-- Los elementos del plugin vuelven a aparecer al reiniciar o al guardar la interacción en el editor.
		if (IsValid(entity) and !entity:IsPlayer()) then
			entity:Remove()
		end
	end or nil
})

-- Entradas de entidad permitidas (Fire): abrir/cerrar/bloquear puertas, activar mecanismos...
ix.skillcheck.ENTITY_INPUTS = {
	{"Unlock", "scInputUnlock"},
	{"Lock", "scInputLock"},
	{"Open", "scInputOpen"},
	{"Close", "scInputClose"},
	{"Toggle", "scInputToggle"},
	{"Enable", "scInputEnable"},
	{"Disable", "scInputDisable"},
	{"TurnOn", "scInputTurnOn"},
	{"TurnOff", "scInputTurnOff"},
	{"Press", "scInputPress"},
	{"Break", "scInputBreak"}
}

ix.skillcheck.RegisterAction("entity_input", {
	name = "scActionEntityInput",
	params = {
		{key = "target", type = "target", label = "scParamTarget"},
		{key = "input", type = "choice", label = "scParamInput", default = "Unlock", options = ix.skillcheck.ENTITY_INPUTS}
	},
	Run = SERVER and function(context, params)
		local entity = ix.skillcheck.ResolveTarget(params.target, context)

		if (IsValid(entity) and !entity:IsPlayer()) then
			entity:Fire(params.input)
		end
	end or nil
})

ix.skillcheck.RegisterAction("entity_skin", {
	name = "scActionEntitySkin",
	params = {
		{key = "target", type = "target", label = "scParamTarget"},
		{key = "skin", type = "number", label = "scParamSkin", default = 0, min = 0, max = 31},
		{key = "bodygroup", type = "number", label = "scParamBodygroup", default = -1, min = -1, max = 31},
		{key = "value", type = "number", label = "scParamBodygroupValue", default = 0, min = 0, max = 31}
	},
	Run = SERVER and function(context, params)
		local entity = ix.skillcheck.ResolveTarget(params.target, context)

		if (!IsValid(entity) or entity:IsPlayer()) then
			return
		end

		if (params.skin < entity:SkinCount()) then
			entity:SetSkin(params.skin)
		end

		if (params.bodygroup >= 0 and params.bodygroup < entity:GetNumBodyGroups()) then
			entity:SetBodygroup(params.bodygroup, params.value)
		end
	end or nil
})

ix.skillcheck.RegisterAction("set_interaction", {
	name = "scActionSetInteraction",
	params = {
		{key = "interaction", type = "interaction", label = "scParamInteraction", default = 0},
		{key = "state", type = "choice", label = "scParamState", default = "disable", options = {
			{"enable", "scStateEnable"},
			{"disable", "scStateDisable"},
			{"toggle", "scStateToggle"}
		}}
	},
	Run = SERVER and function(context, params)
		local id = params.interaction == 0 and context.interaction.id or params.interaction

		ix.skillcheck.SetEnabled(id, params.state)
	end or nil
})

ix.skillcheck.RegisterAction("damage", {
	name = "scActionDamage",
	params = {
		{key = "amount", type = "number", label = "scParamAmount", default = 10, min = 1, max = 100}
	},
	Run = SERVER and function(context, params)
		if (IsValid(context.client) and context.client:Alive()) then
			local attacker = IsValid(context.entity) and context.entity or game.GetWorld()
			context.client:TakeDamage(params.amount, attacker, attacker)
		end
	end or nil
})

ix.skillcheck.RegisterAction("wait", {
	name = "scActionWait",
	params = {
		{key = "seconds", type = "number", label = "scParamSeconds", default = 1, min = 0.1, max = 60, decimals = 1}
	}
})

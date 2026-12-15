
Schema.name = "HL2 RP"
Schema.author = "nebulous.cloud"
Schema.description = "A schema based on Half-Life 2."

-- Include netstream
ix.util.Include("libs/thirdparty/sh_netstream2.lua")

ix.util.Include("sh_configs.lua")
ix.util.Include("sh_commands.lua")

ix.util.Include("cl_schema.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("sh_hooks.lua")
ix.util.Include("sh_voices.lua")
ix.util.Include("sv_schema.lua")
ix.util.Include("sv_hooks.lua")

ix.util.Include("meta/sh_player.lua")
ix.util.Include("meta/sv_player.lua")
ix.util.Include("meta/sh_character.lua")

ix.flag.Add("v", "Access to light blackmarket goods.")
ix.flag.Add("V", "Access to heavy blackmarket goods.")

ix.anim.SetModelClass("models/eliteghostcp.mdl", "metrocop")
ix.anim.SetModelClass("models/eliteshockcp.mdl", "metrocop")
ix.anim.SetModelClass("models/leet_police2.mdl", "metrocop")
ix.anim.SetModelClass("models/sect_police2.mdl", "metrocop")
ix.anim.SetModelClass("models/policetrench.mdl", "metrocop")
ix.anim.SetModelClass("models/mamont/mamont_helix.mdl", "metrocop")

-- Protección Civil sin máscara (addon "Unmasked MetroPolice NPCs"): los masculinos usan las animaciones
-- de la metropolice; sin esto Helix los trata como ciudadanos y se quedan en pose T al moverse con un arma.
-- Los femeninos usan las animaciones de Alyx, así que se quedan como "citizen_female".
for i = 1, 16 do
	ix.anim.SetModelClass("models/npc/normal/hl2_malecp" .. i .. ".mdl", "metrocop")
end

-- Algunos modelos incluyen animaciones de varios esqueletos (ciudadano, soldado Combine y metropolice) y
-- el motor escoge al azar entre las secuencias de una misma actividad: p. ej. con ACT_IDLE el mamont a veces
-- hace "Idle1" del soldado Combine (pose de sujetar un arma sin tenerla). Forzamos las secuencias de la
-- metropolice por nombre. Se mantiene la clase "metrocop" porque /act y la porra dependen de ese nombre.
local FIXED_IDLE_SEQUENCES = {
	["models/mamont/mamont_helix.mdl"] = {
		[ACT_IDLE] = "batonidle1",
		[ACT_IDLE_ANGRY_MELEE] = "batonangryidle1",
		[ACT_IDLE_SMG1] = "smg1idle1",
		[ACT_IDLE_ANGRY_SMG1] = "smg1angryidle1"
	}
}

function Schema:TranslateActivity(client, act)
	local sequences = FIXED_IDLE_SEQUENCES[string.lower(client:GetModel())]

	if (!sequences) then
		return
	end

	local result = GAMEMODE:TranslateActivity(client, act)
	local sequence = result and sequences[result]

	if (sequence) then
		local index = client:LookupSequence(sequence)

		if (index > 0) then
			client:GetTable().CalcSeqOverride = index
		end
	end

	return result
end

-- Helix solo carga un nivel de carpetas dentro de items/. Cargamos también las subcarpetas de
-- armor_parts (armor_parts/metrocop/sh_x.lua...) con la base "base_armor_parts".
do
	local directory = engine.ActiveGamemode() .. "/schema/items/armor_parts"
	local _, folders = file.Find(directory .. "/*", "LUA")

	for _, folder in ipairs(folders or {}) do
		for _, v in ipairs(file.Find(directory .. "/" .. folder .. "/*.lua", "LUA")) do
			ix.item.Load(directory .. "/" .. folder .. "/" .. v, "base_armor_parts")
		end
	end
end

function Schema:ZeroNumber(number, length)
	local amount = math.max(0, length - string.len(number))
	return string.rep("0", amount)..tostring(number)
end

function Schema:IsCombineRank(text, rank)
	return string.find(text, "[%D+]"..rank.."[%D+]")
end

do
	local CLASS = {}
	CLASS.color = Color(150, 100, 100)
	CLASS.format = "Dispatch broadcasts \"%s\""

	function CLASS:CanSay(speaker, text)
		if (!speaker:IsDispatch()) then
			speaker:NotifyLocalized("notAllowed")

			return false
		end
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, text))
	end

	ix.chat.Register("dispatch", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(75, 150, 50)
	CLASS.format = "%s radios in \"%s\""

	function CLASS:CanHear(speaker, listener)
		local character = listener:GetCharacter()
		local inventory = character:GetInventory()
		local bHasRadio = false

		for k, v in pairs(inventory:GetItemsByUniqueID("handheld_radio", true)) do
			if (v:GetData("enabled", false) and speaker:GetCharacter():GetData("frequency") == character:GetData("frequency")) then
				bHasRadio = true
				break
			end
		end

		return bHasRadio
	end

	function CLASS:OnChatAdd(speaker, text)
		text = speaker:HasCombineVoice() and string.format("<:: %s ::>", text) or text
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("radio", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(255, 255, 175)
	CLASS.format = "%s radios in \"%s\""

	function CLASS:GetColor(speaker, text)
		if (LocalPlayer():GetEyeTrace().Entity == speaker) then
			return Color(175, 255, 175)
		end

		return self.color
	end

	function CLASS:CanHear(speaker, listener)
		if (ix.chat.classes.radio:CanHear(speaker, listener)) then
			return false
		end

		local chatRange = ix.config.Get("chatRange", 280)

		return (speaker:GetPos() - listener:GetPos()):LengthSqr() <= (chatRange * chatRange)
	end

	function CLASS:OnChatAdd(speaker, text)
		text = speaker:HasCombineVoice() and string.format("<:: %s ::>", text) or text
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("radio_eavesdrop", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(175, 125, 100)
	CLASS.format = "%s requests \"%s\""

	function CLASS:CanHear(speaker, listener)
		return listener:IsCombine() or speaker:Team() == FACTION_ADMIN
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("request", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(175, 125, 100)
	CLASS.format = "%s requests \"%s\""

	function CLASS:CanHear(speaker, listener)
		if (ix.chat.classes.request:CanHear(speaker, listener)) then
			return false
		end

		local chatRange = ix.config.Get("chatRange", 280)

		return (speaker:Team() == FACTION_CITIZEN and listener:Team() == FACTION_CITIZEN)
		and (speaker:GetPos() - listener:GetPos()):LengthSqr() <= (chatRange * chatRange)
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("request_eavesdrop", CLASS)
end

do
	local CLASS = {}
	CLASS.color = Color(150, 125, 175)
	CLASS.format = "%s broadcasts \"%s\""

	function CLASS:CanSay(speaker, text)
		if (speaker:Team() != FACTION_ADMIN) then
			speaker:NotifyLocalized("notAllowed")

			return false
		end
	end

	function CLASS:OnChatAdd(speaker, text)
		chat.AddText(self.color, string.format(self.format, speaker:Name(), text))
	end

	ix.chat.Register("broadcast", CLASS)
end

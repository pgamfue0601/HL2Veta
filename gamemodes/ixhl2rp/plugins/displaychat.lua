--[[
| This file was obtained through the combined efforts
| of Madbluntz & Plymouth Antiquarian Society.
|
| Credits: lifestorm, Gregory Wayne Rossel JR.,
| 	Maloy, DrPepper10 @ RIP, Atle!
|
| Visit for more: https://plymouth.thetwilightzone.ru/
--]]


local PLUGIN = PLUGIN

PLUGIN.name = "Display Chat Messages"
PLUGIN.description = "Displays what other characters saying above their heads (toggleable)."
PLUGIN.author = "AleXXX_007 & Aspect™"
PLUGIN.version = 1.2

ix.option.Add("chatDisplayEnabled", ix.type.bool, true, {
	category = "Chat Display"
})

ix.option.Add("chatDisplayLength", ix.type.number, 256, {
	category = "Chat Display",
	min = 10, max = 2048
})

ix.option.Add("chatDisplayDurationPerSymbol", ix.type.number, 0.3, {
	category = "Chat Display",
	min = 0.01, max = 1, decimals = 2
})

ix.option.Add("chatDisplayOwnDisplayEnabled", ix.type.bool, true, {
	category = "Chat Display"
})

ix.command.Add("StaticCharActionSet", {
	description = "@staticCharActionSet",
	arguments = ix.type.text,
	OnRun = function(self, client, action)
		if (#action > 255) then
			return "@staticCharActionSetTooLong"
		end

		if (string.find(action:lower(), "afk")) then
			return "@staticCharActionSetNoAfk"
		end

		client:SetNetVar("staticAction", action)
		client:Notify("You have set your character's static action.")
	end
})

ix.command.Add("StaticCharActionRemove", {
	description = "@staticCharActionRemove",
	OnRun = function(self, client)
		client:SetNetVar("staticAction", nil)
		client:Notify("You have removed your character's static action.")
	end
})

ix.lang.AddTable("english", {
	optChatDisplayEnabled = "Enable chat display",
	optdChatDisplayEnabled = "Whether text should appear above characters' heads when they speak.",
	optChatDisplayLength = "Max chat display length",
	optdChatDisplayLength = "The maximum length of the chat display.",
	optChatDisplayDurationPerSymbol = "Display duration per text character",
	optdChatDisplayDurationPerSymbol = "How many seconds the chat should be displayed for per text character.",
	optChatDisplayOwnDisplayEnabled = "Display own messages",
	optdChatDisplayOwnDisplayEnabled = "Whether your own messages should appear above your head.",
	staticCharActionSet = "Set your character's static action",
	staticCharActionRemove = "Remove your character's static action.",
	staticCharActionSetTooLong = "Your character's static action cannot be longer than 255 characters!",
	staticCharActionSetNoAfk = "Please do not use this command to describe yourself as AFK."
})

function PLUGIN:PlayerLoadedCharacter(client)
	client:SetNetVar("staticAction", nil)
end

if (SERVER) then return end

local stored = PLUGIN.chatDisplay or {}
PLUGIN.chatDisplay = stored

-- Distancia a la que se ve una acción fija (/StaticCharActionSet).
local staticActionRange = 300

-- Distancia (en unidades) a la que se oye un tipo de chat. El texto sobre la cabeza solo se ve dentro de ella.
-- ix.chat.Register guarda en "range" ese alcance al cuadrado cuando el tipo de chat tiene una distancia fija
-- (ic, w, y, scream, me...). Los que no la tienen (radio...) usan la distancia del chat normal.
local function GetChatRange(chatType)
	local class = ix.chat.classes[chatType]

	if (class and isnumber(class.range)) then
		return math.sqrt(class.range)
	end

	return ix.config.Get("chatRange", 280)
end

-- Fuente del tipo de chat (más pequeña al susurrar, más grande al gritar), definida en el plugin chatsizes.
local function GetChatFont(chatType)
	local style = ix.chatSize and ix.chatSize.GetStyle(chatType)

	return style and ("ixChatFont" .. style.suffix) or "ixChatFont"
end

-- Opacidad según la distancia entre el que lee y el que habla: entera hasta el 75 % del alcance, luego se desvanece y
-- a partir del alcance desaparece. Se mide entre las posiciones de los jugadores, igual que hace el servidor al
-- decidir quién oye el mensaje.
local function GetRangeAlpha(listener, speaker, range)
	if (speaker == listener) then
		return 1
	end

	local distance = listener:GetPos():Distance(speaker:GetPos())

	return math.Clamp((range - distance) / (range * 0.25), 0, 1)
end

local function DrawDisplayText(text, font, pos, color, alpha)
	local scrW = ScrW()
	local col1, col2 = ColorAlpha(color, alpha), Color(0, 0, 0, alpha)

	surface.SetFont(font)

	local _, fullH = surface.GetTextSize(text)
	local lines = ix.util.WrapText(text, scrW * 0.25, font)
	local offset = 4
	local curY = pos.y - ((fullH + offset) * #lines) / 2

	for _, line in ipairs(lines) do
		local width, height = surface.GetTextSize(line)

		draw.SimpleTextOutlined(line, font, pos.x - width / 2, curY, col1, nil, nil, 1, col2)

		curY = curY + height + offset
	end
end

-- Menos opacidad cuanto más lejos del centro de la pantalla.
local function GetScreenAlpha(pos)
	local scrW = ScrW()

	return math.Clamp(1 - math.Distance(scrW * 0.5, ScrH() * 0.5, pos.x, pos.y) / scrW * 1.5, 0, 1)
end

function PLUGIN:MessageReceived(client, messageInfo)
	if (IsValid(client) and ix.option.Get("chatDisplayEnabled", false)) then
		if (client == LocalPlayer() and !ix.option.Get("chatDisplayOwnDisplayEnabled", true)) then return end

		if (hook.Run("ShouldChatMessageDisplay", client, messageInfo) != false) then
			local class = ix.chat.classes[messageInfo.chatType]
			local maxLen = ix.option.Get("chatDisplayLength")
			local text = messageInfo.text

			if (class and class.langID) then
				local language = ix.languages:FindByID(class.langID)

				if (!language:PlayerCanSpeakLanguage(LocalPlayer())) then
					text = class.sayType.." something in "..language.name
				end
			end

			local textLen = string.utf8len(text)
			local duration = math.max(2, math.min(textLen, maxLen) * ix.option.Get("chatDisplayDurationPerSymbol"))

			stored[client] = {
				text = textLen > maxLen and utf8.sub(text, 1, maxLen).."..." or text,
				color = class and class.color or color_white,
				fadeTime = duration,
				font = GetChatFont(messageInfo.chatType),
				range = GetChatRange(messageInfo.chatType)
			}
		end
	end
end

local whitelist = {
	["overwatch_radio"] = true,
	["request"] = true,
	["radio"] = true,
	["meL"] = true,
	["meC"] = true,
	["meD"] = true,
	["mefar"] = true,
	["mefarfar"] = true,
	["ic"] = true,
	["me"] = true,
	["w"] = true,
	["wd"] = true,
	["y"] = true,
	["roll"] = true,
	["scream"] = true
}

function PLUGIN:ShouldChatMessageDisplay(client, messageInfo)
	if (messageInfo.anonymous) then
		return false
	end

	local class = ix.chat.classes[messageInfo.chatType]

	if (!whitelist[messageInfo.chatType] and (!class or !class.langID)) then
		return false
	end

	if (GetRangeAlpha(LocalPlayer(), client, GetChatRange(messageInfo.chatType)) <= 0) then
		return false
	end
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	local clientPos = client:EyePos()

	-- Acciones fijas (/StaticCharActionSet), si el jugador no está hablando en ese momento.
	for _, player in ipairs(player.GetAll()) do
		local action = player:GetNetVar("staticAction")
		if (!action) then continue end
		if (stored[player]) then continue end

		local targetPos = hook.Run("GetTypingIndicatorPosition", player)
		local distSqr = clientPos:DistToSqr(targetPos)

		if (distSqr > staticActionRange * staticActionRange) then continue end

		local pos = targetPos:ToScreen()
		local alpha = 255 * GetScreenAlpha(pos) * (1 - distSqr / (staticActionRange * staticActionRange))

		DrawDisplayText(action, "ixChatFont", pos, Color(175, 255, 150), alpha)
	end

	if (!ix.option.Get("chatDisplayEnabled", false) or table.IsEmpty(stored)) then
		return
	end

	local toRem = {}

	for speaker, v in pairs(stored) do
		v.fadeTime = v.fadeTime - FrameTime()

		if (!IsValid(speaker) or v.fadeTime <= 0) then
			toRem[#toRem + 1] = speaker
			continue
		end

		-- Fuera del alcance del susurro/grito/etc. no se ve (si vuelve a acercarse mientras dura, se vuelve a ver).
		local rangeAlpha = GetRangeAlpha(client, speaker, v.range)

		if (rangeAlpha <= 0) then
			continue
		end

		local pos = hook.Run("GetTypingIndicatorPosition", speaker):ToScreen()
		local alpha = 255 * GetScreenAlpha(pos) * rangeAlpha * math.min(v.fadeTime, 1)

		DrawDisplayText(v.text, v.font, pos, v.color, alpha)
	end

	for _, speaker in ipairs(toRem) do
		stored[speaker] = nil
	end
end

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

-- Fuente especial para Mechanicus
surface.CreateFont("ixMechanicusDisplayFont", {
	font = "LED Calculator",
	size = ScreenScale(8),
	weight = 500,
	extended = true
})

local stored = PLUGIN.chatDisplay or {}
PLUGIN.chatDisplay = stored

-- Función para verificar si un jugador es Mechanicus
local function IsMechanicus(ply)
	if (!IsValid(ply)) then return false end
	return ply:Team() == FACTION_MECHANICUS
end

-- Distancia base a la que se ve el texto (la del chat normal).
local baseDisplayRange = 300

-- Estilo (tamaño y distancia) del tipo de chat, definido en el plugin chatsizes. nil = chat normal.
local function GetChatStyle(chatType)
	return ix.chatSize and ix.chatSize.GetStyle(chatType) or nil
end

local function GetDisplayRange(style)
	return baseDisplayRange * (style and style.range or 1)
end

-- Variantes de tamaño de la fuente Mechanicus, creadas la primera vez que se necesitan.
local mechanicusFonts = {}

local function GetDisplayFont(ply, style)
	if (IsMechanicus(ply)) then
		if (!style) then
			return "ixMechanicusDisplayFont"
		end

		local name = "ixMechanicusDisplayFont" .. style.suffix

		if (!mechanicusFonts[name]) then
			surface.CreateFont(name, {
				font = "LED Calculator",
				size = ScreenScale(8) * style.scale,
				weight = 500,
				extended = true
			})

			mechanicusFonts[name] = true
		end

		return name
	end

	return style and ("ixChatFont" .. style.suffix) or "ixChatFont"
end

function PLUGIN:MessageReceived(client, messageInfo)
	if (IsValid(client) and ix.option.Get("chatDisplayEnabled", false)) then
		if (client == LocalPlayer() and !ix.option.Get("chatDisplayOwnDisplayEnabled", true)) then return end

		if (hook.Run("ShouldChatMessageDisplay", client, messageInfo) != false) then
			local class = ix.chat.classes[messageInfo.chatType]
			local maxLen = ix.option.Get("chatDisplayLength")
			local text = messageInfo.text

			if (class.langID) then
				local language = ix.languages:FindByID(class.langID)

				if (!language:PlayerCanSpeakLanguage(LocalPlayer())) then
					text = class.sayType.." something in "..language.name
				end
			end

			local textLen = string.utf8len(text)
			local duration = math.max(2, math.min(textLen, maxLen) * ix.option.Get("chatDisplayDurationPerSymbol"))
			local style = GetChatStyle(messageInfo.chatType)

			stored[client] = {
				text = textLen > maxLen and utf8.sub(text, 1, ix.option.Get("chatDisplayLength")).."..." or text,
				color = class and class.color or color_white,
				fadeTime = duration,
				style = style,
				range = GetDisplayRange(style)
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

	local range = GetDisplayRange(GetChatStyle(messageInfo.chatType))

	if (LocalPlayer():EyePos():DistToSqr(client:EyePos()) >= range * range) then
		return false
	end
end

function PLUGIN:HUDPaint()
	local client = LocalPlayer()
	local clientPos = client:EyePos()
	local scrW = ScrW()
	local cx, cy = scrW * 0.5, ScrH() * 0.5

	for _, player in ipairs(player.GetAll()) do
		local action = player:GetNetVar("staticAction")
		if (!action) then continue end
		if (stored[player]) then continue end

		local targetPos = hook.Run("GetTypingIndicatorPosition", player)
		local pos = targetPos:ToScreen()
		local distSqr = clientPos:DistToSqr(targetPos)
		
		if (distSqr > 300 * 300) then continue end

		local camMult = (1 - math.Distance(cx, cy, pos.x, pos.y) / scrW * 1.5)
		local distanceMult = (1 - distSqr * 0.003 * 0.003) -- 0.003 == 1/300
		local alpha = 255 * camMult * distanceMult
		local col1, col2 = Color(175, 255, 150, alpha), Color(0, 0, 0, alpha)
		local font = IsMechanicus(player) and "ixMechanicusDisplayFont" or "ixChatFont"

		surface.SetFont(font)

		local _, fullH = surface.GetTextSize(action)
		local lines = ix.util.WrapText(action, scrW * 0.25, font)
		local offset = 4
		local curY = pos.y - ((fullH + offset) * #lines) / 2

		for _, line in pairs(lines) do
			local width, height = surface.GetTextSize(line)

			draw.SimpleTextOutlined(line, font, pos.x - width / 2, curY, col1, nil, nil, 1, col2)

			curY = curY + height + offset
		end
	end
	
	if (ix.option.Get("chatDisplayEnabled", false) and stored and !table.IsEmpty(stored)) then
		local toRem = {}

		for k, v in pairs(stored) do
			if (IsValid(k)) then
				local targetPos = hook.Run("GetTypingIndicatorPosition", k)
				local pos = targetPos:ToScreen()
				local distSqr = clientPos:DistToSqr(targetPos)
				
				local range = v.range or baseDisplayRange

				if (distSqr <= range * range) then
					local camMult = (1 - math.Distance(cx, cy, pos.x, pos.y) / scrW * 1.5)
					local distanceMult = (1 - distSqr / (range * range)) -- se desvanece al acercarse al límite
					local alpha = 255 * camMult * distanceMult * math.min(v.fadeTime, 1)
					local col1, col2 = ColorAlpha(v.color, alpha), Color(0, 0, 0, alpha)
					local font = GetDisplayFont(k, v.style)

					surface.SetFont(font)

					local _, fullH = surface.GetTextSize(v.text)
					local lines = ix.util.WrapText(v.text, scrW * 0.25, font)
					local offset = 4
					local curY = pos.y - ((fullH + offset) * #lines) / 2

					for k1, v1 in pairs(lines) do
						local w, h = surface.GetTextSize(v1)

						draw.SimpleTextOutlined(v1, font, pos.x - w / 2, curY, col1, nil, nil, 1, col2)

						curY = curY + h + offset
					end

					v.fadeTime = v.fadeTime - FrameTime()

					if (v.fadeTime <= 0) then
						table.insert(toRem, k)
					end
				else
					table.insert(toRem, k)
				end
			else
				table.insert(toRem, k)
			end
		end

		for k, v in pairs(toRem) do
			stored[v] = nil
		end
	end
end

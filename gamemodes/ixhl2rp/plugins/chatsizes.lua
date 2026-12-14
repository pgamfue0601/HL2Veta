local PLUGIN = PLUGIN

PLUGIN.name = "Chat Sizes"
PLUGIN.description = "Muestra los susurros con letra más pequeña y los gritos con letra más grande en el chat."
PLUGIN.author = "HL2Veta"
PLUGIN.schema = "Any"

ix.chatSize = ix.chatSize or {}

-- Estilo de cada tipo de chat:
--   scale: tamaño de la letra respecto al chat normal.
--   range: distancia a la que se ve el texto sobre la cabeza (displaychat), respecto al chat normal. Coincide con la
--          distancia a la que se oye cada tipo de chat (susurro 0.25, grito 2, /scream 4).
--   weight: grosor de la letra (el chat normal usa 600).
--   suffix: nombre de la fuente ("ixChatFont" .. suffix).
-- Los tipos de chat que no estén aquí usan la letra y la distancia normales.
ix.chatSize.styles = {
	w = {scale = 0.8, range = 0.25, weight = 500, suffix = "Whisper"},
	y = {scale = 1.3, range = 2, weight = 700, suffix = "Yell"},
	scream = {scale = 1.7, range = 4, weight = 800, suffix = "Scream"}
}

function ix.chatSize.GetStyle(chatType)
	return ix.chatSize.styles[chatType]
end

if (CLIENT) then
	-- Se crean junto con las fuentes de Helix, así respetan la fuente del servidor y la escala del chat de cada jugador.
	function PLUGIN:LoadFonts(font, genericFont)
		local baseSize = math.max(ScreenScale(7), 17) * ix.option.Get("chatFontScale", 1)

		for _, style in pairs(ix.chatSize.styles) do
			surface.CreateFont("ixChatFont" .. style.suffix, {
				font = font,
				size = baseSize * style.scale,
				extended = true,
				weight = style.weight or 600,
				antialias = true
			})
		end
	end

	-- La caja del chat usa la fuente "font" del tipo de chat. Se asigna al recibir cada mensaje porque otros plugins
	-- (como betterchat) vuelven a registrar algunos tipos de chat y borrarían una fuente puesta al cargar.
	function PLUGIN:MessageReceived(client, info)
		local style = ix.chatSize.styles[info.chatType]
		local class = ix.chat.classes[info.chatType]

		if (style and class and !class.GetFont) then
			class.font = "ixChatFont" .. style.suffix
		end
	end
end

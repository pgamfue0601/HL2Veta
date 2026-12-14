local PLUGIN = PLUGIN

PLUGIN.name = "Chat Sizes"
PLUGIN.description = "Muestra los susurros con letra más pequeña y los gritos con letra más grande en el chat."
PLUGIN.author = "HL2Veta"
PLUGIN.schema = "Any"

ix.chatSize = ix.chatSize or {}

-- Estilo de cada tipo de chat:
--   scale: tamaño de la letra respecto al chat normal.
--   suffix: nombre de la fuente ("ixChatFont" .. suffix).
-- Los tipos de chat que no estén aquí usan la letra normal. (La distancia a la que se ve el texto sobre la cabeza la
-- decide displaychat con el alcance real de cada tipo de chat.)
ix.chatSize.styles = {
	w = {scale = 0.8, suffix = "Whisper"},
	y = {scale = 1.3, suffix = "Yell"},
	scream = {scale = 1.7, suffix = "Scream"}
}

function ix.chatSize.GetStyle(chatType)
	return ix.chatSize.styles[chatType]
end

if (CLIENT) then
	-- Se crean junto con las fuentes de Helix, así respetan la fuente del servidor y la escala del chat de cada jugador.
	-- Mismos parámetros que "ixChatFont" de Helix salvo el tamaño: con fuentes finas como "Roboto Th", un grosor
	-- (weight) distinto hace que se dibuje otra variante y parezca otra fuente.
	function PLUGIN:LoadFonts(font, genericFont)
		local baseSize = math.max(ScreenScale(7), 17) * ix.option.Get("chatFontScale", 1)

		for _, style in pairs(ix.chatSize.styles) do
			surface.CreateFont("ixChatFont" .. style.suffix, {
				font = font,
				size = math.Round(baseSize * style.scale),
				extended = true,
				weight = 600,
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

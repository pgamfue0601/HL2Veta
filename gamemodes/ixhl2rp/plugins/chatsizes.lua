local PLUGIN = PLUGIN

PLUGIN.name = "Chat Sizes"
PLUGIN.description = "Muestra los susurros con letra más pequeña y los gritos con letra más grande en el chat."
PLUGIN.author = "HL2Veta"
PLUGIN.schema = "Any"

ix.chatSize = ix.chatSize or {}

-- Estilo de cada tipo de chat:
--   scale: tamaño de la letra respecto al chat normal.
--   font: tipografía. Si no se pone, se usa la fuente del servidor (config "font", "Roboto Th" por defecto).
--   weight: grosor (el chat normal usa 600). OJO: "Roboto Th" solo tiene la variante fina (Thin), así que para que
--           un grosor alto se note de verdad hay que usar una familia con variantes gruesas, como "Roboto".
--   suffix: nombre de la fuente ("ixChatFont" .. suffix).
-- Los tipos de chat que no estén aquí usan la letra normal. (La distancia a la que se ve el texto sobre la cabeza la
-- decide displaychat con el alcance real de cada tipo de chat.)
ix.chatSize.styles = {
	w = {scale = 0.8, weight = 300, suffix = "Whisper"}, -- fina
	y = {scale = 1.3, font = "Roboto", weight = 700, suffix = "Yell"}, -- negrita
	scream = {scale = 1.7, font = "Roboto", weight = 900, suffix = "Scream"} -- lo más gruesa posible
}

function ix.chatSize.GetStyle(chatType)
	return ix.chatSize.styles[chatType]
end

if (CLIENT) then
	-- Se crean junto con las fuentes de Helix, así se actualizan con la fuente del servidor y la escala del chat de cada
	-- jugador. El tamaño base es el mismo que el de "ixChatFont".
	function PLUGIN:LoadFonts(font, genericFont)
		local baseSize = math.max(ScreenScale(7), 17) * ix.option.Get("chatFontScale", 1)

		for _, style in pairs(ix.chatSize.styles) do
			surface.CreateFont("ixChatFont" .. style.suffix, {
				font = style.font or font,
				size = math.Round(baseSize * style.scale),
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

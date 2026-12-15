ITEM.name = "Máscara estándar de Protección Civil"
ITEM.description = "La icónica máscara que estarás más que acostumbrado a verla por todos lados."
ITEM.category = "Clothing"
ITEM.model = "models/barneyhelmet_faceplate.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.noDrop = true

ITEM.bodygroup = "Mask"
ITEM.bodygroupValue = 1
ITEM.factionModels = {"metropolice"}

-- Solo se puede poner y quitar con el soporte de cuello equipado (y el soporte no se puede quitar con la máscara puesta).
ITEM.requiresEquipped = {"maskneck_support"}

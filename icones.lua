-- Icônes de la barre des menus : sources locales du Spoon (dossier icones/), converties en silhouettes blanches.
-- Sources versionnées avec le Spoon (aucun téléchargement) : étoile Claude (LobeHub, monochrome), emblème Pixid
-- et A stylisé Akvize (kit ~/Applications/Badges). SVG lus directement par macOS.
-- Conversion : est « logo » tout pixel opaque différent de la couleur du coin haut gauche (fond transparent ou uni).
local I = {}

local COTE = 32   -- résolution de la silhouette (points), affichée en 16

-- Silhouette blanche d'une image : pixels opaques et différents de la couleur du coin haut gauche
local function silhouette(img)
  local r = hs.canvas.new({ x = 0, y = 0, w = COTE, h = COTE })
  r[1] = { type = "image", image = img, imageScaling = "scaleProportionally", frame = { x = 0, y = 0, w = COTE, h = COTE } }
  local trame = r:imageFromCanvas()
  r:delete()
  local function rgb(x, y)
    local p = trame:colorAt({ x = x + 0.5, y = y + 0.5 }) or {}
    local q = hs.drawing.color.asRGB(p) or p
    return q.red or 0, q.green or 0, q.blue or 0, q.alpha or 1
  end
  local fr_, fg, fb, fa = rgb(0, 0)
  local function logo(x, y)
    local rr, gg, bb, aa = rgb(x, y)
    if aa < 0.5 then return false end
    if fa < 0.5 then return true end
    return math.abs(rr - fr_) + math.abs(gg - fg) + math.abs(bb - fb) > 0.3
  end
  local out = hs.canvas.new({ x = 0, y = 0, w = COTE, h = COTE })
  for y = 0, COTE - 1 do
    local x = 0
    while x < COTE do
      if logo(x, y) then
        local x2 = x
        while x2 + 1 < COTE and logo(x2 + 1, y) do x2 = x2 + 1 end
        out[#out + 1] = { type = "rectangle", action = "fill", fillColor = { white = 1 }, frame = { x = x, y = y, w = x2 - x + 1, h = 1 } }
        x = x2 + 1
      else
        x = x + 1
      end
    end
  end
  local res = out:imageFromCanvas()
  out:delete()
  return res
end

-- dossier : chemin du dossier icones/ du Spoon ; noms : liste de fichiers dans l'ordre d'affichage
-- Renvoie la liste des silhouettes lisibles, et la liste des fichiers illisibles
function I.charger(dossier, noms)
  local images, illisibles = {}, {}
  for _, nom in ipairs(noms) do
    local src = hs.image.imageFromPath(dossier .. nom)
    if src then images[#images + 1] = silhouette(src) else illisibles[#illisibles + 1] = nom end
  end
  return images, illisibles
end

return I

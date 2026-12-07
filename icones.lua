-- Icônes de la barre des menus : sources locales du Spoon (dossier icones/), affichées de trois façons :
--   « silhouette » : blanche sur fond transparent (par défaut), ou noire (noir = true) pour une barre claire ;
--   « tuile » : silhouette blanche sur un carré arrondi de couleur (logo Claude colorisé : fond orangé) ;
--   « original » : fichier affiché tel quel (logos colorisés des organisations) ; avec noirEnBlanc, ses parties
--     noires ou presque passent en blanc, pour rester visibles sur une barre des menus sombre.
-- Sources versionnées avec le Spoon (aucun téléchargement) : étoile Claude (LobeHub, monochrome), emblème Pixid
-- et A stylisé Akvize (kit ~/Applications/Badges). SVG lus directement par macOS.
-- Conversion : est « logo » tout pixel opaque différent de la couleur du coin haut gauche (fond transparent ou uni).
local I = {}

local COTE = 32   -- résolution de la silhouette (points), affichée en 16

-- Silhouette d'une image (blanche, ou noire) : pixels opaques et différents de la couleur du coin haut gauche
local function silhouette(img, noir)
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
        out[#out + 1] = { type = "rectangle", action = "fill", fillColor = { white = noir and 0 or 1 }, frame = { x = x, y = y, w = x2 - x + 1, h = 1 } }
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

-- Silhouette blanche (réduite à 70 %) sur un carré arrondi de la couleur donnée
local function tuile(img, couleur)
  local s = silhouette(img)
  local r = hs.canvas.new({ x = 0, y = 0, w = COTE, h = COTE })
  local m = COTE * 0.15
  r[1] = { type = "rectangle", action = "fill", fillColor = couleur,
           roundedRectRadii = { xRadius = COTE * 0.22, yRadius = COTE * 0.22 } }
  r[2] = { type = "image", image = s, imageScaling = "scaleProportionally", frame = { x = m, y = m, w = COTE - 2 * m, h = COTE - 2 * m } }
  local res = r:imageFromCanvas()
  r:delete()
  return res
end

-- Fichier tel quel, mis à la résolution des autres icônes ; noirEnBlanc : pixels opaques quasi noirs repeints en blanc
local function original(img, noirEnBlanc)
  local r = hs.canvas.new({ x = 0, y = 0, w = COTE, h = COTE })
  r[1] = { type = "image", image = img, imageScaling = "scaleProportionally", frame = { x = 0, y = 0, w = COTE, h = COTE } }
  local res = r:imageFromCanvas()
  if noirEnBlanc then
    local function noir(x, y)
      local p = res:colorAt({ x = x + 0.5, y = y + 0.5 }) or {}
      local q = hs.drawing.color.asRGB(p) or p
      return (q.alpha or 1) >= 0.5 and math.max(q.red or 0, q.green or 0, q.blue or 0) < 0.2
    end
    for y = 0, COTE - 1 do
      local x = 0
      while x < COTE do
        if noir(x, y) then
          local x2 = x
          while x2 + 1 < COTE and noir(x2 + 1, y) do x2 = x2 + 1 end
          r[#r + 1] = { type = "rectangle", action = "fill", fillColor = { white = 1 }, frame = { x = x, y = y, w = x2 - x + 1, h = 1 } }
          x = x2 + 1
        else
          x = x + 1
        end
      end
    end
    res = r:imageFromCanvas()
  end
  r:delete()
  return res
end

-- dossier : chemin du dossier icones/ du Spoon ; icones : liste, dans l'ordre d'affichage, de noms de fichiers
-- (silhouette) ou de { fichier, mode = "silhouette" | "tuile" | "original", couleur (tuile) }
-- Renvoie la liste des images lisibles, et la liste des fichiers illisibles
function I.charger(dossier, icones)
  local images, illisibles = {}, {}
  for _, ic in ipairs(icones) do
    if type(ic) == "string" then ic = { fichier = ic } end
    local src = hs.image.imageFromPath(dossier .. ic.fichier)
    if not src then
      illisibles[#illisibles + 1] = ic.fichier
    elseif ic.mode == "tuile" then
      images[#images + 1] = tuile(src, ic.couleur)
    elseif ic.mode == "original" then
      images[#images + 1] = original(src, ic.noirEnBlanc)
    else
      images[#images + 1] = silhouette(src, ic.noir)
    end
  end
  return images, illisibles
end

return I

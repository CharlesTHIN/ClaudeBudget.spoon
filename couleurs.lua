-- Dégradé des couleurs d'état (préférence « Couleurs en dégradé ») : couleur continue entre vert, orange et rouge.
-- Module pur (sans Hammerspoon).
--
-- Interpolation dans l'espace OKLCH (luminosité, chroma, teinte) : la teinte tourne du vert à l'orange en passant
-- par le jaune-vert et l'ambre, sans le kaki boueux d'un mélange direct en RVB ; luminosité régulière.
-- degre : 0 = vert, 1 = orange, 2 = rouge (valeurs intermédiaires : mélange). Voir fenetres.degre.
local K = {}

local function versLineaire(c) return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
local function versGamma(c)
  c = math.max(0, math.min(1, c))
  return c <= 0.0031308 and 12.92 * c or 1.055 * c ^ (1 / 2.4) - 0.055
end
local function cbrt(x) return x < 0 and -((-x) ^ (1 / 3)) or x ^ (1 / 3) end

-- « #RRGGBB » → L, C, h (degrés)
local function oklch(hex)
  local r, g, b = hex:match("#?(%x%x)(%x%x)(%x%x)")
  r, g, b = versLineaire(tonumber(r, 16) / 255), versLineaire(tonumber(g, 16) / 255), versLineaire(tonumber(b, 16) / 255)
  local l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  local m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  local s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  local L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
  local A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
  local B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
  return L, math.sqrt(A * A + B * B), math.deg(math.atan(B, A)) % 360
end

-- L, C, h → « #RRGGBB »
local function hexa(L, C, h)
  local A, B = C * math.cos(math.rad(h)), C * math.sin(math.rad(h))
  local l = (L + 0.3963377774 * A + 0.2158037573 * B) ^ 3
  local m = (L - 0.1055613458 * A - 0.0638541728 * B) ^ 3
  local s = (L - 0.0894841775 * A - 1.2914855480 * B) ^ 3
  local r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
  local g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
  local b = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
  return string.format("#%02X%02X%02X", math.floor(versGamma(r) * 255 + 0.5), math.floor(versGamma(g) * 255 + 0.5),
    math.floor(versGamma(b) * 255 + 0.5))
end

-- Mélange de deux couleurs « #RRGGBB » (t de 0 à 1), teinte par le plus court chemin
function K.melange(a, b, t)
  local L1, C1, h1 = oklch(a)
  local L2, C2, h2 = oklch(b)
  local dh = ((h2 - h1 + 180) % 360) - 180
  return hexa(L1 + (L2 - L1) * t, C1 + (C2 - C1) * t, h1 + dh * t)
end

-- Couleur d'un degré (0 à 2) dans une palette { vert = { hex }, orange = { hex }, rouge = { hex } }
function K.degrade(palette, degre)
  degre = math.max(0, math.min(2, degre))
  if degre <= 1 then return K.melange(palette.vert.hex, palette.orange.hex, degre) end
  return K.melange(palette.orange.hex, palette.rouge.hex, degre - 1)
end

return K

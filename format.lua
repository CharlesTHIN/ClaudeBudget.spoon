-- Mise en forme des nombres (virgule décimale) et lecture des dates ISO 8601 de get_usage.
-- Barre des menus : une décimale sous 100, entier au-delà (largeur réduite) ; menu : deux décimales.
-- Module pur (sans Hammerspoon).
local F = {}

function F.fr(x, n) return (string.format("%." .. (n or 0) .. "f", x):gsub("%.", ",")) end

-- Une décimale sous 100, entier au-delà (affichage compact dans la barre des menus)
function F.nombre(x) return x >= 100 and F.fr(x, 0) or F.fr(x, 1) end

-- Nombre de jours : entier sans décimale, sinon une décimale (13,5)
function F.jours(x) return x % 1 == 0 and string.format("%d", x) or F.fr(x, 1) end

-- Pourcentage entier, sans espace (mode Team, affichage compact) : 31,5 → « 32% »
function F.pourcent(x) return F.fr(x, 0) .. "%" end

-- Jours écoulés depuis le 1er janvier 1970 (calendrier grégorien, algorithme de H. Hinnant)
local function joursDepuisCivil(y, m, d)
  y = m <= 2 and y - 1 or y
  local era = (y >= 0 and y or y - 399) // 400
  local yoe = y - era * 400
  local doy = (153 * ((m + 9) % 12) + 2) // 5 + d - 1
  return era * 146097 + yoe * 365 + yoe // 4 - yoe // 100 + doy - 719468
end

-- Date ISO 8601 (« 2026-12-03T18:30:00.025609+00:00 », « …Z ») → secondes depuis l'époque Unix.
-- Indépendant du fuseau de la machine ; sans décalage indiqué, la date est lue en UTC. Nombre accepté tel quel
-- (millisecondes ramenées en secondes). nil si illisible.
function F.dateISO(s)
  if type(s) == "number" then return s > 1e12 and s / 1000 or s end
  if type(s) ~= "string" then return nil end
  local y, mo, d, h, mi, se = s:match("^(%d+)-(%d+)-(%d+)[T ](%d+):(%d+):(%d+)")
  if not y then return nil end
  local t = joursDepuisCivil(tonumber(y), tonumber(mo), tonumber(d)) * 86400
    + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(se)
  local signe, oh, om = s:match("([%+%-])(%d%d):?(%d%d)$")
  if signe then
    local decalage = tonumber(oh) * 3600 + tonumber(om) * 60
    t = signe == "+" and t - decalage or t + decalage
  end
  return t
end

return F

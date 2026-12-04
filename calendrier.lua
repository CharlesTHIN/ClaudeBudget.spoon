-- Calendrier de travail : jours ouvrés, jours fériés français, absences, fraction de journée écoulée.
-- Module pur (sans Hammerspoon) : testable avec un interpréteur Lua ordinaire.
--
-- Jours ouvrés : lundi au vendredi, moins les jours fériés français (fixes, et lundi de Pâques, Ascension,
-- lundi de Pentecôte calculés depuis Pâques ; Pentecôte réglable) et les absences déclarées (CONF.absences).
-- Fraction du jour : part écoulée de la journée de travail (début → CONF.heureFin, 19 h), 0 avant, 1 après.
-- Rien n'étant consommé hors de ces heures, c'est la base des repères « attendus ».
-- Début de la journée : pour aujourd'hui, la première action observée de l'utilisateur (C.fixerDebut, appelé par
-- init.lua), même si elle est plus tardive ; pour les autres jours, et avant toute action, l'heure habituelle
-- CONF.heureDebut (8 h 30).
-- Temps de travail entre deux instants (C.travail) : somme des heures de travail des jours ouvrés comprises
-- entre les deux, pour les fenêtres glissantes du mode Team (semaine de 7 jours).
return function(CONF)
  local C = {}
  local JOURS = { "dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam." }

  local function midi(y, m, d) return os.time({ year = y, month = m, day = d, hour = 12 }) end
  local function aHeure(y, m, d, h)   -- h décimale : 18.5 = 18 h 30
    return os.time({ year = y, month = m, day = d, hour = math.floor(h), min = math.floor((h % 1) * 60 + 0.5) })
  end

  local function paques(Y)  -- algorithme grégorien anonyme
    local a, b, c = Y % 19, Y // 100, Y % 100
    local d, e = b // 4, b % 4
    local f = (b + 8) // 25
    local g = (b - f + 1) // 3
    local h = (19 * a + b - d - g + 15) % 30
    local i, k = c // 4, c % 4
    local l = (32 + 2 * e + 2 * i - h - k) % 7
    local m = (a + 11 * h + 22 * l) // 451
    return (h + l - 7 * m + 114) // 31, ((h + l - 7 * m + 114) % 31) + 1
  end

  local function feriesAnnee(Y)
    local f = {}
    if not CONF.feries then return f end
    for _, md in ipairs({ "01-01", "05-01", "05-08", "07-14", "08-15", "11-01", "11-11", "12-25" }) do f[md] = true end
    local pm, pj = paques(Y)
    local p = midi(Y, pm, pj)
    local decalages = { 1, 39 }
    if CONF.lundiPentecote then decalages[#decalages + 1] = 50 end
    for _, n in ipairs(decalages) do f[os.date("%m-%d", p + n * 86400)] = true end
    return f
  end

  local cacheFeries, absences = {}, {}
  local debutObserve   -- { jour = "AAAA-MM-JJ", heure = heure décimale } : première action du jour

  function C.fixerDebut(jour, heure) debutObserve = jour and { jour = jour, heure = heure } or nil end

  -- Heure de début (décimale) d'un jour (date normalisée)
  local function heureDebut(y, m, d)
    if debutObserve and debutObserve.jour == string.format("%04d-%02d-%02d", y, m, d) then return debutObserve.heure end
    return CONF.heureDebut
  end
  for _, a in ipairs(CONF.absences) do absences[a] = true end

  -- Jour ouvré : lundi au vendredi, ni férié ni absence (date normalisée : le 32/12 est le 1/1 suivant)
  function C.estOuvre(y, m, d)
    local dj = os.date("*t", midi(y, m, d))
    if dj.wday < 2 or dj.wday > 6 then return false end
    cacheFeries[dj.year] = cacheFeries[dj.year] or feriesAnnee(dj.year)
    if cacheFeries[dj.year][string.format("%02d-%02d", dj.month, dj.day)] then return false end
    return not absences[string.format("%04d-%02d-%02d", dj.year, dj.month, dj.day)]
  end

  local function joursOuvres(y, m)
    local l = {}
    for d = 1, 31 do
      local dj = os.date("*t", midi(y, m, d))
      if dj.month == m and C.estOuvre(y, m, d) then l[#l + 1] = d end
    end
    return l
  end

  -- Durée d'une journée de travail, en secondes
  -- Durée d'une journée de travail habituelle, en secondes
  function C.dureeJour() return (CONF.heureFin - CONF.heureDebut) * 3600 end

  -- Temps de travail (secondes) entre les instants a et b : heures de travail des jours ouvrés, au prorata aux bornes
  function C.travail(a, b)
    if b <= a then return 0 end
    local n, total, i = os.date("*t", a), 0, 0
    while true do
      local j = os.date("*t", midi(n.year, n.month, n.day + i))
      local deb = aHeure(j.year, j.month, j.day, heureDebut(j.year, j.month, j.day))
      if deb >= b then break end
      if C.estOuvre(j.year, j.month, j.day) then
        local fin = aHeure(j.year, j.month, j.day, CONF.heureFin)
        total = total + math.max(0, math.min(fin, b) - math.max(deb, a))
      end
      i = i + 1
    end
    return total
  end

  -- Position dans le mois à l'instant t : total, écoulés, fraction du jour, jours ouvrés suivants
  function C.mois(t)
    local n = os.date("*t", t)
    local c = { n = n, total = 0, ecoules = 0, frac = 0, ouvre = false, suivants = {} }
    for _, d in ipairs(joursOuvres(n.year, n.month)) do
      c.total = c.total + 1
      if d < n.day then
        c.ecoules = c.ecoules + 1
      elseif d == n.day then
        c.ouvre = true
        c.deb = aHeure(n.year, n.month, d, heureDebut(n.year, n.month, d))
        c.fin = aHeure(n.year, n.month, d, CONF.heureFin)
        c.frac = math.max(0, math.min(1, (t - c.deb) / (c.fin - c.deb)))
      else
        c.suivants[#c.suivants + 1] = d
      end
    end
    return c
  end

  -- « dim. 6/12 à 15:00 »
  function C.jourHeure(t)
    local j = os.date("*t", t)
    return JOURS[j.wday] .. " " .. j.day .. "/" .. j.month .. " à " .. os.date("%H:%M", t)
  end

  function C.nomJour(c, d)
    local w = os.date("*t", midi(c.n.year, c.n.month, d)).wday
    return JOURS[w] .. " " .. d .. "/" .. c.n.month
  end

  return C
end

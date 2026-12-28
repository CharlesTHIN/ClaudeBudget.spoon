-- Calendrier de travail : jours ouvrés, jours fériés français, absences, fraction de journée écoulée.
-- Module pur (sans Hammerspoon) : testable avec un interpréteur Lua ordinaire.
--
-- Jours ouvrables : lundi au vendredi, moins les jours fériés français (fixes, et lundi de Pâques, Ascension,
-- lundi de Pentecôte calculés depuis Pâques ; Pentecôte réglable).
-- Absences : journées (1) ou demi-journées (0,5), déclarées dans CONF.absences (liste de dates, journées entières)
-- et par le menu (C.fixerAbsences, fichier absences.json). Poids d'un jour = 1 − absence (0 hors jour ouvrable) ;
-- jour ouvré = poids non nul. Les totaux du mois, la répartition du budget et le temps de travail sont pondérés :
-- une demi-journée compte pour 0,5 jour et pour la moitié de ses heures de travail.
-- Fraction du jour : part écoulée de la journée de travail (début → CONF.heureFin, 19 h), 0 avant, 1 après.
-- Rien n'étant consommé hors de ces heures, c'est la base des repères « attendus ».
-- Début de la journée : pour aujourd'hui, la première action observée de l'utilisateur (C.fixerDebut, appelé par
-- init.lua), même si elle est plus tardive ; pour les autres jours, et avant toute action, l'heure habituelle
-- CONF.heureDebut (8 h 30).
-- Temps de travail entre deux instants (C.travail) : somme des heures de travail des jours ouvrés comprises
-- entre les deux, pour les fenêtres glissantes du mode Team (semaine de 7 jours).
-- Pause déjeuner (CONF.pause, { 12, 13 } par défaut ; nil = aucune) : aucune consommation prévue, donc retirée du
-- temps de travail et de la fraction du jour (les repères n'avancent pas pendant la pause), ainsi que du temps
-- écoulé des fenêtres de quelques heures (C.horsPause, session de 5 h du mode Team).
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
  -- Absences : CONF.absences (journées entières) complétées par celles du menu ({ ["AAAA-MM-JJ"] = 1 ou 0.5 })
  function C.fixerAbsences(t)
    absences = {}
    for _, a in ipairs(CONF.absences or {}) do absences[a] = 1 end
    for k, v in pairs(t or {}) do
      if type(v) == "number" and v > 0 then absences[k] = math.max(absences[k] or 0, math.min(1, v)) end
    end
  end
  C.fixerAbsences()

  local function cle(dj) return string.format("%04d-%02d-%02d", dj.year, dj.month, dj.day) end

  -- Jour ouvrable : lundi au vendredi, non férié (date normalisée : le 32/12 est le 1/1 suivant)
  function C.ouvrable(y, m, d)
    local dj = os.date("*t", midi(y, m, d))
    if dj.wday < 2 or dj.wday > 6 then return false end
    cacheFeries[dj.year] = cacheFeries[dj.year] or feriesAnnee(dj.year)
    return not cacheFeries[dj.year][string.format("%02d-%02d", dj.month, dj.day)]
  end

  -- Absence déclarée d'un jour : 0, 0.5 ou 1
  function C.absence(y, m, d) return absences[cle(os.date("*t", midi(y, m, d)))] or 0 end

  -- Poids d'un jour : part travaillée (0 hors jour ouvrable ou absence d'une journée)
  function C.poids(y, m, d)
    if not C.ouvrable(y, m, d) then return 0 end
    return math.max(0, 1 - C.absence(y, m, d))
  end

  -- Jour ouvré : jour ouvrable pas entièrement absent
  function C.estOuvre(y, m, d) return C.poids(y, m, d) > 0 end

  -- Jours ouvrables d'un mois (numéros), absences comprises : pour la saisie des absences
  function C.joursOuvrables(y, m)
    local l = {}
    for d = 1, 31 do
      local dj = os.date("*t", midi(y, m, d))
      if dj.month == m and C.ouvrable(y, m, d) then l[#l + 1] = d end
    end
    return l
  end

  -- Recouvrement (secondes) de l'intervalle [a, b] avec la pause déjeuner du jour j (table de os.date("*t"))
  local function pauseDans(j, a, b)
    if not CONF.pause then return 0 end
    local p1 = aHeure(j.year, j.month, j.day, CONF.pause[1])
    local p2 = aHeure(j.year, j.month, j.day, CONF.pause[2])
    return math.max(0, math.min(b, p2) - math.max(a, p1))
  end

  -- Durée d'une journée de travail habituelle, pause déjeuner déduite, en secondes
  function C.dureeJour()
    local pause = CONF.pause and math.max(0, CONF.pause[2] - CONF.pause[1]) or 0
    return (CONF.heureFin - CONF.heureDebut - pause) * 3600
  end

  -- Temps écoulé entre a et b, pause déjeuner de chaque jour traversé déduite (tous les jours : la pause est une
  -- habitude horaire, indépendante du calendrier des jours ouvrés)
  function C.horsPause(a, b)
    if b <= a then return 0 end
    local total, n, i = b - a, os.date("*t", a), 0
    while true do
      local j = os.date("*t", midi(n.year, n.month, n.day + i))
      if aHeure(j.year, j.month, j.day, 0) >= b then break end
      total = total - pauseDans(j, a, b)
      i = i + 1
    end
    return total
  end

  -- Temps de travail (secondes) entre les instants a et b : heures de travail des jours ouvrés, au prorata aux bornes
  function C.travail(a, b)
    if b <= a then return 0 end
    local n, total, i = os.date("*t", a), 0, 0
    while true do
      local j = os.date("*t", midi(n.year, n.month, n.day + i))
      local deb = aHeure(j.year, j.month, j.day, heureDebut(j.year, j.month, j.day))
      if deb >= b then break end
      local p = C.poids(j.year, j.month, j.day)
      if p > 0 then
        local fin = aHeure(j.year, j.month, j.day, CONF.heureFin)
        local x, y = math.max(deb, a), math.min(fin, b)
        if y > x then total = total + p * ((y - x) - pauseDans(j, x, y)) end
      end
      i = i + 1
    end
    return total
  end

  -- Position dans le mois à l'instant t, en jours pondérés (demi-journée d'absence : 0,5) : total, écoulés, poids
  -- d'aujourd'hui (poidsJour), fraction du jour, jours ouvrés suivants (numéros) et leur poids total
  function C.mois(t)
    local n = os.date("*t", t)
    local c = { n = n, total = 0, ecoules = 0, frac = 0, ouvre = false, suivants = {}, poidsJour = 0, poidsSuivants = 0 }
    for _, d in ipairs(C.joursOuvrables(n.year, n.month)) do
      local p = C.poids(n.year, n.month, d)
      c.total = c.total + p
      if p == 0 then
        -- absent toute la journée : ni compté, ni proposé
      elseif d < n.day then
        c.ecoules = c.ecoules + p
      elseif d == n.day then
        c.ouvre, c.poidsJour = true, p
        c.deb = aHeure(n.year, n.month, d, heureDebut(n.year, n.month, d))
        c.fin = aHeure(n.year, n.month, d, CONF.heureFin)
        local duree = C.travail(c.deb, c.fin)   -- pause déjeuner déduite
        c.frac = duree > 0 and math.max(0, math.min(1, C.travail(c.deb, math.max(c.deb, t)) / duree)) or 1
      else
        c.suivants[#c.suivants + 1] = d
        c.poidsSuivants = c.poidsSuivants + p
      end
    end
    return c
  end

  -- « dim. 6/12 à 15:00 »
  function C.jourHeure(t)
    local j = os.date("*t", t)
    return JOURS[j.wday] .. " " .. j.day .. "/" .. j.month .. " à " .. os.date("%H:%M", t)
  end

  -- « Relevé de 16:54 » le jour même, sinon « Relevé du mer. 23/12/2026 à 16:54 » (un relevé ancien doit se voir)
  function C.dateReleve(t)
    if os.date("%Y-%m-%d", t) == os.date("%Y-%m-%d") then return "Relevé de " .. os.date("%H:%M", t) end
    local j = os.date("*t", t)
    return "Relevé du " .. JOURS[j.wday] .. " " .. string.format("%02d/%02d/%d", j.day, j.month, j.year) .. " à "
      .. os.date("%H:%M", t)
  end

  function C.nomJour(c, d)
    local w = os.date("*t", midi(c.n.year, c.n.month, d)).wday
    return JOURS[w] .. " " .. d .. "/" .. c.n.month
  end

  return C
end

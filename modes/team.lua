-- Mode Team (et offres à limites de débit) : rate_limits.seven_day et five_hour de get_usage, en pourcentage
-- (utilization_precise, à défaut utilization), avec leur heure de remise à zéro (resets_at, ISO 8601).
-- Module pur (sans Hammerspoon) : extraction du relevé, état mémorisé, fenêtres affichées, lignes du menu.
--
-- Limites de débit, et non budget : ce qui n'est pas consommé ne se reporte pas, donc aucun plafond calculé.
-- Fenêtre longue = semaine glissante de 7 jours, fenêtre courte = session de 5 h. Fin lue dans resets_at,
-- début = fin − durée de la fenêtre : aucune heure codée en dur.
--
-- Repère de la semaine : part du temps de travail de la fenêtre déjà écoulée (8 h 30 → 19 h, lundi au vendredi,
--   jours fériés et absences exclus, comme en Entreprise) ; rouge au-delà de repère + le plus grand de 20 % du
--   repère et d'une journée de travail (part normale).
-- Repère de la session : part des 5 h écoulée (temps calendaire) ; tolérance absolue de 3 % (une session
--   démarre par une consommation) ; rouge au-delà de repère + le plus grand de 20 % du repère et d'une heure.
-- 100 % atteint : toujours rouge. Fenêtre terminée depuis le relevé : remise à zéro, 0 % en attendant le suivant.
return function(CONF, calendrier, fenetres, format)
  local T = {}

  T.LIBELLE = "Team"
  T.NOMS = { fenetreLongue = "semaine", fenetreCourte = "session de 5 h", valeurs = "pourcentages" }

  local SEMAINE, SESSION = 7 * 86400, 5 * 3600

  local function lire(x)
    if type(x) ~= "table" then return nil end
    local pct = x.utilization_precise or x.utilization
    if type(pct) ~= "number" then return nil end
    return { pct = pct, fin = format.dateISO(x.resets_at) }
  end

  -- Relevé brut (rate_limits de get_usage) → { semaine, session } : { pct, fin } chacune (fin éventuellement nil)
  function T.extraire(rl)
    if not rl then return nil end
    local semaine, session = lire(rl.seven_day), lire(rl.five_hour)
    if semaine or session then return { semaine = semaine, session = session } end
  end

  -- État mémorisé : dernier relevé seulement (pas de base à conserver)
  function T.memoriser(_, v, ts)
    return { semaine = v.semaine, session = v.session, ts = ts }
  end

  function T.etat(s, t, intervalleReleve)
    if not s or not s.ts then return nil end
    return { s = s, t = t, perime = (t - s.ts) > 3 * intervalleReleve }
  end

  local function seuil(repere, partNormale)
    return math.min(repere + math.max(repere * CONF.seuilRougePct, partNormale), 0.995)
  end

  -- Fenêtre sans échéance en cours (pas de session ouverte, ou remise à zéro passée depuis le relevé)
  local function inactive(w)
    local pct = (w and not w.fin) and w.pct or 0
    return { texte = format.pourcent(pct), remplissage = pct / 100, couleur = pct == 0 and "vert" or "gris" }
  end

  -- Fenêtres { fenetreLongue, fenetreCourte } : texte, remplissage, repere, seuilRouge, margeAbsolue, couleur
  function T.fenetres(e)
    if not e then
      return { fenetreLongue = { texte = "…", remplissage = 0, couleur = "gris" },
               fenetreCourte = { texte = "…", remplissage = 0, couleur = "gris" } }
    end
    local s, t = e.s, e.t
    local longue, courte

    local w = s.semaine
    if w and w.fin and t < w.fin then
      local debut = w.fin - SEMAINE
      local total = calendrier.travail(debut, w.fin)
      local repere, partNormale
      if total > 0 then
        repere = calendrier.travail(debut, t) / total
        partNormale = math.min(1, calendrier.dureeJour() / total)
      else   -- semaine sans aucun jour ouvré : temps calendaire
        repere, partNormale = (t - debut) / SEMAINE, 1 / 7
      end
      longue = { texte = format.pourcent(w.pct), remplissage = w.pct / 100, repere = repere,
                 seuilRouge = seuil(repere, partNormale), debut = debut, fin = w.fin }
      longue.couleur = fenetres.couleur(longue)
    else
      longue = inactive(w)
    end

    local x = s.session
    if x and x.fin and t < x.fin then
      local debut = x.fin - SESSION
      -- Repère : part écoulée de la session, pause déjeuner déduite (le repère s'arrête pendant la pause)
      local duree = calendrier.horsPause(debut, x.fin)
      local repere = duree > 0 and math.max(0, math.min(1, calendrier.horsPause(debut, t) / duree)) or 1
      courte = { texte = format.pourcent(x.pct), remplissage = x.pct / 100, repere = repere,
                 seuilRouge = seuil(repere, 1 / 5), margeAbsolue = CONF.margeVert, debut = debut, fin = x.fin }
      courte.couleur = fenetres.couleur(courte)
    else
      courte = inactive(x)
    end

    if e.perime then longue.couleur, courte.couleur = "gris", "gris" end
    return { fenetreLongue = longue, fenetreCourte = courte }
  end

  -- Lignes d'information du menu : { texte, couleur éventuelle } ; couleurs reprises des fenêtres
  function T.lignesMenu(e)
    local L = {}
    if not e then
      L[#L + 1] = { "Aucun relevé" }
      return L
    end
    local F = T.fenetres(e)
    local longue, courte = F.fenetreLongue, F.fenetreCourte
    local function etat(f) return f.couleur ~= "gris" and f.couleur or nil end
    L[#L + 1] = { "Cette semaine : " .. longue.texte, etat(longue) }
    if courte.debut then
      L[#L + 1] = { "Depuis " .. os.date("%H:%M", courte.debut) .. " : " .. courte.texte, etat(courte) }
      L[#L + 1] = { "Fin de la session : " .. os.date("%H:%M", courte.fin) }
    else
      L[#L + 1] = { "Aucune session en cours" }
    end
    if longue.fin then L[#L + 1] = { "Remise à zéro de la semaine : " .. calendrier.jourHeure(longue.fin) } end
    L[#L + 1] = { "Relevé de " .. os.date("%H:%M", e.s.ts) .. (e.perime and " (périmé)" or "") }
    return L
  end

  return T
end

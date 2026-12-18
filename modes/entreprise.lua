-- Mode Entreprise : budget mensuel en dollars (rate_limits.spend de get_usage, en unités mineures : 350 = 3,50 $).
-- Même source que Claude › Paramètres › Utilisation (vérifié : 3,50 $ des deux côtés). Claude Usage n'est pas
-- utilisé : sa valeur Entreprise diverge de la page et il ne rafraîchit que le profil actif.
-- Module pur (sans Hammerspoon) : extraction du relevé, état mémorisé, fenêtres affichées, lignes du menu.
--
-- Fenêtre longue = mois (remise à zéro le 1er à 00 h UTC, soit 01 h à Paris), fenêtre courte = jour.
--
-- Plafond du jour si restant du matin équiréparti :
--   base            = cumul du mois en début de journée (dernier relevé de la veille : rien n'est consommé la nuit) ;
--   part du jour    = (limite − base) × poids du jour ÷ jours ouvrés restants pondérés, aujourd'hui compris
--                     (demi-journée d'absence : poids 0,5, donc demi-part) ;
--   plafond du jour = base + part du jour (cumul du mois à ne pas dépasser ce soir).
--   Jauge courte : remplissage = consommé depuis le matin ÷ part du jour ; repère = part de la journée de travail
--   écoulée ; marge absolue 3 % ; rouge dès que la part du jour est dépassée (seuil 1).
--   Premier relevé sans historique : la base est le relevé lui-même (« base approximative »), exacte dès le lendemain.
--
-- Rythme régulier du mois :
--   Jauge longue : remplissage = cumul ÷ limite ; repère = jours ouvrés écoulés (journée en cours au prorata)
--   ÷ jours ouvrés du mois ; rouge au-delà de repère + le plus grand de 20 % du repère et d'une part normale
--   (1 ÷ jours ouvrés du mois).
--   Lecture équivalente : les parts des jours à venir restent-elles au moins égales à la part normale ?
--   Distinct de la couleur du jour : une journée peut dépasser sa part sans mettre le mois en danger.
return function(CONF, calendrier, fenetres, format)
  local E = {}

  E.LIBELLE = "Entreprise"
  E.NOMS = { fenetreLongue = "mois", fenetreCourte = "jour", valeurs = "montants", enPourcentage = true }

  local function montant(x)  -- { amount_minor, exponent } → dollars
    return x and x.amount_minor and x.amount_minor / 10 ^ (x.exponent or 2)
  end

  -- Relevé brut (rate_limits de get_usage) → consommé et limite, en dollars
  function E.extraire(rl)
    local used, limite
    if rl and rl.spend then used, limite = montant(rl.spend.used), montant(rl.spend.limit) end
    if not used and rl and rl.extra_usage and rl.extra_usage.used_credits then
      local div = 10 ^ (rl.extra_usage.decimal_places or 2)
      used = rl.extra_usage.used_credits / div
      limite = rl.extra_usage.monthly_limit and rl.extra_usage.monthly_limit / div
    end
    if used then return { used = used, limite = limite or CONF.budgetParDefaut } end
  end

  -- Mise à jour de l'état mémorisé : base du matin (dernier relevé de la veille), remise à zéro mensuelle
  -- v : valeurs extraites ({ used, limite }) ; ts : heure du relevé
  function E.memoriser(s, v, ts)
    local used, limite = v.used, v.limite
    local mois, jour = os.date("!%Y-%m", ts), os.date("%Y-%m-%d", ts)
    if not s or not s.mois then
      s = { mois = mois, jour = jour, debutJour = used, approx = true }   -- premier relevé : base approximative
    elseif s.mois ~= mois then
      s = { mois = mois, jour = jour, debutJour = 0, approx = false }     -- nouveau mois
    elseif s.jour ~= jour then
      s.jour, s.debutJour, s.approx = jour, s.used or used, false         -- nouveau jour : base = dernier relevé
    end
    s.used, s.limite, s.ts = used, limite, ts
    return s
  end

  -- Plafond du jour (voir en-tête) ; hors jour ouvré : plafond du prochain jour ouvré
  function E.plafond(c, used, debutJour, limite)
    if c.ouvre then
      local n = c.poidsJour + c.poidsSuivants
      return debutJour + (limite - debutJour) * c.poidsJour / n, "aujourd'hui", n
    elseif #c.suivants > 0 then
      local p1 = calendrier.poids(c.n.year, c.n.month, c.suivants[1])
      return used + (limite - used) * p1 / c.poidsSuivants, calendrier.nomJour(c, c.suivants[1]), c.poidsSuivants
    end
    return limite, nil, 0
  end

  -- État complet à l'instant t (nil si aucun relevé ce mois-ci)
  function E.etat(s, t, intervalleReleve)
    if not s or not s.used or s.mois ~= os.date("!%Y-%m", t) then return nil end
    local c = calendrier.mois(t)
    local plafond, pour, nRestants = E.plafond(c, s.used, s.debutJour, s.limite)
    return { s = s, t = t, c = c, plafond = plafond, pour = pour, nRestants = nRestants,
             perime = (t - s.ts) > 3 * intervalleReleve }
  end

  -- Fenêtres { fenetreLongue, fenetreCourte } : texte (« 23,4/200 »), textePourcent (« 12% », préférence
  -- « Montants en pourcentage »), remplissage, repere, seuilRouge, margeAbsolue, couleur
  -- Repère et couleur sont calculés une seule fois ici, à partir des mêmes valeurs.
  function E.fenetres(e)
    if not e then
      return { fenetreLongue = { texte = "…", remplissage = 0, couleur = "gris" },
               fenetreCourte = { texte = "…", remplissage = 0, couleur = "gris" } }
    end
    local s, c = e.s, e.c
    local total = c.total > 0 and c.total or 1
    local repereMois = (c.ecoules + c.frac * c.poidsJour) / total
    local longue = { texte = format.nombre(s.used) .. "/" .. format.nombre(s.limite),
                     textePourcent = format.pourcent(100 * s.used / s.limite),
                     remplissage = s.used / s.limite, repere = repereMois,
                     seuilRouge = repereMois + math.max(repereMois * CONF.seuilRougePct, 1 / total) }
    longue.couleur, longue.degre = fenetres.couleur(longue), fenetres.degre(longue)
    local courte
    if c.ouvre then
      local budget, conso = e.plafond - s.debutJour, s.used - s.debutJour
      courte = { texte = format.nombre(conso) .. "/" .. format.nombre(budget),
                 textePourcent = budget > 0 and format.pourcent(100 * conso / budget) or "–",
                 remplissage = budget > 0 and conso / budget or (conso > 0 and math.huge or 0),
                 repere = c.frac, seuilRouge = 1, margeAbsolue = CONF.margeVert,
                 conso = conso, budget = budget }
      courte.couleur, courte.degre = fenetres.couleur(courte), fenetres.degre(courte)
    else
      courte = { texte = "repos", remplissage = 0, couleur = "gris" }
    end
    if e.perime then longue.couleur, courte.couleur = "gris", "gris" end
    return { fenetreLongue = longue, fenetreCourte = courte }
  end

  -- Lignes d'information du menu : { texte, couleur éventuelle, degré éventuel } ; couleurs reprises des fenêtres
  -- (une seule source). prefs.degrade : prochain seuil indiqué (« orange à 36 % », « rouge à 9,65 $ »).
  function E.lignesMenu(e, prefs)
    local fr, L = format.fr, {}
    if not e then
      L[#L + 1] = { "Aucun relevé ce mois-ci" }
      return L
    end
    local s, c = e.s, e.c
    local F = E.fenetres(e)
    local function etat(f) return f.couleur ~= "gris" and f.couleur or nil end
    local function degre(f) return f.couleur ~= "gris" and f.degre or nil end
    -- Prochain seuil, en fraction de la capacité de la fenêtre (nil : déjà rouge, ou préférence inactive)
    local function seuil(f)
      if not (prefs and prefs.degrade) or f.couleur == "gris" then return nil end
      if f.couleur == "vert" then return "orange", fenetres.limiteVert(f) end
      if f.couleur == "orange" then return "rouge", f.seuilRouge end
    end
    local suite = ""
    local nom, v = seuil(F.fenetreLongue)
    if nom then suite = " · " .. nom .. " à " .. fr(100 * v, 1) .. " %" end
    L[#L + 1] = { "Ce mois-ci : " .. fr(s.used, 2) .. " $ sur " .. fr(s.limite, 2) .. " $ (" .. fr(100 * s.used / s.limite, 1) .. " %)" .. suite,
                  etat(F.fenetreLongue), degre(F.fenetreLongue) }
    if e.pour then
      L[#L + 1] = { "Plafond " .. e.pour .. " : " .. fr(e.plafond, 2) .. " $" .. (s.approx and c.ouvre and " (base approximative)" or "") }
      if c.ouvre then
        local C = F.fenetreCourte
        local suiteJour = ""
        local nomJ, vJ = seuil(C)
        if nomJ and C.budget > 0 then suiteJour = " · " .. nomJ .. " à " .. fr(vJ * C.budget, 2) .. " $" end
        L[#L + 1] = { "Depuis ce matin : " .. fr(C.conso, 2) .. " $ sur " .. fr(C.budget, 2) .. " $" .. suiteJour, etat(C), degre(C) }
      end
      L[#L + 1] = { "Jours ouvrés restants" .. (c.ouvre and " (aujourd'hui compris)" or "") .. " : " .. format.jours(e.nRestants) .. " / " .. format.jours(c.total) }
    else
      L[#L + 1] = { "Plus aucun jour ouvré ce mois-ci" }
    end
    L[#L + 1] = { "Relevé de " .. os.date("%H:%M", s.ts) .. (e.perime and " (périmé)" or "") }
    return L
  end

  return E
end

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
--
-- Dépenses bloquées (limite de l'organisation ou de l'utilisateur) : signalées par get_usage (spend_limit_reached,
-- disabled_reason, enabled), ou déduites d'un cumul qui retombe à 0 en cours de mois (constaté le 29/12/2026, limite
-- de l'organisation atteinte : 0 $ après 176,43 $). Les dernières valeurs valables sont gardées ; s.blocage =
-- { texte, deduit } ; barre : « stop » et jauge du jour rouge ; la jauge du mois reste celle du budget individuel, que
-- la limite de l'organisation n'entame pas ; notification macOS à l'entrée et à la sortie (init.lua).
return function(CONF, calendrier, fenetres, format)
  local E = {}

  -- Codes disabled_reason en clair ; code inconnu : affiché tel quel
  local RAISONS = {
    org_level_disabled = "dépenses désactivées par l'organisation",
    org_level_disabled_until = "limite mensuelle de l'organisation atteinte",
    member_level_disabled = "dépenses désactivées pour ce compte",
    out_of_credits = "crédits épuisés",
  }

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
    local x, sp = rl and rl.extra_usage or {}, rl and rl.spend or {}
    local raison = type(x.disabled_reason) == "string" and x.disabled_reason
                or type(sp.disabled_reason) == "string" and sp.disabled_reason or nil
    local blocage
    if raison then
      blocage = RAISONS[raison] or ("motif « " .. raison .. " »")
    elseif x.spend_limit_reached == true then
      blocage = (used and limite and used >= limite) and "votre limite individuelle est atteinte"
        or "limite de dépenses atteinte"
    elseif x.is_enabled == false or sp.enabled == false then
      blocage = "dépenses désactivées"
    end
    if used or blocage then
      return { used = used or 0, limite = limite, blocage = blocage and { texte = blocage } or nil }
    end
  end

  -- Mise à jour de l'état mémorisé : base du matin (dernier relevé de la veille), remise à zéro mensuelle
  -- v : valeurs extraites ({ used, limite }) ; ts : heure du relevé
  function E.memoriser(s, v, ts)
    local used, limite = v.used, v.limite or (s and s.limite) or CONF.budgetParDefaut
    local mois, jour = os.date("!%Y-%m", ts), os.date("%Y-%m-%d", ts)
    if not s or not s.mois then
      s = { mois = mois, jour = jour, debutJour = used, approx = true }   -- premier relevé : base approximative
    elseif s.mois ~= mois then
      s = { mois = mois, jour = jour, debutJour = 0, approx = false }     -- nouveau mois
    elseif s.jour ~= jour then
      s.jour, s.debutJour, s.approx = jour, s.used or used, false         -- nouveau jour : base = dernier relevé
    end
    s.ts = ts
    local connu = math.max(s.used or 0, s.debutJour)   -- dernier cumul valable du mois
    local blocage = v.blocage
    if not blocage and used == 0 and connu > 0 then
      blocage = { texte = "cumul retombé à 0 $, limite de l'organisation sans doute atteinte", deduit = true }
    end
    s.blocage = blocage
    if blocage and used < connu then
      -- Valeur sans signification : dernier cumul gardé (minimum si le relevé d'avant avait déjà été perdu)
      if (s.used or 0) < s.debutJour then s.auMoins = true end
      s.used, s.limite = connu, s.limite or limite
      return s
    end
    if used < 0.5 * s.debutJour then s.debutJour, s.approx = used, true end   -- vraie remise à zéro en cours de mois
    s.used, s.limite, s.auMoins = used, limite, nil
    return s
  end

  -- Remise à zéro suivante : le 1er du mois à 00 h UTC
  function E.finMois(t)
    local u = os.date("!*t", t)
    local function jour0(a, m)   -- 00 h UTC le 1er du mois, en temps Unix (calcul des jours civils)
      if m > 12 then a, m = a + 1, 1 end
      local y = m <= 2 and a - 1 or a
      local ere = y // 400
      local yoe = y - ere * 400
      local doy = (153 * (m + (m > 2 and -3 or 9)) + 2) // 5
      return (ere * 146097 + yoe * 365 + yoe // 4 - yoe // 100 + doy - 719468) * 86400
    end
    return jour0(u.year, u.month + 1)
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
    if s.blocage then
      courte = { texte = "stop", textePourcent = "stop", remplissage = 1, couleur = "rouge", degre = 2,
                 conso = s.used - s.debutJour, budget = courte.budget or 0 }
    end
    if e.perime then longue.couleur, courte.couleur = "gris", "gris" end
    return { fenetreLongue = longue, fenetreCourte = courte }
  end

  -- Lignes d'information du menu : { texte, couleur éventuelle, degré éventuel } ; couleurs reprises des fenêtres
  -- (une seule source). prefs.degrade : prochain seuil indiqué, comme les montants (« orange à 144,60 $ (72,3 %) »).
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
      if not (prefs and prefs.degrade) then return nil end
      return fenetres.prochainSeuil(f)
    end
    if s.blocage then
      L[#L + 1] = { "Dépenses bloquées : " .. s.blocage.texte, "rouge" }
      L[#L + 1] = { "Votre budget ce mois-ci : " .. (s.auMoins and "au moins " or "") .. fr(s.used, 2) .. " $ sur " .. fr(s.limite, 2)
        .. " $ (dernière valeur connue)", etat(F.fenetreLongue),
        degre(F.fenetreLongue) }
      if c.ouvre and not s.auMoins then
        L[#L + 1] = { "Depuis ce matin : " .. fr(F.fenetreCourte.conso, 2) .. " $" }
      end
      L[#L + 1] = { "Prochaine remise à zéro mensuelle : " .. calendrier.jourHeure(E.finMois(e.t)) }
      L[#L + 1] = { calendrier.dateReleve(s.ts) .. (e.perime and " (périmé)" or "") }
      return L
    end
    local suite = ""
    local nom, v = seuil(F.fenetreLongue)
    if nom then suite = " · " .. nom .. " à " .. fr(v * s.limite, 2) .. " $ (" .. fr(100 * v, 1) .. " %)" end
    L[#L + 1] = { "Ce mois-ci : " .. fr(s.used, 2) .. " $ sur " .. fr(s.limite, 2) .. " $ (" .. fr(100 * s.used / s.limite, 1) .. " %)" .. suite,
                  etat(F.fenetreLongue), degre(F.fenetreLongue) }
    if e.pour then
      L[#L + 1] = { "Plafond " .. e.pour .. " : " .. fr(e.plafond, 2) .. " $" .. (s.approx and c.ouvre and " (base approximative)" or "") }
      if c.ouvre then
        local C = F.fenetreCourte
        local suiteJour = ""
        local nomJ, vJ = seuil(C)
        if nomJ and C.budget > 0 then
          suiteJour = " · " .. nomJ .. " à " .. fr(vJ * C.budget, 2) .. " $ (" .. fr(100 * vJ, 1) .. " %)"
        end
        L[#L + 1] = { "Depuis ce matin : " .. fr(C.conso, 2) .. " $ sur " .. fr(C.budget, 2) .. " $" .. suiteJour, etat(C), degre(C) }
      end
      L[#L + 1] = { "Jours ouvrés restants ce mois-ci" .. (c.ouvre and " (aujourd'hui compris)" or "") .. " : " .. format.jours(e.nRestants) .. " / " .. format.jours(c.total) }
    else
      L[#L + 1] = { "Plus aucun jour ouvré ce mois-ci" }
    end
    L[#L + 1] = { calendrier.dateReleve(s.ts) .. (e.perime and " (périmé)" or "") }
    return L
  end

  return E
end

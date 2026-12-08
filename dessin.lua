-- Rendu de l'élément de la barre des menus : icônes, jauges, montants. Image unique dessinée avec hs.canvas puis posée
-- comme icône (non « template » : couleurs conservées). Hauteur fixe H = 22 points (barre des menus).
--
-- Jauges (fenêtre longue d'abord : en haut, à l'extérieur ou à gauche) :
--   barres : superposées (une seule jauge à deux barres) ou côte à côte ;
--   cercles : concentriques (inversés en option : fenêtre courte à l'extérieur) ou côte à côte (fenêtre courte en
--     plus petit cercle en option, CONF.rapportPetitCercle de la hauteur, centré verticalement) ;
--   étoiles Claude : deux cadrans côte à côte ; la part de l'étoile comprise dans le secteur consommé (départ à midi,
--     sens horaire) prend la couleur d'état, le reste est transparent ; repère = rayon blanc. Rendu : étoile,
--     effacement de la part non consommée (« destinationOut »), couleur sur le reste (« sourceAtop ») ; la règle de
--     composition n'est pas appliquée aux images (constaté).
-- Montants (position décidée par init.lua, voir preferences.positionMontants) :
--   « droite » : à droite des jauges, sur deux lignes ; barres côte à côte : chaque montant suit sa barre ;
--   « dessous » : sous les jauges (jauges réduites) ; une seule jauge (barres superposées, cercles concentriques) :
--     les deux montants à la suite, séparés par une virgule ;
--   « dedans » : dans les cercles côte à côte ;
--   « aucune » : montants masqués.
-- Tailles maximisées : marge de CONF.margeChiffres (1 point) au-dessus, entre et sous les lignes de chiffres ; cercles
-- au contact des bords (rayon + demi-trait = moitié de la hauteur disponible). Proportions de Menlo (dérivée de
-- DejaVu Sans Mono, 2048 unités par cadratin) : haut des chiffres à 1520, bas de la virgule à −287, ascendante 1901,
-- descendante 483.
-- Toute consommation non nulle reste visible (largeur ou arc minimal) ; gris = relevé périmé ou absent.
-- Deux palettes, choisies par sombre (préférence « Barre des menus », ou pastille) : claire pour une barre sombre,
-- foncée pour une barre claire. Pastille (option « Pastille sombre ») : fond noir arrondi à 70 % derrière l'élément.
return function(CONF)
  local D = {}

  -- Pour fond sombre : couleurs vives d'origine, au choix de l'utilisateur (contraste ≈ 5,4 à 7,6 sur noir)
  local CLAIRE = { vert = { hex = "#30A46C" }, orange = { hex = "#F76B15" }, rouge = { hex = "#E5484D" },
                   gris = { white = 0.6 }, piste = { white = 1, alpha = 0.25 }, repere = { white = 1 } }
  local FONCEE = { vert = { hex = "#1F7A4D" }, orange = { hex = "#B5590F" }, rouge = { hex = "#B42318" },
                   gris = { white = 0.45 }, piste = { white = 0, alpha = 0.2 }, repere = { white = 0 } }

  local H, TRAIT = 22, 2.5
  local ENCRE, DECALAGE, CHIFFRE = (1520 + 287) / 2048, (1901 - 1520) / 2048, 1520 / 2048
  local HAUTEUR_LIGNE = (1901 + 483) / 2048
  local LARGEUR_MIN_JAUGE = 12   -- points : hauteur minimale des jauges quand les montants sont dessous

  local function quart(x) return math.floor(x * 4) / 4 end   -- arrondi au quart de point inférieur

  -- F : { fenetreLongue, fenetreCourte } (voir modes/*.fenetres) ; prefs : préférences d'affichage ; icones : images ;
  -- sombre : barre (ou pastille) sombre ; etoile : silhouette de l'étoile Claude ; pos : position des montants
  function D.image(F, prefs, icones, sombre, etoile, pos)
    local COULEURS = sombre and CLAIRE or FONCEE
    local L = { F.fenetreLongue, F.fenetreCourte }
    local forme = prefs.forme or "barres"
    if forme == "etoiles" and not etoile then forme = "cercles" end
    local unique = (forme == "barres" and prefs.barresSuperposees ~= false)
                or (forme == "cercles" and prefs.concentriques ~= false)   -- une seule jauge pour les deux fenêtres
    pos = pos or "droite"
    local m = CONF.margeChiffres or 1
    local police = CONF.policeChiffres.name
    local marge = prefs.fondSombre and 4 or 0   -- espace intérieur de la pastille, à gauche et à droite
    local elements = {}

    local function texte(l) return (prefs.pourcentages and l.textePourcent) or l.texte end
    -- Côté de la jauge i parmi des cercles côte à côte de côté g : fenêtre courte réduite si l'option est cochée
    local function coteCercle(i, g)
      if forme == "cercles" and not unique and i == 2 and prefs.petitCercle ~= false then
        return quart(g * (CONF.rapportPetitCercle or 0.8))
      end
      return g
    end
    local function largeurTexte(t, taille) return hs.drawing.getTextDrawingSize(t, { font = police, size = taille }).w end
    local function style(t, couleur, taille) return hs.styledtext.new(t, { font = { name = police, size = taille }, color = couleur }) end

    -- Texte (chaîne stylée) dont le haut des chiffres est à yEncre ; centré dans la largeur w si centre (cadre de
    -- largeur w exactement), sinon aligné à gauche (cadre élargi de 2 points pour ne rien couper)
    local function ecrire(st, x, yEncre, taille, w, centre)
      if centre then st = st:setStyle({ paragraphStyle = { alignment = "center" } }) end
      elements[#elements + 1] = { type = "text", text = st,
        frame = { x = x, y = yEncre - DECALAGE * taille, w = centre and w or w + 2, h = HAUTEUR_LIGNE * taille + 2 } }
    end

    -- Barre horizontale (piste, remplissage, repère) dans le cadre x, y, w (hauteur 4)
    local function barre(l, x, y, w)
      elements[#elements + 1] = { type = "rectangle", action = "fill", fillColor = COULEURS.piste,
        roundedRectRadii = { xRadius = 1.5, yRadius = 1.5 }, frame = { x = x, y = y, w = w, h = 4 } }
      local r = math.max(0, math.min(1, l.remplissage)) * w
      if l.remplissage > 0 then r = math.max(r, 2) end   -- toujours visible dès qu'il y a une consommation
      if r > 0 then
        elements[#elements + 1] = { type = "rectangle", action = "fill", fillColor = COULEURS[l.couleur],
          roundedRectRadii = { xRadius = 1.5, yRadius = 1.5 }, frame = { x = x, y = y, w = r, h = 4 } }
      end
      if l.repere then
        elements[#elements + 1] = { type = "rectangle", action = "fill", fillColor = COULEURS.repere,
          frame = { x = x + math.max(0, math.min(1, l.repere)) * w - 0.5, y = y - 1, w = 1, h = 6 } }
      end
    end

    -- Anneau de rayon r centré en cx, cy ; départ à midi, sens horaire
    local function anneau(l, cx, cy, r)
      elements[#elements + 1] = { type = "circle", action = "stroke", strokeColor = COULEURS.piste, strokeWidth = TRAIT,
        center = { x = cx, y = cy }, radius = r }
      local f = math.max(0, math.min(1, l.remplissage))
      if l.remplissage > 0 then f = math.max(f, 0.04) end
      if f > 0 then
        elements[#elements + 1] = { type = "arc", action = "stroke", arcRadii = false, strokeColor = COULEURS[l.couleur],
          strokeWidth = TRAIT, center = { x = cx, y = cy }, radius = r, startAngle = 0, endAngle = 360 * f }
      end
      if l.repere then
        local a = 2 * math.pi * math.max(0, math.min(1, l.repere))
        local s1, c1 = math.sin(a), math.cos(a)
        elements[#elements + 1] = { type = "segments", action = "stroke", strokeColor = COULEURS.repere, strokeWidth = 1,
          coordinates = { { x = cx + (r - 2) * s1, y = cy - (r - 2) * c1 }, { x = cx + (r + 2) * s1, y = cy - (r + 2) * c1 } } }
      end
    end

    -- Cadran « étoile » de côté cote, posé en x, y (dessiné à part : les règles de composition visent tout son canevas)
    local function cadranEtoile(l, x, y, cote)
      local c = cote / 2
      local cv = hs.canvas.new({ x = 0, y = 0, w = cote, h = cote })
      local f = math.max(0, math.min(1, l.remplissage))
      if l.remplissage > 0 then f = math.max(f, 0.04) end
      if f > 0 then
        cv[#cv + 1] = { type = "image", image = etoile, imageScaling = "scaleProportionally",
          frame = { x = 0, y = 0, w = cote, h = cote } }
        if f < 1 then
          cv[#cv + 1] = { type = "arc", action = "fill", arcRadii = true, fillColor = { white = 0 },
            center = { x = c, y = c }, radius = cote, startAngle = 360 * f, endAngle = 360, compositeRule = "destinationOut" }
        end
        cv[#cv + 1] = { type = "rectangle", action = "fill", fillColor = COULEURS[l.couleur],
          frame = { x = 0, y = 0, w = cote, h = cote }, compositeRule = "sourceAtop" }
      end
      if l.repere then
        local a = 2 * math.pi * math.max(0, math.min(1, l.repere))
        cv[#cv + 1] = { type = "segments", action = "stroke", strokeColor = COULEURS.repere, strokeWidth = 1,
          coordinates = { { x = c, y = c }, { x = c + c * math.sin(a), y = c - c * math.cos(a) } } }
      end
      local img = cv:imageFromCanvas()
      cv:delete()
      elements[#elements + 1] = { type = "image", image = img, imageScaling = "scaleProportionally",
        frame = { x = x, y = y, w = cote, h = cote } }
    end

    -- Jauge de hauteur g (haut en y0) à partir de x ; i : fenêtre (1 longue, 2 courte), nil = jauge unique ; renvoie sa largeur
    local function jauge(i, x, y0, g)
      local cy = y0 + g / 2
      if forme == "barres" then
        local LJ = CONF.largeurJauge
        if i then
          barre(L[i], x, cy - 2, LJ)
        else   -- superposées : deux barres de 4, écart de 6 (comme à l'origine sur 22 points)
          local e = math.max(2, math.min(6, g - 10))   -- 6 sur 22 points ; réduit si les montants sont dessous
          local y1 = cy - (8 + e) / 2
          barre(L[1], x, y1, LJ)
          barre(L[2], x, y1 + 4 + e, LJ)
        end
        return LJ
      elseif forme == "cercles" then
        local rExt = g / 2 - TRAIT / 2
        if i then
          anneau(L[i], x + g / 2, cy, rExt)
        else
          local ext, int = L[1], L[2]
          if prefs.inverse then ext, int = L[2], L[1] end   -- option « cercles inversés »
          anneau(ext, x + g / 2, cy, rExt)
          anneau(int, x + g / 2, cy, math.max(1.5, rExt - 4))
        end
        return g
      else
        cadranEtoile(L[i], x, y0, g)
        return g
      end
    end

    -- Icônes (logos)
    local cote, ecart = 16, 4
    local x = marge
    for _, im in ipairs(icones) do
      elements[#elements + 1] = { type = "image", image = im, imageScaling = "scaleProportionally",
        frame = { x = x, y = (H - cote) / 2, w = cote, h = cote } }
      x = x + cote + ecart
    end

    local deuxLignes = quart((H - 3 * m) / (2 * ENCRE))   -- police des montants sur deux lignes (≈ 10,75)
    if pos == "dessous" then
      -- Montants sous les jauges : une ligne de chiffres en bas, jauges réduites au-dessus (au moins 12 points)
      local taille = quart((H - 3 * m - LARGEUR_MIN_JAUGE) / ENCRE)
      local g = H - 3 * m - ENCRE * taille
      local yTexte = m + g + m
      local function colonne(i, st, wTexte)
        -- largeur de la jauge, sans la dessiner, pour centrer jauge et texte dans la même colonne
        local gi = coteCercle(i, g)
        local wJauge = (forme == "barres") and CONF.largeurJauge or gi
        local w = math.max(wJauge, wTexte)
        jauge(i, x + (w - wJauge) / 2, m + (g - gi) / 2, gi)
        ecrire(st, x, yTexte, taille, w, true)
        x = x + w
      end
      if unique then
        local st = style(texte(L[1]), COULEURS[L[1].couleur], taille) .. style(", ", COULEURS.repere, taille)
                .. style(texte(L[2]), COULEURS[L[2].couleur], taille)
        colonne(nil, st, largeurTexte(texte(L[1]) .. ", " .. texte(L[2]), taille))
      else
        for i, l in ipairs(L) do
          if i == 2 then x = x + 4 end
          colonne(i, style(texte(l), COULEURS[l.couleur], taille), largeurTexte(texte(l), taille))
        end
      end
    elseif pos == "dedans" and forme == "cercles" and not unique then
      -- Montants dans les cercles côte à côte : police ajustée à la largeur intérieure, avec au moins 1,5 point
      -- d'espace de chaque côté entre le texte et le cercle (≈ 14 points)
      local interieur = H - 2 * TRAIT - 3
      -- (petit cercle : police propre, ajustée à sa propre largeur intérieure)
      local function tailleDans(gi, liste)
        local t = deuxLignes
        for _, l in ipairs(liste) do
          t = math.min(t, quart(deuxLignes * (interieur - (H - gi)) / largeurTexte(texte(l), deuxLignes)))
        end
        return t
      end
      local petit = coteCercle(2, H) < H
      local tailleGrand = petit and tailleDans(H, { L[1] }) or tailleDans(H, L)
      for i, l in ipairs(L) do
        if i == 2 then x = x + 1 end
        local gi = coteCercle(i, H)
        local taille = (i == 2 and petit) and tailleDans(gi, { l }) or tailleGrand
        jauge(i, x, (H - gi) / 2, gi)
        ecrire(style(texte(l), COULEURS[l.couleur], taille), x, H / 2 - CHIFFRE * taille / 2, taille, gi, true)
        x = x + gi
      end
    elseif forme == "barres" and not unique then
      -- Barres côte à côte : chaque montant (une ligne, centrée) suit directement sa barre
      for i, l in ipairs(L) do
        if i == 2 then x = x + 6 end
        x = x + jauge(i, x, 0, H)
        if pos == "droite" then
          local t = texte(l)
          local w = largeurTexte(t, deuxLignes)
          ecrire(style(t, COULEURS[l.couleur], deuxLignes), x + 4, (H - ENCRE * deuxLignes) / 2, deuxLignes, w)
          x = x + 4 + w + 2
        end
      end
    else
      -- Jauges sur toute la hauteur, puis montants à droite sur deux lignes
      if unique then
        x = x + jauge(nil, x, 0, H)
      else
        for i = 1, 2 do
          if i == 2 then x = x + (forme == "etoiles" and 2 or 1) end
          local gi = coteCercle(i, H)
          x = x + jauge(i, x, (H - gi) / 2, gi)
        end
      end
      if pos == "droite" then
        local w = math.max(largeurTexte(texte(L[1]), deuxLignes), largeurTexte(texte(L[2]), deuxLignes))
        for i, l in ipairs(L) do
          ecrire(style(texte(l), COULEURS[l.couleur], deuxLignes), x + 4, m + (i - 1) * (ENCRE * deuxLignes + m), deuxLignes, w)
        end
        x = x + 4 + w + 2
      end
    end

    local largeur = x + marge
    local cv = hs.canvas.new({ x = 0, y = 0, w = largeur, h = H })
    if prefs.fondSombre then
      cv[1] = { type = "rectangle", action = "fill", fillColor = { white = 0, alpha = 0.7 },
                roundedRectRadii = { xRadius = 6, yRadius = 6 }, frame = { x = 0, y = 0, w = largeur, h = H } }
    end
    for _, el in ipairs(elements) do cv[#cv + 1] = el end
    local img = cv:imageFromCanvas()
    cv:delete()
    return img
  end

  return D
end

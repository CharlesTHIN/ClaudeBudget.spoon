-- Rendu de l'élément de la barre des menus : icônes, jauges (barres ou cercles), montants.
-- Image unique dessinée avec hs.canvas puis posée comme icône (non « template » : couleurs conservées).
-- Montants : police calculée pour remplir la hauteur, à 1 point des bords et entre les lignes.
-- Étoiles (essai) : deux étoiles Claude côte à côte (longue à gauche) servant de cadrans : la part de l'étoile comprise
-- dans le secteur angulaire consommé (départ à midi, sens horaire) prend la couleur d'état, le reste est invisible ;
-- repère = rayon blanc. Rendu : étoile, effacement de la part non consommée, couleur sur le reste, puis rayon.
-- Barres : fenêtre longue en haut, courte en bas. Cercles concentriques : longue à l'extérieur, courte à
-- l'intérieur (inversé en option) ; sinon côte à côte (longue à gauche). Montants à droite sur deux lignes (longue en haut).
-- Toute consommation non nulle reste visible (largeur ou arc minimal) ; gris = relevé périmé ou absent.
-- Deux palettes, choisies par sombre (voir init.lua : préférence « Barre des menus », ou pastille) : claire pour une
-- barre des menus sombre, foncée pour une barre claire (contraste WCAG ≥ 4:1 sur gris clair, ≥ 5:1 sur noir).
-- Pastille (option « Fond sombre ») : fond noir arrondi à 70 % derrière tout l'élément, pour rester lisible sur un
-- fond d'écran de luminance moyenne ou sur l'écran inactif, que macOS atténue (≈ 60 % d'opacité).
return function(CONF)
  local D = {}

  -- Pour fond sombre : couleurs vives d'origine, au choix de l'utilisateur (contraste ≈ 5,4 à 7,6 sur noir)
  local CLAIRE = { vert = { hex = "#30A46C" }, orange = { hex = "#F76B15" }, rouge = { hex = "#E5484D" },
                   gris = { white = 0.6 }, piste = { white = 1, alpha = 0.25 }, repere = { white = 1 } }
  local FONCEE = { vert = { hex = "#1F7A4D" }, orange = { hex = "#B5590F" }, rouge = { hex = "#B42318" },
                   gris = { white = 0.45 }, piste = { white = 0, alpha = 0.2 }, repere = { white = 0 } }

  -- F : { fenetreLongue, fenetreCourte } (voir modes/*.fenetres) ; prefs : préférences d'affichage ; icones : images ;
  -- sombre : barre des menus (ou pastille) sombre ; etoile : silhouette de l'étoile Claude (masque des cadrans « étoiles »)
  function D.image(F, prefs, icones, sombre, etoile)
    local COULEURS = sombre and CLAIRE or FONCEE
    local pastille = prefs.fondSombre
    local marge = pastille and 4 or 0   -- espace intérieur de la pastille, à gauche et à droite
    local rExt, rInt, rSeul = 9.75, 5.75, 9.75   -- cercles au contact des bords : rayon + demi-trait (1,25) = H / 2
    local L = { F.fenetreLongue, F.fenetreCourte }   -- ordre d'affichage : longue en haut (ou à gauche)
    local H = 22   -- hauteur de l'élément (barre des menus)
    -- Montants : la plus grande taille de police qui laisse CONF.margeChiffres (1 point) au-dessus de la ligne du
    -- haut, entre les deux lignes et sous celle du bas. Proportions de Menlo (dérivée de DejaVu Sans Mono, unités
    -- de 2048 par cadratin) : haut des chiffres à 1520, bas de la virgule à −287 → encre d'une ligne = 0,882 × taille ;
    -- haut des chiffres à (1901 − 1520) / 2048 = 0,186 × taille sous le haut du cadre de texte.
    local ENCRE, DECALAGE = (1520 + 287) / 2048, (1901 - 1520) / 2048
    local m = CONF.margeChiffres or 1
    local taille = math.floor((H - 3 * m) / (2 * ENCRE) * 4) / 4   -- arrondi au quart de point inférieur
    local yHaut = m - DECALAGE * taille
    local yBas = yHaut + ENCRE * taille + m
    local hTexte = (1901 + 483) / 2048 * taille + 2
    local police = { name = CONF.policeChiffres.name, size = taille }
    -- Texte affiché : pourcentage si la préférence est cochée et que le mode le fournit (Entreprise), sinon le texte
    local function texte(l) return (prefs.pourcentages and l.textePourcent) or l.texte end
    local largeurTexte = 0
    for _, l in ipairs(L) do
      largeurTexte = math.max(largeurTexte, hs.drawing.getTextDrawingSize(texte(l), { font = police.name, size = police.size }).w)
    end
    local cote, ecart = 16, 4
    local x = marge
    local elements = {}
    for _, im in ipairs(icones) do
      elements[#elements + 1] = { type = "image", image = im, imageScaling = "scaleProportionally",
        frame = { x = x, y = (H - cote) / 2, w = cote, h = cote } }
      x = x + cote + ecart
    end
    if prefs.forme == "etoiles" and etoile then
      -- Cadran « étoile » de côté H, dessiné à part (le masque s'applique à tout son canevas), puis posé comme image
      local function cadran(l)
        local c = H / 2
        local cv = hs.canvas.new({ x = 0, y = 0, w = H, h = H })
        local f = math.max(0, math.min(1, l.remplissage))
        if l.remplissage > 0 then f = math.max(f, 0.04) end   -- toujours visible dès qu'il y a une consommation
        local col = COULEURS[l.couleur]
        -- La règle de composition n'est pas appliquée aux images (constaté) : l'étoile est donc dessinée d'abord, puis
        -- la part non consommée en est effacée (secteur complémentaire en « destinationOut »), puis la part restante
        -- est repeinte de la couleur d'état (« sourceAtop » : seulement là où l'étoile subsiste)
        if f > 0 then
          cv[#cv + 1] = { type = "image", image = etoile, imageScaling = "scaleProportionally",
            frame = { x = 0, y = 0, w = H, h = H } }
          if f < 1 then
            cv[#cv + 1] = { type = "arc", action = "fill", arcRadii = true, fillColor = { white = 0 },
              center = { x = c, y = c }, radius = H, startAngle = 360 * f, endAngle = 360, compositeRule = "destinationOut" }
          end
          cv[#cv + 1] = { type = "rectangle", action = "fill", fillColor = col, frame = { x = 0, y = 0, w = H, h = H },
            compositeRule = "sourceAtop" }
        end
        if l.repere then
          local a = 2 * math.pi * math.max(0, math.min(1, l.repere))
          cv[#cv + 1] = { type = "segments", action = "stroke", strokeColor = COULEURS.repere, strokeWidth = 1,
            coordinates = { { x = c, y = c }, { x = c + c * math.sin(a), y = c - c * math.cos(a) } } }
        end
        local img = cv:imageFromCanvas()
        cv:delete()
        return img
      end
      for i, l in ipairs(L) do
        elements[#elements + 1] = { type = "image", image = cadran(l), imageScaling = "scaleProportionally",
          frame = { x = x + (i - 1) * (H + 2), y = 0, w = H, h = H } }
      end
      x = x + 2 * H + 2
    elseif prefs.forme == "cercles" then
      -- Fenêtre longue = anneau extérieur (ou de gauche), courte = intérieur (ou de droite) ; départ à midi, sens horaire
      local function anneau(l, cx, cy, r)
        local col = COULEURS[l.couleur]
        elements[#elements + 1] = { type = "circle", action = "stroke", strokeColor = COULEURS.piste, strokeWidth = 2.5,
          center = { x = cx, y = cy }, radius = r }
        local f = math.max(0, math.min(1, l.remplissage))
        if l.remplissage > 0 then f = math.max(f, 0.04) end   -- toujours visible dès qu'il y a une consommation
        if f > 0 then
          elements[#elements + 1] = { type = "arc", action = "stroke", arcRadii = false, strokeColor = col, strokeWidth = 2.5,
            center = { x = cx, y = cy }, radius = r, startAngle = 0, endAngle = 360 * f }
        end
        if l.repere then
          local a = 2 * math.pi * math.max(0, math.min(1, l.repere))
          local s1, c1 = math.sin(a), math.cos(a)
          elements[#elements + 1] = { type = "segments", action = "stroke", strokeColor = COULEURS.repere, strokeWidth = 1,
            coordinates = { { x = cx + (r - 2) * s1, y = cy - (r - 2) * c1 }, { x = cx + (r + 2) * s1, y = cy - (r + 2) * c1 } } }
        end
      end
      if prefs.concentriques then
        local exterieur, interieur = L[1], L[2]
        if prefs.inverse then exterieur, interieur = L[2], L[1] end   -- option « cercles inversés »
        anneau(exterieur, x + 11, H / 2, rExt)
        anneau(interieur, x + 11, H / 2, rInt)
        x = x + 22
      else
        anneau(L[1], x + 11, H / 2, rSeul)
        anneau(L[2], x + 11 + 23, H / 2, rSeul)
        x = x + 45
      end
    else
      local LJ = CONF.largeurJauge
      for i, l in ipairs(L) do
        local yJ = (i == 1) and 4 or 14
        local col = COULEURS[l.couleur]
        elements[#elements + 1] = { type = "rectangle", action = "fill", fillColor = COULEURS.piste,
          roundedRectRadii = { xRadius = 1.5, yRadius = 1.5 }, frame = { x = x, y = yJ, w = LJ, h = 4 } }
        local w = math.max(0, math.min(1, l.remplissage)) * LJ
        if l.remplissage > 0 then w = math.max(w, 2) end   -- toujours visible dès qu'il y a une consommation
        if w > 0 then
          elements[#elements + 1] = { type = "rectangle", action = "fill", fillColor = col,
            roundedRectRadii = { xRadius = 1.5, yRadius = 1.5 }, frame = { x = x, y = yJ, w = w, h = 4 } }
        end
        if l.repere then
          elements[#elements + 1] = { type = "rectangle", action = "fill", fillColor = COULEURS.repere,
            frame = { x = x + math.max(0, math.min(1, l.repere)) * LJ - 0.5, y = yJ - 1, w = 1, h = 6 } }
        end
      end
      x = x + LJ
    end
    local largeur = x
    if prefs.montants then
      for i, l in ipairs(L) do
        local yT = (i == 1) and yHaut or yBas
        elements[#elements + 1] = { type = "text",
          text = hs.styledtext.new(texte(l), { font = police, color = COULEURS[l.couleur] }),
          frame = { x = x + 4, y = yT, w = largeurTexte + 2, h = hTexte } }
      end
      largeur = x + 4 + largeurTexte + 2
    end
    largeur = largeur + marge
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

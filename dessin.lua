-- Rendu de l'élément de la barre des menus : icônes, jauges (barres ou cercles), montants.
-- Image unique dessinée avec hs.canvas puis posée comme icône (non « template » : couleurs conservées).
-- Barres : fenêtre longue en haut, courte en bas. Cercles concentriques : longue à l'extérieur, courte à
-- l'intérieur (inversé en option) ; sinon côte à côte (longue à gauche). Montants à droite sur deux lignes (longue en haut).
-- Toute consommation non nulle reste visible (largeur ou arc minimal). Couleurs vives prévues pour une barre
-- des menus sombre ; gris = relevé périmé ou absent.
return function(CONF)
  local D = {}

  local COULEURS = { vert = { hex = "#30A46C" }, orange = { hex = "#F76B15" }, rouge = { hex = "#E5484D" },
                     gris = { white = 0.6 }, piste = { white = 1, alpha = 0.25 }, repere = { white = 1 } }

  -- F : { fenetreLongue, fenetreCourte } (voir modes/*.fenetres) ; prefs : préférences d'affichage ; icones : images
  function D.image(F, prefs, icones)
    local L = { F.fenetreLongue, F.fenetreCourte }   -- ordre d'affichage : longue en haut (ou à gauche)
    local police = CONF.policeChiffres
    local largeurTexte = 0
    for _, l in ipairs(L) do
      largeurTexte = math.max(largeurTexte, hs.drawing.getTextDrawingSize(l.texte, { font = police.name, size = police.size }).w)
    end
    local H, cote, ecart = 22, 16, 4
    local x = 0
    local elements = {}
    for _, im in ipairs(icones) do
      elements[#elements + 1] = { type = "image", image = im, imageScaling = "scaleProportionally",
        frame = { x = x, y = (H - cote) / 2, w = cote, h = cote } }
      x = x + cote + ecart
    end
    if prefs.forme == "cercles" then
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
        anneau(exterieur, x + 10, H / 2, 8.5)
        anneau(interieur, x + 10, H / 2, 4.5)
        x = x + 20
      else
        anneau(L[1], x + 9, H / 2, 7.5)
        anneau(L[2], x + 9 + 20, H / 2, 7.5)
        x = x + 38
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
        local yT = (i == 1) and 0 or 10
        elements[#elements + 1] = { type = "text",
          text = hs.styledtext.new(l.texte, { font = police, color = COULEURS[l.couleur] }),
          frame = { x = x + 4, y = yT, w = largeurTexte + 2, h = 11 } }
      end
      largeur = x + 4 + largeurTexte + 2
    end
    local cv = hs.canvas.new({ x = 0, y = 0, w = largeur, h = H })
    for _, el in ipairs(elements) do cv[#cv + 1] = el end
    local img = cv:imageFromCanvas()
    cv:delete()
    return img
  end

  return D
end

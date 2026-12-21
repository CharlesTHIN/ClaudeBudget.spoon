-- Fenêtres de consommation : règle de couleur commune à toutes les fenêtres et à tous les modes.
-- Module pur (sans Hammerspoon).
--
-- Une fenêtre (longue = mois ou semaine, courte = jour ou session de 5 h) est décrite par le mode :
--   remplissage  = consommé ÷ capacité de la fenêtre (1 = capacité atteinte) ;
--   repere       = remplissage attendu à cet instant (position du repère blanc) ;
--   seuilRouge   = remplissage au-delà duquel la fenêtre est rouge ;
--   margeAbsolue = tolérance ajoutée au vert (0 par défaut).
-- Le repère blanc et la couleur viennent ainsi de la même valeur : la couleur dit en mots ce que la jauge montre.
--   vert   : remplissage ≤ repère × (1 + margeVert) + margeAbsolue ;
--   rouge  : remplissage > seuilRouge ;
--   orange : entre les deux.
-- Degré continu (préférence « Couleurs en dégradé ») : 0 = vert, 1 = orange, 2 = rouge.
--   vert pur jusqu'à CONF.debutDegrade (70 %) de la limite verte ; puis vers l'orange, atteint pile à la limite
--   verte ; puis vers le rouge, atteint pile au seuil rouge. Chaque tronçon suit t^CONF.courbeDegrade (1,6) : lent
--   au début, plus rapide à l'approche de la couleur suivante. Les limites sont celles des paliers.
return function(CONF)
  local W = {}

  -- Limite verte : remplissage maximal encore vert
  function W.limiteVert(f) return f.repere * (1 + CONF.margeVert) + (f.margeAbsolue or 0) end

  function W.degre(f)
    local r, lv, lr = f.remplissage, W.limiteVert(f), f.seuilRouge
    local g = CONF.courbeDegrade or 1.6
    local debut = (CONF.debutDegrade or 0.7) * lv
    if r > lr then return 2 end
    if r <= debut then return 0 end
    if r <= lv then return ((r - debut) / (lv - debut)) ^ g end
    return 1 + ((r - lv) / (lr - lv)) ^ g
  end

  -- Prochain seuil d'une fenêtre : nom (« orange », « rouge ») et remplissage où il est atteint ; nil si déjà rouge
  -- ou fenêtre grise
  function W.prochainSeuil(f)
    if f.couleur == "vert" then return "orange", W.limiteVert(f) end
    if f.couleur == "orange" then return "rouge", f.seuilRouge end
    return nil
  end

  function W.couleur(f)
    if f.remplissage > f.seuilRouge then return "rouge" end
    if f.remplissage <= W.limiteVert(f) then return "vert" end
    return "orange"
  end

  return W
end

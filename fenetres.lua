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
return function(CONF)
  local W = {}

  function W.couleur(f)
    if f.remplissage > f.seuilRouge then return "rouge" end
    if f.remplissage <= f.repere * (1 + CONF.margeVert) + (f.margeAbsolue or 0) then return "vert" end
    return "orange"
  end

  return W
end

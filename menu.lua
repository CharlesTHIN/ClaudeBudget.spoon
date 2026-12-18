-- Menu déroulant d'un compte : lignes d'information, actions, sous-menu Préférences, diagnostic.
-- Lignes d'information désactivées (non cliquables) avec une couleur fixe imposée : macOS grise les couleurs
-- système (labelColor) sur une entrée désactivée, mais respecte une couleur explicite. Couleurs d'état sombres.
-- Libellés des fenêtres fournis par le mode (« jour », « session de 5 h »…).
local MN = {}

local COULEURS_MENU = { vert = { hex = "#1F7A4D" }, orange = { hex = "#B5590F" }, rouge = { hex = "#B42318" } }

local function couleurTexte()
  return hs.host.interfaceStyle() == "Dark" and { hex = "#F5F5F7" } or { hex = "#1D1D1F" }
end

-- degre : couleur en dégradé (préférence « Couleurs en dégradé »), sinon palier etatCouleur
local function ligne(items, t, etatCouleur, degre)
  local c = (degre and MN.couleurs) and { hex = MN.couleurs.degrade(COULEURS_MENU, degre) } or COULEURS_MENU[etatCouleur]
  items[#items + 1] = { title = hs.styledtext.new(t, { color = c or couleurTexte(),
    font = hs.styledtext.defaultFonts.menu }), disabled = true }
end

-- lignes : { { texte, couleur éventuelle }, … } ; actions : { actualiser, ouvrir, choisir(cle, valeur), verifier } ;
-- prefs : préférences du compte ; erreur : dernier échec de relevé éventuel ; noms : libellés du mode ;
-- pos : position effective des montants
-- absences : entrée à sous-menu de saisie des absences (mode Entreprise), ou nil
function MN.construire(lignes, actions, prefs, erreur, noms, pos, absences)
  local items = {}
  for _, l in ipairs(lignes) do ligne(items, l[1], l[2], prefs.degrade and l[3] or nil) end
  if erreur then ligne(items, "Dernier relevé en échec : " .. erreur, "rouge") end
  items[#items + 1] = { title = "-" }
  if absences then
    items[#items + 1] = absences
    items[#items + 1] = { title = "-" }
  end
  if actions.reconnecter then
    items[#items + 1] = { title = "Reconnecter…", fn = actions.reconnecter }
  end
  items[#items + 1] = { title = "Actualiser maintenant", fn = actions.actualiser }
  items[#items + 1] = { title = "Ouvrir Claude › Utilisation", fn = actions.ouvrir }
  items[#items + 1] = { title = "-" }
  -- Préférences en quatre groupes, chacun sous un intitulé non cliquable et séparés par des traits : jauges, montants,
  -- barre des menus, logos. Une sous-option est décalée sous l'option dont elle dépend, et grisée quand celle-ci
  -- n'est pas choisie. pos : position effective des montants (preferences.positionMontants).
  local function titre(t) return { title = t, disabled = true } end
  local function choix(t, actif, cle, valeur, grise)
    return { title = t, checked = actif, disabled = grise, fn = actions.choisir(cle, valeur) }
  end
  local f, sansMontants = prefs.forme or "barres", not prefs.montants
  local sousMenu = {
    titre("Jauges"),
    choix("    Barres", f == "barres", "forme", "barres"),
    choix("        Superposées", prefs.barresSuperposees ~= false, "barresSuperposees", prefs.barresSuperposees == false,
      f ~= "barres"),
    choix("    Cercles", f == "cercles", "forme", "cercles"),
    choix("        Concentriques", prefs.concentriques, "concentriques", not prefs.concentriques, f ~= "cercles"),
    choix("        Inversés (" .. noms.fenetreCourte .. " à l'extérieur)", prefs.inverse, "inverse", not prefs.inverse,
      f ~= "cercles" or not prefs.concentriques),
    choix("    Étoiles Claude", f == "etoiles", "forme", "etoiles"),
    -- Entreprise seulement pour l'instant (dégradé et prochain seuil dans le menu)
    choix("    Couleurs en dégradé, prochain seuil indiqué (Entreprise)", prefs.degrade and noms.enPourcentage,
      "degrade", not prefs.degrade, not noms.enPourcentage),
    { title = "-" },
    titre("Montants"),
    choix("    Afficher les montants", prefs.montants, "montants", not prefs.montants),
    -- Entreprise : au choix (« 12% » au lieu de « 23,4/200 ») ; Team : toujours en pourcentage (case cochée, grisée)
    noms.enPourcentage
      and choix("        En pourcentage", prefs.pourcentages, "pourcentages", not prefs.pourcentages, sansMontants)
      or { title = "        En pourcentage", checked = true, disabled = true },
  }
  for _, e in ipairs({
    choix("        À droite des jauges", pos == "droite", "positionMontants", "droite", sansMontants),
    choix("        Sous les jauges", pos == "dessous", "positionMontants", "dessous", sansMontants),
    choix("        Dans les cercles (cercles non concentriques)", pos == "dedans", "positionMontants", "dedans",
      sansMontants or f ~= "cercles" or prefs.concentriques),
    { title = "-" },
    titre("Barre des menus"),
    choix("    Sombre", prefs.barre ~= "claire" and not prefs.fondSombre, "barre", "sombre", prefs.fondSombre),
    choix("    Claire", prefs.barre == "claire" and not prefs.fondSombre, "barre", "claire", prefs.fondSombre),
    choix("    Pastille sombre derrière l'élément (fond d'écran clair, écran inactif)", prefs.fondSombre, "fondSombre",
      not prefs.fondSombre),
    { title = "-" },
    titre("Logos"),
    choix("    Afficher l'icône Claude", prefs.iconeClaude, "iconeClaude", not prefs.iconeClaude),
    choix("    Logos colorisés", prefs.logosCouleur, "logosCouleur", not prefs.logosCouleur),
  }) do sousMenu[#sousMenu + 1] = e end
  items[#items + 1] = { title = "Préférences", menu = sousMenu }
  items[#items + 1] = { title = "Vérifier l'installation", fn = actions.verifier }
  return items
end

-- Menu de l'élément provisoire (recherche des comptes en cours, ou aucun compte trouvé)
-- reconnexions : { { titre, fn }, … } pour les profils déconnectés d'organisation inconnue
function MN.sansCompte(texte, verifier, reconnexions)
  local items = {}
  ligne(items, texte)
  items[#items + 1] = { title = "-" }
  for _, r in ipairs(reconnexions or {}) do items[#items + 1] = { title = r[1], fn = r[2] } end
  items[#items + 1] = { title = "Vérifier l'installation", fn = verifier }
  return items
end

return MN

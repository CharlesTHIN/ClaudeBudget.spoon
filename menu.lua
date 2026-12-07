-- Menu déroulant d'un compte : lignes d'information, actions, sous-menu Préférences, diagnostic.
-- Lignes d'information désactivées (non cliquables) avec une couleur fixe imposée : macOS grise les couleurs
-- système (labelColor) sur une entrée désactivée, mais respecte une couleur explicite. Couleurs d'état sombres.
-- Libellés des fenêtres fournis par le mode (« jour », « session de 5 h »…).
local MN = {}

local COULEURS_MENU = { vert = { hex = "#1F7A4D" }, orange = { hex = "#B5590F" }, rouge = { hex = "#B42318" } }

local function couleurTexte()
  return hs.host.interfaceStyle() == "Dark" and { hex = "#F5F5F7" } or { hex = "#1D1D1F" }
end

local function ligne(items, t, etatCouleur)
  items[#items + 1] = { title = hs.styledtext.new(t, { color = COULEURS_MENU[etatCouleur] or couleurTexte(),
    font = hs.styledtext.defaultFonts.menu }), disabled = true }
end

-- lignes : { { texte, couleur éventuelle }, … } ; actions : { actualiser, ouvrir, choisir(cle, valeur), verifier } ;
-- prefs : préférences du compte ; erreur : dernier échec de relevé éventuel ; noms : libellés du mode
function MN.construire(lignes, actions, prefs, erreur, noms)
  local items = {}
  for _, l in ipairs(lignes) do ligne(items, l[1], l[2]) end
  if erreur then ligne(items, "Dernier relevé en échec : " .. erreur, "rouge") end
  items[#items + 1] = { title = "-" }
  items[#items + 1] = { title = "Actualiser maintenant", fn = actions.actualiser }
  items[#items + 1] = { title = "Ouvrir Claude › Utilisation", fn = actions.ouvrir }
  items[#items + 1] = { title = "-" }
  -- Préférences en deux groupes, chacun sous un intitulé non cliquable : jauges et montants, puis logos
  local function titre(t) return { title = t, disabled = true } end
  items[#items + 1] = { title = "Préférences", menu = {
    titre("Jauges et " .. noms.valeurs),
    { title = "    Jauges en barres", checked = prefs.forme == "barres", fn = actions.choisir("forme", "barres") },
    { title = "    Jauges en cercles", checked = prefs.forme == "cercles", fn = actions.choisir("forme", "cercles") },
    { title = "        Cercles concentriques", checked = prefs.concentriques, disabled = prefs.forme ~= "cercles",
      fn = actions.choisir("concentriques", not prefs.concentriques) },
    { title = "        Cercles inversés (" .. noms.fenetreCourte .. " à l'extérieur)", checked = prefs.inverse,
      disabled = prefs.forme ~= "cercles" or not prefs.concentriques, fn = actions.choisir("inverse", not prefs.inverse) },
    { title = "    Afficher les " .. noms.valeurs, checked = prefs.montants, fn = actions.choisir("montants", not prefs.montants) },
    { title = "    Fond sombre (fond d'écran clair ou écran inactif)", checked = prefs.fondSombre,
      fn = actions.choisir("fondSombre", not prefs.fondSombre) },
    { title = "-" },
    titre("Logos"),
    { title = "    Afficher l'icône Claude", checked = prefs.iconeClaude, fn = actions.choisir("iconeClaude", not prefs.iconeClaude) },
    { title = "    Logos colorisés", checked = prefs.logosCouleur, fn = actions.choisir("logosCouleur", not prefs.logosCouleur) },
  } }
  items[#items + 1] = { title = "Vérifier l'installation", fn = actions.verifier }
  return items
end

-- Menu de l'élément provisoire (recherche des comptes en cours, ou aucun compte trouvé)
function MN.sansCompte(texte, verifier)
  local items = {}
  ligne(items, texte)
  items[#items + 1] = { title = "-" }
  items[#items + 1] = { title = "Vérifier l'installation", fn = verifier }
  return items
end

return MN

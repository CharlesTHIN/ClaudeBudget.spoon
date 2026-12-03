-- Menu déroulant : lignes d'information, actions, sous-menu Préférences.
-- Lignes d'information désactivées (non cliquables) avec une couleur fixe imposée : macOS grise les couleurs
-- système (labelColor) sur une entrée désactivée, mais respecte une couleur explicite. Couleurs d'état sombres.
-- Ligne « À ce rythme » retirée : elle redisait les couleurs. Lien direct claude://claude.ai/settings/usage
-- (ouvre l'instance de l'application Claude enregistrée pour ces liens : Pixid sur l'ordi Pixid).
local MN = {}

local COULEURS_MENU = { vert = { hex = "#1F7A4D" }, orange = { hex = "#B5590F" }, rouge = { hex = "#B42318" } }

local function couleurTexte()
  return hs.host.interfaceStyle() == "Dark" and { hex = "#F5F5F7" } or { hex = "#1D1D1F" }
end

-- lignes : { { texte, couleur éventuelle }, … } ; actions : { actualiser, ouvrir, choisir(cle, valeur) } ;
-- prefs : préférences en cours ; erreur : dernier échec de relevé éventuel
function MN.construire(lignes, actions, prefs, erreur)
  local items = {}
  local function ligne(t, etatCouleur)
    items[#items + 1] = { title = hs.styledtext.new(t, { color = COULEURS_MENU[etatCouleur] or couleurTexte(),
      font = hs.styledtext.defaultFonts.menu }), disabled = true }
  end
  for _, l in ipairs(lignes) do ligne(l[1], l[2]) end
  if erreur then ligne("Dernier relevé en échec : " .. erreur, "rouge") end
  items[#items + 1] = { title = "-" }
  items[#items + 1] = { title = "Actualiser maintenant", fn = actions.actualiser }
  items[#items + 1] = { title = "Ouvrir Claude › Utilisation", fn = actions.ouvrir }
  items[#items + 1] = { title = "-" }
  items[#items + 1] = { title = "Préférences", menu = {
    { title = "Jauges en barres", checked = prefs.forme == "barres", fn = actions.choisir("forme", "barres") },
    { title = "Jauges en cercles", checked = prefs.forme == "cercles", fn = actions.choisir("forme", "cercles") },
    { title = "    Cercles concentriques", checked = prefs.concentriques, disabled = prefs.forme ~= "cercles",
      fn = actions.choisir("concentriques", not prefs.concentriques) },
    { title = "    Cercles inversés (jour à l'extérieur)", checked = prefs.inverse,
      disabled = prefs.forme ~= "cercles" or not prefs.concentriques, fn = actions.choisir("inverse", not prefs.inverse) },
    { title = "-" },
    { title = "Afficher les montants", checked = prefs.montants, fn = actions.choisir("montants", not prefs.montants) },
  } }
  return items
end

return MN

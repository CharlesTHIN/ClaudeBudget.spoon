-- Préférences d'affichage, modifiées depuis le sous-menu Préférences.
-- Fichier JSON hors du Spoon (~/.config/claude-budget/preferences.json) : propre à l'utilisateur,
-- versionnable avec chezmoi si on veut les partager entre ordis. Valeurs absentes = valeurs par défaut.
local P = {}

local DOSSIER = os.getenv("HOME") .. "/.config/claude-budget"
local FICHIER = DOSSIER .. "/preferences.json"
local DEFAUT = { forme = "barres", concentriques = true, inverse = false, montants = true }   -- forme : "barres" ou "cercles"

function P.charger()
  local p = hs.json.read(FICHIER) or {}
  for k, v in pairs(DEFAUT) do if p[k] == nil then p[k] = v end end
  return p
end

function P.enregistrer(p)
  hs.fs.mkdir(os.getenv("HOME") .. "/.config")
  hs.fs.mkdir(DOSSIER)
  hs.json.write(p, FICHIER, true, true)
end

return P

-- Préférences d'affichage, propres à chaque compte, modifiées depuis le sous-menu Préférences de son élément.
-- Fichier JSON hors du Spoon (~/.config/claude-budget/preferences.json) : propre à l'utilisateur,
-- versionnable avec chezmoi si on veut les partager entre ordis.
-- Structure : { comptes = { [identifiant d'organisation] = { organisation, forme, concentriques, inverse, montants,
--   iconeClaude, logosCouleur, fondSombre, barre, pourcentages, barresSuperposees, positionMontants } } }.
-- Clés au premier niveau (format v1.x, un seul compte) : reprises comme valeurs par défaut de chaque compte.
local P = {}

local DOSSIER = os.getenv("HOME") .. "/.config/claude-budget"
local FICHIER = DOSSIER .. "/preferences.json"
local DEFAUT = { forme = "barres", concentriques = true, inverse = false, montants = true, iconeClaude = true,
                 logosCouleur = false, fondSombre = false, barre = "sombre",
                 pourcentages = false, barresSuperposees = true, degrade = false }
-- forme : "barres", "cercles" ou "etoiles" ; positionMontants : "droite", "dessous", "dedans" ou absent (automatique :
-- dans les cercles s'ils sont côte à côte, sinon à droite)

P.FICHIER = FICHIER

-- Position effective des montants : « aucune » s'ils sont masqués ; « dedans » seulement pour des cercles côte à côte
-- (choix par défaut dans ce cas) ; sinon le choix enregistré, à défaut « droite »
function P.positionMontants(p)
  if not p.montants then return "aucune" end
  local dedansPossible = p.forme == "cercles" and not p.concentriques
  local pos = p.positionMontants or (dedansPossible and "dedans" or "droite")
  if pos == "dedans" and not dedansPossible then pos = "droite" end
  return pos
end

local function lire() return hs.fs.attributes(FICHIER) and hs.json.read(FICHIER) or {} end   -- absent : pas d'erreur LuaSkin

-- id : identifiant d'organisation du compte
function P.charger(id)
  local f, p = lire(), {}
  for k, v in pairs(((f.comptes or {})[id]) or {}) do p[k] = v end
  for k, v in pairs(DEFAUT) do
    if p[k] == nil then
      if f[k] ~= nil then p[k] = f[k] else p[k] = v end
    end
  end
  return p
end

-- organisation : nom lisible, enregistré avec les préférences pour s'y retrouver dans le fichier
function P.enregistrer(id, p, organisation)
  local f = lire()
  f.comptes = f.comptes or {}
  p.organisation = organisation
  f.comptes[id] = p
  hs.fs.mkdir(os.getenv("HOME") .. "/.config")
  hs.fs.mkdir(DOSSIER)
  hs.json.write(f, FICHIER, true, true)
end

return P

--- === ClaudeBudget ===
---
--- Suivi de la consommation Claude dans la barre des menus (v1.2.x : compte Entreprise Pixid).
--- Relevé via Claude Code (requête de contrôle get_usage, sans appel au modèle).
---
--- Utilisation dans ~/.hammerspoon/init.lua (chargement protégé, voir init.lua) :
---   hs.loadSpoon("ClaudeBudget")
---   spoon.ClaudeBudget:start()            -- ou :start({ absences = { "2026-12-24" } })
--- Rechargement à chaud depuis le Terminal (nécessite require("hs.ipc") en tête de init.lua) :
---   hs -c 'spoon.ClaudeBudget:stop(); spoon.ClaudeBudget = nil; package.loaded.ClaudeBudget = nil; hs.loadSpoon("ClaudeBudget"); spoon.ClaudeBudget:start()'
---
--- Historique :
---   v1    module unique claude_budget.lua (SwiftBar abandonné au profit de Hammerspoon, déjà installé) ;
---   v1.1  préférences : barres ou cercles, concentriques ou non, montants affichés ou non ;
---   v1.2  format Spoon, dépôt dédié (CharlesTHIN/ClaudeBudget.spoon) déclaré comme externe dans chezmoi,
---         code découpé par thème (voir README.md) ; v1.2.1 : journée 8 h 30 → 19 h, règle de couleur unique ;
---         v1.2.3 : option « cercles inversés » (fenêtre courte à l'extérieur).
---   v2    prévue : plusieurs comptes (profils ~/.claude*, identifiés par leur organisation), mode Team
---         (session de 5 h, semaine en temps de travail), un élément de barre des menus par compte, diagnostic.
---
--- Fréquences : relevé toutes les 60 s (≈ 0,7 s de calcul par relevé, soit ≈ 1 % d'un cœur),
--- redessin toutes les 30 s (repères et couleurs dépendent de l'heure).

local obj = {}
obj.__index = obj

obj.name = "ClaudeBudget"
obj.version = "1.2.3"
obj.author = "Charles Thin"
obj.homepage = "https://github.com/CharlesTHIN/ClaudeBudget.spoon"
obj.license = "Usage personnel"

local DOSSIER = hs.spoons.scriptPath()
local function charger(nom) return dofile(DOSSIER .. nom) end

local CLE = "claudeBudget.releve"   -- hs.settings : état mémorisé du compte (mois, base du matin, dernier relevé)

--- ClaudeBudget.config
--- Variable
--- Réglages par défaut ; chaque clé peut être remplacée par l'argument de :start().
obj.config = {
  budgetParDefaut  = 200,     -- dollars, utilisé tant que Claude Code n'a pas renvoyé la limite
  heureDebut       = 8.5,     -- journée de travail (heures décimales : 8.5 = 8 h 30)
  heureFin         = 19,
  feries           = true,    -- exclure les jours fériés français
  lundiPentecote   = true,    -- true = chômé, false = travaillé (journée de solidarité)
  absences         = {},      -- congés, RTT… ex. { "2026-12-24", "2026-12-31" }
  intervalleReleve = 60,      -- secondes entre deux relevés via Claude Code
  delaiReleve      = 30,      -- secondes avant d'abandonner un relevé
  rafraichissement = 30,      -- secondes entre deux mises à jour de l'affichage
  margeVert        = 0.03,    -- vert jusqu'à +3 % au-dessus du rythme attendu
  seuilRougePct    = 0.20,    -- fenêtre longue : rouge au-delà de +20 % du repère ou d'une part normale (le plus grand)
  largeurJauge     = 34,      -- points
  policeChiffres   = { name = "Menlo", size = 9 },
  icones           = { "claude-etoile.png", "pixid-embleme-blanc.svg" },   -- dans le dossier icones/ du Spoon
  lienUtilisation  = "claude://claude.ai/settings/usage",
}

function obj:init()
  return self
end

--- ClaudeBudget:start([config])
--- Method
--- Crée l'élément de la barre des menus et lance les relevés périodiques.
function obj:start(config)
  if self.barre then self:stop() end
  for k, v in pairs(config or {}) do self.config[k] = v end
  local CONF = self.config
  local format = charger("format.lua")
  local calendrier = charger("calendrier.lua")(CONF)
  local fenetres = charger("fenetres.lua")(CONF)
  self.mode = charger("modes/entreprise.lua")(CONF, calendrier, fenetres, format)
  self.releve = charger("releve.lua")(CONF)
  self.dessin = charger("dessin.lua")(CONF)
  self.menu = charger("menu.lua")
  self.preferences = charger("preferences.lua")
  self.prefs = self.preferences.charger()
  local illisibles
  self.icones, illisibles = charger("icones.lua").charger(DOSSIER .. "icones/", CONF.icones)
  if #illisibles > 0 then print("ClaudeBudget : icônes illisibles : " .. table.concat(illisibles, ", ")) end

  self.barre = hs.menubar.new()
  self.barre:setMenu(function() return self:_menu() end)
  self:maj()
  self.timer = hs.timer.doEvery(CONF.rafraichissement, function() self:maj() end)
  self.timerReleve = hs.timer.doEvery(CONF.intervalleReleve, function() self:actualiser() end)
  self:actualiser()
  return self
end

--- ClaudeBudget:stop()
--- Method
--- Supprime l'élément de la barre des menus et arrête minuteurs et relevé en cours.
function obj:stop()
  for _, k in ipairs({ "timer", "timerReleve" }) do
    if self[k] then self[k]:stop(); self[k] = nil end
  end
  if self.tache and self.tache:isRunning() then self.tache:terminate() end
  if self.barre then self.barre:delete(); self.barre = nil end
  return self
end

function obj:_etat()
  return self.mode.etat(hs.settings.get(CLE), os.time(), self.config.intervalleReleve)
end

--- ClaudeBudget:maj()
--- Method
--- Redessine l'élément de la barre des menus.
function obj:maj()
  if not self.barre then return end
  local ok, img = pcall(self.dessin.image, self.mode.fenetres(self:_etat()), self.prefs, self.icones)
  if ok and img then
    self.barre:setIcon(img, false)
    self.barre:setTitle("")
  else
    self.barre:setTitle("Claude ? $")
    print("ClaudeBudget : dessin impossible : " .. tostring(img))
  end
end

--- ClaudeBudget:actualiser()
--- Method
--- Lance un relevé immédiat (ignoré si un relevé est déjà en cours).
function obj:actualiser()
  if self.tache and self.tache:isRunning() then return end
  self.tache = self.releve.lancer(nil, function(reponse, erreur)
    if reponse then
      local v = self.mode.extraire(reponse.rateLimits)
      if v then
        hs.settings.set(CLE, self.mode.memoriser(hs.settings.get(CLE), v.used, v.limite, os.time()))
      else
        erreur = "réponse de Claude Code sans montant de consommation"
      end
    end
    self.erreur = erreur
    self:maj()
  end)
end

function obj:_menu()
  local actions = {
    actualiser = function() self:actualiser() end,
    ouvrir = function() hs.urlevent.openURL(self.config.lienUtilisation) end,
    choisir = function(cle, valeur)
      return function()
        self.prefs[cle] = valeur
        self.preferences.enregistrer(self.prefs)
        self:maj()
      end
    end,
  }
  return self.menu.construire(self.mode.lignesMenu(self:_etat()), actions, self.prefs, self.erreur)
end

return obj

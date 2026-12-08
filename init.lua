--- === ClaudeBudget ===
---
--- Suivi de la consommation Claude dans la barre des menus, un élément par compte (organisation).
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
---   v2    plusieurs comptes : profils ~/.claude et ~/.claude-* détectés et identifiés par leur organisation,
---         un élément de barre des menus par compte, préférences propres à chaque compte ; mode déduit de l'offre
---         (Entreprise : mois et jour ; Team : semaine en temps de travail et session de 5 h) ; relevés décalés ;
---         diagnostic « Vérifier l'installation » ; v2.0.1 : icône Claude facultative (préférence par compte) ;
---         v2.0.2 : pourcentages Team sans espace (« 63% »).
---   v2.1  « Ouvrir Claude › Utilisation » là où tourne le compte : application de bureau, PWA ou onglet de
---         navigateur, trouvés par l'organisation présente dans leur stockage claude.ai (voir surfaces.lua) ;
---         v2.1.1 : « Claude » en tête du menu de chaque élément (l'icône Claude étant facultative).
---   v2.2  début de journée dynamique : première action de l'utilisateur au clavier, à la souris ou au trackpad
---         (à partir de 6 h, avant 19 h), même plus tardive que l'heure habituelle ; celle-ci (8 h 30) ne sert
---         plus que pour les autres jours et avant la première action ;
---         v2.2.1 : application de bureau ouverte : panneau des réglages par-dessus la conversation (menu
---         « Paramètres… »), au lieu de la page pleine.
---   v2.3  option « Logos colorisés » (Claude sur fond orangé, logos d'organisation en couleur) ; préférences
---         rangées en deux groupes : jauges et montants, logos ; parties noires des logos colorisés en blanc
---         quand l'apparence est sombre.
---   v2.4  couleurs selon la barre des menus : palette claire et logos blancs si l'apparence est sombre, palette
---         foncée et logos noirs sinon ; option « Fond sombre » (pastille noire, palette claire) pour les fonds
---         d'écran de luminance moyenne et l'écran inactif atténué par macOS ;
---         v2.4.1 : préférence « Barre des menus sombre / claire » au lieu de l'apparence de macOS (la barre suit
---         aussi le fond d'écran, et la même image s'affiche sur toutes les barres) ; marges de la pastille ;
---         v2.4.2 : décodage JSON protégé, délai de garde ignoré si la commande est déjà terminée ;
---         v2.4.3 : contenu de la v2.4.1 (absent du commit v2.4.2) ;
---         v2.4.4 : montants dans la plus grande police possible (1 point des bords et entre les lignes) ;
---         cercles au contact des bords (rayon 9,75, et 5,75 à l'intérieur).
---   v2.5  préférence « Montants en pourcentage » (Entreprise) : « 12% » au lieu de « 23,4/200 », entiers comme en Team.
---   v2.6  essai : jauges en « étoiles Claude » (deux cadrans côte à côte, secteur coloré dans l'étoile, rayon blanc).
---   v2.7  barres superposées ou côte à côte ; montants à droite, sous les jauges ou dans les cercles côte à côte ;
---         préférences en quatre groupes (jauges, montants, barre des menus, logos) avec sous-options décalées ;
---         Team : « En pourcentage » toujours coché (grisé).
---   v2.8p cercles côte à côte distingués : fenêtre courte en plus petit cercle (essai, abandonné : trop petit) ;
---         v2.8.1p : traits distincts à la place (option, cochée par défaut) : épais (traitEpais) pour la fenêtre
---         longue, fin (traitFin) pour la courte.
---
--- Fréquences : relevé toutes les 60 s par compte, décalés de 60 ÷ n s entre comptes (≈ 0,7 s de calcul par
--- relevé, soit ≈ 1 % d'un cœur par compte) ; redessin toutes les 30 s (repères et couleurs dépendent de l'heure).

local obj = {}
obj.__index = obj

obj.name = "ClaudeBudget"
obj.version = "2.8.1p"
obj.author = "Charles Thin"
obj.homepage = "https://github.com/CharlesTHIN/ClaudeBudget.spoon"
obj.license = "Usage personnel"

local DOSSIER = hs.spoons.scriptPath()
local function charger(nom) return dofile(DOSSIER .. nom) end

local CLE = "claudeBudget.releve"
local CLE_DEBUT = "claudeBudget.debutJour"   -- hs.settings : { jour, heure } de la première action du jour   -- hs.settings : préfixe de l'état mémorisé de chaque compte (CLE.<organisation>)

--- ClaudeBudget.config
--- Variable
--- Réglages par défaut ; chaque clé peut être remplacée par l'argument de :start().
obj.config = {
  budgetParDefaut  = 200,     -- dollars (Entreprise), utilisé tant que Claude Code n'a pas renvoyé la limite
  heureDebut       = 8.5,     -- début habituel (heures décimales : 8.5 = 8 h 30) ; aujourd'hui : première action
  heureFin         = 19,
  heurePlancher    = 6,       -- actions ignorées avant cette heure (nuit) pour fixer le début de la journée
  seuilActivite    = 60,      -- secondes : une action dans ce délai avant une vérification compte comme activité
  feries           = true,    -- exclure les jours fériés français
  lundiPentecote   = true,    -- true = chômé, false = travaillé (journée de solidarité)
  absences         = {},      -- congés, RTT… ex. { "2026-12-24", "2026-12-31" }
  intervalleReleve = 60,      -- secondes entre deux relevés d'un même compte
  delaiReleve      = 30,      -- secondes avant d'abandonner un relevé
  rafraichissement = 30,      -- secondes entre deux mises à jour de l'affichage
  margeVert        = 0.03,    -- vert jusqu'à +3 % au-dessus du rythme attendu
  seuilRougePct    = 0.20,    -- rouge au-delà de +20 % du repère ou d'une part normale (le plus grand)
  largeurJauge     = 34,      -- points
  policeChiffres   = { name = "Menlo" },          -- taille calculée (dessin.lua) ; proportions supposées de Menlo
  margeChiffres    = 1,                           -- points : au-dessus, entre et sous les deux lignes de montants
  traitEpais       = 3.5,                         -- points : cercle de la fenêtre longue (côte à côte, traits distincts)
  traitFin         = 1.5,                         -- points : cercle de la fenêtre courte (idem)
  claude           = "$HOME/.local/bin/claude",   -- Claude Code (développé par le shell de connexion)
  iconeClaude      = "claude-etoile.png",         -- dans le dossier icones/ du Spoon
  couleurClaude    = { hex = "#D97757" },         -- fond orangé du logo Claude colorisé
  -- Organisations reconnues (motif cherché dans le nom renvoyé par Claude Code, en minuscules).
  -- lienUtilisation (facultatif) : lien imposé pour « Ouvrir Claude › Utilisation », à la place de la recherche
  -- automatique de la surface (application, PWA, onglet).
  organisations    = {
    { motif = "pixid",  nom = "Pixid",  icone = "pixid-embleme-blanc.svg", iconeCouleur = "pixid-embleme.svg" },
    { motif = "akvize", nom = "Akvize", icone = "akvize-a-blanc.svg",      iconeCouleur = "akvize-a-orange.svg" },
  },
  lienUtilisationParDefaut = "https://claude.ai/settings/usage",   -- aucune surface trouvée : navigateur par défaut
}

function obj:init()
  return self
end

--- ClaudeBudget:start([config])
--- Method
--- Recherche les comptes, puis crée un élément de barre des menus par compte et lance les relevés.
function obj:start(config)
  if self.comptes or self.barreAttente then self:stop() end
  for k, v in pairs(config or {}) do self.config[k] = v end
  local CONF = self.config
  self.format = charger("format.lua")
  self.calendrier = charger("calendrier.lua")(CONF)
  local fenetres = charger("fenetres.lua")(CONF)
  self.modes = {
    entreprise = charger("modes/entreprise.lua")(CONF, self.calendrier, fenetres, self.format),
    team       = charger("modes/team.lua")(CONF, self.calendrier, fenetres, self.format),
  }
  self.releve = charger("releve.lua")(CONF)
  self.detection = charger("comptes.lua")(CONF, self.releve)
  self.surfaces = charger("surfaces.lua")(CONF)
  self.dessin = charger("dessin.lua")(CONF)
  self.menu = charger("menu.lua")
  self.preferences = charger("preferences.lua")
  self.diagnostic = charger("diagnostic.lua")
  self.chargeurIcones = charger("icones.lua")
  self.cacheIcones, self.illisibles = {}, {}
  self.comptes = {}
  local d = hs.settings.get(CLE_DEBUT)
  if type(d) == "table" and d.jour == os.date("%Y-%m-%d") then self.calendrier.fixerDebut(d.jour, d.heure) end
  self:_observerActivite()

  -- Élément provisoire pendant la recherche des comptes (remplacé ensuite, ou gardé si aucun compte)
  self.barreAttente = hs.menubar.new()
  self.barreAttente:setTitle("Claude …")
  self.texteAttente = "Recherche des comptes Claude Code…"
  self.barreAttente:setMenu(function() return self.menu.sansCompte(self.texteAttente, function() self:verifier() end) end)

  local generation = self.generation
  self.detection.detecter(function(comptes, profils)
    if generation ~= self.generation then return end   -- arrêté ou relancé entre-temps
    self:_demarrerComptes(comptes, profils)
  end)
  self.timer = hs.timer.doEvery(CONF.rafraichissement, function() self:maj() end)
  return self
end

--- ClaudeBudget:stop()
--- Method
--- Supprime les éléments de la barre des menus et arrête minuteurs et relevés en cours.
function obj:stop()
  self.generation = (self.generation or 0) + 1
  if self.timer then self.timer:stop(); self.timer = nil end
  for _, c in ipairs(self.comptes or {}) do
    for _, k in ipairs({ "timerDepart", "timerReleve" }) do
      if c[k] then c[k]:stop(); c[k] = nil end
    end
    if c.tache and c.tache:isRunning() then c.tache:terminate() end
    if c.barre then c.barre:delete(); c.barre = nil end
  end
  self.comptes = nil
  if self.barreAttente then self.barreAttente:delete(); self.barreAttente = nil end
  return self
end

-- Images des icônes (mises en cache : la conversion est coûteuse). specs : { fichier, mode, couleur, repli },
-- repli : spécification utilisée si le fichier est illisible (logo colorisé absent → silhouette blanche)
function obj:_icones(specs)
  local l = {}
  for _, sp in ipairs(specs) do
    while sp do
      local cle = sp.fichier .. ":" .. (sp.mode or "silhouette") .. (sp.noirEnBlanc and ":blanc" or "") .. (sp.noir and ":noir" or "")
      if self.cacheIcones[cle] == nil then
        local images, illisibles = self.chargeurIcones.charger(DOSSIER .. "icones/", { sp })
        self.cacheIcones[cle] = images[1] or false
        for _, x in ipairs(illisibles) do self.illisibles[#self.illisibles + 1] = x end
      end
      if self.cacheIcones[cle] then l[#l + 1] = self.cacheIcones[cle]; break end
      sp = sp.repli
    end
  end
  return l
end

-- Mode d'un compte : Entreprise (budget en dollars) ou Team (limites de 5 h et de 7 jours, aussi Pro et Max)
function obj:_choisirMode(typeAbonnement, rl)
  if typeAbonnement == "enterprise" then return "entreprise" end
  if typeAbonnement == nil and rl and rl.spend and rl.spend.limit then return "entreprise" end
  return "team"
end

-- v1.x : état unique sous la clé CLE, celui du compte Entreprise ; repris par le premier compte Entreprise
function obj:_migrer(c)
  local ancien = hs.settings.get(CLE)
  if type(ancien) == "table" and c.nomMode == "entreprise" and not hs.settings.get(c.cle) then
    ancien.mode = "entreprise"
    hs.settings.set(c.cle, ancien)
    hs.settings.clear(CLE)
  end
end

function obj:_demarrerComptes(comptes, profils)
  local CONF = self.config
  self.profils = profils
  if #comptes == 0 then
    self.barreAttente:setTitle("Claude ?")
    self.texteAttente = "Aucun compte Claude Code connecté trouvé"
    print("ClaudeBudget : aucun compte Claude Code connecté (menu › Vérifier l'installation)")
    return
  end
  self.barreAttente:delete(); self.barreAttente = nil
  self.comptes = comptes
  local n = #comptes
  -- macOS place chaque nouvel élément à gauche des précédents : création à rebours, premier compte à gauche
  for i = n, 1, -1 do
    local c = comptes[i]
    c.cle = CLE .. "." .. c.id
    c.nomMode = self:_choisirMode(c.typeAbonnement, nil)
    self:_migrer(c)
    c.prefs = self.preferences.charger(c.id)
    c.barre = hs.menubar.new()
    c.barre:setMenu(function() return self:_menu(c) end)
    self:maj(c)
  end
  -- Relevés décalés : un compte toutes les intervalleReleve ÷ n secondes, à tour de rôle
  for i, c in ipairs(comptes) do
    c.timerDepart = hs.timer.doAfter((i - 1) * CONF.intervalleReleve / n, function()
      c.timerDepart = nil
      self:actualiser(c)
      c.timerReleve = hs.timer.doEvery(CONF.intervalleReleve, function() self:actualiser(c) end)
    end)
  end
end

function obj:_etat(c)
  local s = hs.settings.get(c.cle)
  if type(s) ~= "table" or (s.mode and s.mode ~= c.nomMode) then s = nil end
  return self.modes[c.nomMode].etat(s, os.time(), self.config.intervalleReleve)
end

--- ClaudeBudget:maj([compte])
--- Method
--- Redessine l'élément d'un compte, ou de tous les comptes.
-- Début de la journée : première action de l'utilisateur observée aujourd'hui (entre heurePlancher et heureFin)
function obj:_observerActivite()
  local CONF = self.config
  local jour = os.date("%Y-%m-%d")
  local d = hs.settings.get(CLE_DEBUT)
  if type(d) == "table" and d.jour == jour then return end
  local inactif = hs.host.idleTime()
  if not inactif or inactif > CONF.seuilActivite then return end
  local t = os.date("*t", os.time() - math.floor(inactif))
  local heure = t.hour + t.min / 60
  if os.date("%Y-%m-%d", os.time() - math.floor(inactif)) ~= jour
     or heure < CONF.heurePlancher or heure >= CONF.heureFin then return end
  hs.settings.set(CLE_DEBUT, { jour = jour, heure = heure })
  self.calendrier.fixerDebut(jour, heure)
end

function obj:maj(c)
  if not c then
    self:_observerActivite()
    for _, x in ipairs(self.comptes or {}) do self:maj(x) end
    return
  end
  if not c.barre then return end
  -- Icônes : Claude (facultative, préférence « Afficher l'icône Claude »), puis celle de l'organisation
  local noms = {}
  local couleur = c.prefs.logosCouleur
  -- Barre sombre : préférence « Barre des menus » (sombre par défaut), ou pastille « Fond sombre » ; décide de la
  -- palette et des logos. L'apparence de macOS n'est pas un indice fiable : sous macOS 26, la barre suit aussi le
  -- fond d'écran, et la même image s'affiche sur les barres de tous les écrans.
  local sombre = c.prefs.fondSombre or c.prefs.barre ~= "claire"
  if c.prefs.iconeClaude then
    noms[#noms + 1] = couleur and { fichier = self.config.iconeClaude, mode = "tuile", couleur = self.config.couleurClaude }
                              or { fichier = self.config.iconeClaude, noir = not sombre }
  end
  if c.icone then
    -- Logo colorisé : parties noires en blanc quand l'apparence est sombre (barre des menus sombre), sinon noires ;
    -- suivi automatique du changement d'apparence (clé de cache différente, redessin toutes les 30 s)
    noms[#noms + 1] = (couleur and c.iconeCouleur)
      and { fichier = c.iconeCouleur, mode = "original", noirEnBlanc = sombre, repli = { fichier = c.icone, noir = not sombre } }
      or { fichier = c.icone, noir = not sombre }
  end
  local icones = self:_icones(noms)
  local etoile = self:_icones({ { fichier = self.config.iconeClaude } })[1]   -- masque des jauges « étoiles »
  local ok, img = pcall(self.dessin.image, self.modes[c.nomMode].fenetres(self:_etat(c)), c.prefs, icones, sombre, etoile,
    self.preferences.positionMontants(c.prefs))
  if ok and img then
    c.barre:setIcon(img, false)
    c.barre:setTitle("")
  else
    c.barre:setTitle(c.nom .. " ?")
    print("ClaudeBudget : dessin impossible (" .. c.nom .. ") : " .. tostring(img))
  end
end

--- ClaudeBudget:actualiser([compte])
--- Method
--- Lance un relevé immédiat d'un compte, ou de tous (ignoré pour un compte dont un relevé est en cours).
function obj:actualiser(c)
  if not c then
    for _, x in ipairs(self.comptes or {}) do self:actualiser(x) end
    return
  end
  if c.tache and c.tache:isRunning() then return end
  c.tache = self.releve.lancer(c.dossierConfig, function(reponse, erreur)
    if reponse then
      c.nomMode = self:_choisirMode(reponse.typeAbonnement or c.typeAbonnement, reponse.rateLimits)
      local mode = self.modes[c.nomMode]
      local v = mode.extraire(reponse.rateLimits)
      if v then
        local s = hs.settings.get(c.cle)
        if type(s) ~= "table" or (s.mode and s.mode ~= c.nomMode) then s = nil end
        s = mode.memoriser(s, v, os.time())
        s.mode = c.nomMode
        hs.settings.set(c.cle, s)
        c.dernierReleve = s.ts
      else
        erreur = "réponse de Claude Code sans valeur de consommation"
      end
    end
    c.erreur = erreur
    self:maj(c)
  end)
end

-- Surface où ouvrir la page Utilisation d'un compte (nil : aucune trouvée)
function obj:_surface(c)
  local ids = {}
  for _, x in ipairs(self.comptes or {}) do ids[#ids + 1] = x.id end
  local ok, inventaire = pcall(self.surfaces.inventaire, ids)
  if not ok then print("ClaudeBudget : inventaire des surfaces impossible : " .. tostring(inventaire)); return nil end
  return self.surfaces.choisir(inventaire, c.id)
end

--- ClaudeBudget:ouvrirUtilisation(compte)
--- Method
--- Ouvre la page Utilisation du compte : lien imposé s'il est configuré, sinon là où tourne le compte.
function obj:ouvrirUtilisation(c)
  if c.lienForce then return hs.urlevent.openURL(c.lienForce) end
  local s = self:_surface(c)
  print("ClaudeBudget : Utilisation " .. c.nom .. " → " .. self.surfaces.libelle(s))
  self.surfaces.ouvrir(s, self.config.lienUtilisationParDefaut)
end

function obj:_menu(c)
  local mode = self.modes[c.nomMode]
  local actions = {
    actualiser = function() self:actualiser(c) end,
    ouvrir = function() self:ouvrirUtilisation(c) end,
    choisir = function(cle, valeur)
      return function()
        c.prefs[cle] = valeur
        self.preferences.enregistrer(c.id, c.prefs, c.organisation)
        self:maj(c)
      end
    end,
    verifier = function() self:verifier() end,
  }
  -- Première ligne : « Claude » d'abord, pour que l'élément reste identifiable sans l'icône Claude
  local lignes = { { "Claude · " .. c.organisation .. " · " .. mode.LIBELLE } }
  for _, l in ipairs(mode.lignesMenu(self:_etat(c))) do lignes[#lignes + 1] = l end
  local d = hs.settings.get(CLE_DEBUT)
  if type(d) == "table" and d.jour == os.date("%Y-%m-%d") then
    lignes[#lignes + 1] = { string.format("Journée commencée à %02d:%02d", math.floor(d.heure), math.floor(d.heure % 1 * 60 + 0.5)) }
  end
  return self.menu.construire(lignes, actions, c.prefs, c.erreur, mode.NOMS, self.preferences.positionMontants(c.prefs))
end

--- ClaudeBudget:verifier()
--- Method
--- Diagnostic de l'installation : nouvelle recherche des profils, version de Claude Code, rapport copiable.
function obj:verifier()
  local CONF = self.config
  local HOME = os.getenv("HOME")
  local chemin = CONF.claude:gsub("%$HOME", HOME)
  self.detection.detecter(function(_, profils)
    self.releve.executer(nil, "--version", function(code, sortie)
      local cli
      for _, p in ipairs({ "/opt/homebrew/bin/hs", "/usr/local/bin/hs" }) do
        if hs.fs.attributes(p) then cli = p; break end
      end
      local comptes = {}
      for _, c in ipairs(self.comptes or {}) do
        local s = hs.settings.get(c.cle)
        comptes[#comptes + 1] = { nom = c.nom, mode = self.modes[c.nomMode].LIBELLE, erreur = c.erreur,
          releve = type(s) == "table" and s.ts or nil,
          ouverture = c.lienForce and ("lien imposé : " .. c.lienForce) or self.surfaces.libelle(self:_surface(c)) }
      end
      local texte = self.diagnostic.rapport({
        versionSpoon = obj.version, versionHammerspoon = hs.processInfo.version,
        ipc = package.loaded["hs.ipc"] ~= nil, cli = cli,
        claude = { chemin = chemin, present = hs.fs.attributes(chemin) ~= nil,
                   version = (code == 0 and #sortie > 0) and (sortie:gsub("%s+$", "")) or nil },
        profils = profils, comptes = comptes, illisibles = self.illisibles,
        fichierPreferences = self.preferences.FICHIER,
        preferencesPresentes = hs.fs.attributes(self.preferences.FICHIER) ~= nil,
        maintenant = os.time(), format = self.format,
      })
      print("ClaudeBudget : vérification de l'installation\n" .. texte)
      local bouton = hs.dialog.blockAlert("ClaudeBudget : vérification de l'installation", texte, "OK", "Copier")
      if bouton == "Copier" then hs.pasteboard.setContents(texte) end
    end)
  end)
end

return obj

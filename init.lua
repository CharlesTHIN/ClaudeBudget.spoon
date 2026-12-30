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
---   v2.7.1 montants à droite sur deux lignes : fenêtre courte en haut, longue en bas.
---   v2.7.2 relevé en échec : profil Claude Code déconnecté signalé comme tel, message d'erreur de Claude Code affiché.
---   v2.7.3 profil déconnecté : compte gardé dans la barre des menus (gris), entrée « Reconnecter… » guidée (page de
---         connexion ouverte dans la surface du compte, code éventuel demandé, compte obtenu vérifié).
---   v2.7.4 reconnexion : adresse complète reçue de Claude Code par BROWSER (ouvrir-connexion.sh), l'adresse
---         affichée étant une forme courte entourée de codes de terminal (lien invalide en v2.7.3).
---   v2.7.5 pause déjeuner (pause, 12 h à 13 h) : sans consommation prévue, retirée du temps de travail ; les
---         repères (jour, mois, semaine, session de 5 h) n'avancent pas pendant la pause.
---   v2.7.6 menu Entreprise : « Jours ouvrés restants : n / N » (N : jours ouvrés du mois).
---   v2.7.7 relevés suspendus pendant la veille (écrans éteints, réveils de maintenance nocturnes) : un relevé
---         interrompu par le retour en veille pendant un renouvellement de jeton avait déconnecté le profil Akvize.
---   v2.7.8 absences saisies dans le menu Entreprise (journée ou demi-journée, mois en cours et suivant), gardées
---         dans ~/.config/claude-budget/absences.json ; calendrier pondéré (jours restants « 13,5 / 20,5 », part du
---         jour, repères du mois et de la semaine Team).
---   v2.7.9 absences saisies dans une fenêtre calendrier (absences.lua) qui reste ouverte : pinceau journée ou
---         demi-journée, clic ou cliquer-glisser, même geste pour effacer, navigation entre les mois.
---   v2.7.10 fenêtre des absences : fond gris, bordure et ombre ; glisser = plage de jours consécutifs (réduite en
---         revenant en arrière) ; pointillés au survol et sur la plage, panneau « interdit » rouge quand le geste efface.
---   v2.7.11 absences : clic = cycle ½ journée → journée → présent (aperçu de l'état suivant), cliquer-glisser =
---         journées complètes ; boutons de pinceau supprimés.
---         Panneau d'effacement à barre inversée (distincte de la diagonale de la demi-journée), détouré de blanc.
---   v2.7.12 absences : un cliquer-glisser parti d'un jour absent toute la journée efface la plage.
---   v2.7.13 fenêtre des absences ouverte sous l'élément du compte dans la barre des menus.
---   v2.7.14 fenêtre des absences active dès son ouverture (Hammerspoon activé, focus sur la fenêtre).
---   v2.7.15 application de bureau : rubrique « Utilisation » choisie dans les Paramètres (ouverts sur la dernière
---         rubrique vue depuis la version 19.28495.1), par l'accessibilité (AXEnhancedUserInterface) ; à défaut, lien
---         direct claude://…/settings/usage.
---   v2.7.16 absences.json et preferences.json lus seulement s'ils existent (plus d'erreur LuaSkin sur un ordi neuf).
---   v2.7.17 profil déconnecté d'organisation inconnue (aucun compte affiché) : « Reconnecter le profil … » dans
---         l'élément provisoire « Claude ? », compte choisi accepté puis Spoon relancé.
---   v2.7.18 préférence « Couleurs en dégradé » (Entreprise) : couleur continue vert → orange → rouge (couleurs.lua,
---         OKLCH), accélérant à l'approche de chaque seuil ; prochain seuil indiqué dans le menu (« orange à 36 % »).
---   v2.7.19 mode Team aligné sur le mode Entreprise : « Couleurs en dégradé » et prochain seuil, « Absences… »,
---         jours ouvrés restants de la semaine ; libellé « Jours ouvrés restants ce mois-ci / cette semaine ».
---   v2.7.20 Entreprise : prochain seuil au format des montants, « orange à 144,60 $ (72,3 %) ».
---   v2.7.21 relevé d'un autre jour daté dans le menu (« Relevé du jeu. 24/12 à 16:54 »).
---   v2.7.22 précaution contre un relevé qui ignorerait SIGTERM : arrêt forcé après 2 s, et relance si un
---         relevé dure plus que le délai de garde + 10 s ; année dans la date d'un relevé ancien.
---   v2.7.23 fenêtres non bloquantes (dialogue.lua) pour la reconnexion et la vérification : une fenêtre modale oubliée
---         empêchait probablement les relevés d'aboutir ; la fenêtre d'attente de la reconnexion se ferme seule.
---   v2.7.24 Entreprise : dépenses bloquées (limite atteinte) signalées par une notification, « stop » dans la barre et
---         une ligne rouge ; dernières valeurs valables gardées au lieu d'un cumul à 0 $ (« -1497% »).
---   v2.7.25 dépenses bloquées : jauge et ligne du mois gardent la couleur du budget individuel (distinct de la limite
---         de l'organisation).
---   v2.7.26 prochain seuil en fin de jour ou de mois : « rouge » quand l'orange serait sauté, rien quand il dépasse la
---         limite.
---
--- Fréquences : relevé toutes les 60 s par compte, décalés de 60 ÷ n s entre comptes (≈ 0,7 s de calcul par
--- relevé, soit ≈ 1 % d'un cœur par compte) ; redessin toutes les 30 s (repères et couleurs dépendent de l'heure).

local obj = {}
obj.__index = obj

obj.name = "ClaudeBudget"
obj.version = "2.7.26"
obj.author = "Charles Thin"
obj.homepage = "https://github.com/CharlesTHIN/ClaudeBudget.spoon"
obj.license = "Usage personnel"

local DOSSIER = hs.spoons.scriptPath()
local function charger(nom) return dofile(DOSSIER .. nom) end

local CLE = "claudeBudget.releve"
local FICHIER_ABSENCES = os.getenv("HOME") .. "/.config/claude-budget/absences.json"   -- { ["AAAA-MM-JJ"] = 1 ou 0.5 }
local CLE_DEBUT = "claudeBudget.debutJour"   -- hs.settings : { jour, heure } de la première action du jour   -- hs.settings : préfixe de l'état mémorisé de chaque compte (CLE.<organisation>)

--- ClaudeBudget.config
--- Variable
--- Réglages par défaut ; chaque clé peut être remplacée par l'argument de :start().
obj.config = {
  budgetParDefaut  = 200,     -- dollars (Entreprise), utilisé tant que Claude Code n'a pas renvoyé la limite
  heureDebut       = 8.5,     -- début habituel (heures décimales : 8.5 = 8 h 30) ; aujourd'hui : première action
  heureFin         = 19,
  pause            = { 12, 13 },   -- pause déjeuner (heures décimales), sans consommation prévue ; nil = aucune
  heurePlancher    = 6,       -- actions ignorées avant cette heure (nuit) pour fixer le début de la journée
  seuilActivite    = 60,      -- secondes : une action dans ce délai avant une vérification compte comme activité
  feries           = true,    -- exclure les jours fériés français
  lundiPentecote   = true,    -- true = chômé, false = travaillé (journée de solidarité)
  absences         = {},      -- congés, RTT… ex. { "2026-12-24", "2026-12-31" }
  intervalleReleve = 60,      -- secondes entre deux relevés d'un même compte
  delaiReleve      = 30,      -- secondes avant d'abandonner un relevé
  rafraichissement = 30,      -- secondes entre deux mises à jour de l'affichage
  margeVert        = 0.03,    -- vert jusqu'à +3 % au-dessus du rythme attendu
  debutDegrade     = 0.7,     -- « Couleurs en dégradé » : vert pur jusqu'à 70 % de la limite verte
  courbeDegrade    = 1.6,     -- « Couleurs en dégradé » : exposant de chaque tronçon (accélère vers la couleur suivante)
  seuilRougePct    = 0.20,    -- rouge au-delà de +20 % du repère ou d'une part normale (le plus grand)
  largeurJauge     = 34,      -- points
  policeChiffres   = { name = "Menlo" },          -- taille calculée (dessin.lua) ; proportions supposées de Menlo
  margeChiffres    = 1,                           -- points : au-dessus, entre et sous les deux lignes de montants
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
  self.couleurs = charger("couleurs.lua")
  self.dessin = charger("dessin.lua")(CONF, self.couleurs)
  self.menu = charger("menu.lua")
  self.menu.couleurs = self.couleurs
  self.preferences = charger("preferences.lua")
  self.diagnostic = charger("diagnostic.lua")
  self.chargeurIcones = charger("icones.lua")
  self.cacheIcones, self.illisibles = {}, {}
  self.comptes = {}
  local d = hs.settings.get(CLE_DEBUT)
  if type(d) == "table" and d.jour == os.date("%Y-%m-%d") then self.calendrier.fixerDebut(d.jour, d.heure) end
  self:_observerActivite()
  -- Fichier lu seulement s'il existe : hs.json.read journalise une erreur LuaSkin pour un fichier absent
  local abs = hs.fs.attributes(FICHIER_ABSENCES) and hs.json.read(FICHIER_ABSENCES) or nil
  self.absences = type(abs) == "table" and abs or {}
  self.calendrier.fixerAbsences(self.absences)
  self.saisieAbsences = charger("absences.lua")(self.calendrier, self.format)
  self.dialogue = charger("dialogue.lua")()

  -- Élément provisoire pendant la recherche des comptes (remplacé ensuite, ou gardé si aucun compte)
  self.barreAttente = hs.menubar.new()
  self.barreAttente:setTitle("Claude …")
  self.texteAttente = "Recherche des comptes Claude Code…"
  self.barreAttente:setMenu(function()
    return self.menu.sansCompte(self.texteAttente, function() self:verifier() end, self:_reconnexionsInconnues())
  end)

  local generation = self.generation
  self.detection.detecter(function(comptes, profils)
    if generation ~= self.generation then return end   -- arrêté ou relancé entre-temps
    self:_demarrerComptes(comptes, profils)
  end)
  self.timer = hs.timer.doEvery(CONF.rafraichissement, function() self:maj() end)
  -- Relevés suspendus pendant la veille : pendant les réveils de maintenance nocturnes (« DarkWake », 2 s sur
  -- batterie, écrans éteints, sans notification de réveil), un relevé peut faire renouveler son jeton par Claude
  -- Code puis être figé par le retour en veille avant l'enregistrement du nouveau jeton : session perdue (profil
  -- Akvize déconnecté le 09/12/2026 à 05:42 ainsi). Reprise au vrai réveil, écrans rallumés.
  self.enVeille = false
  local ev = hs.caffeinate.watcher
  self.veille = ev.new(function(e)
    if e == ev.systemWillSleep or e == ev.screensDidSleep then
      self.enVeille = true
    elseif e == ev.screensDidWake or e == ev.systemDidWake then
      if self.enVeille then
        self.enVeille = false
        if self.reprise then self.reprise:stop() end
        self.reprise = hs.timer.doAfter(10, function() self.reprise = nil; self:actualiser() end)   -- réseau rétabli
      end
    end
  end):start()
  return self
end

--- ClaudeBudget:stop()
--- Method
--- Supprime les éléments de la barre des menus et arrête minuteurs et relevés en cours.
function obj:stop()
  self.generation = (self.generation or 0) + 1
  if self.timer then self.timer:stop(); self.timer = nil end
  if self.veille then self.veille:stop(); self.veille = nil end
  if self.saisieAbsences then self.saisieAbsences.fermer() end
  if self.dialogue then self.dialogue.fermer() end
  if self.reprise then self.reprise:stop(); self.reprise = nil end
  for _, c in ipairs(self.comptes or {}) do
    for _, k in ipairs({ "timerDepart", "timerReleve", "delaiConnexion" }) do
      if c[k] then c[k]:stop(); c[k] = nil end
    end
    self.releve.arreter(c.tache)
    if c.connexion and c.connexion:isRunning() then c.connexion:terminate() end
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

-- Profils déconnectés dont l'organisation est inconnue (jamais vue connectée par cette version du Spoon, et
-- dossier sans suffixe reconnaissable, comme ~/.claude) : entrée « Reconnecter » de l'élément provisoire. La
-- reconnexion accepte alors le compte choisi, puis relance le Spoon pour l'afficher.
function obj:_reconnexionsInconnues()
  local l = {}
  for _, p in ipairs(self.profils or {}) do
    if p.erreur and not p.idOrganisation then
      local c = { inconnu = true, nom = "Claude Code", organisation = "souhaité", dossier = p.dossier,
                  dossierConfig = p.dossierConfig }
      l[#l + 1] = { "Reconnecter le profil " .. p.dossier:gsub("^" .. os.getenv("HOME"), "~") .. "…",
                    function() self:reconnecter(c) end }
    end
  end
  return l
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
    if c.deconnecte then
      c.erreur = self.releve.DECONNECTE
      local s = hs.settings.get(c.cle)   -- mode du dernier relevé, faute d'offre connue
      if not c.typeAbonnement and type(s) == "table" and s.mode == "entreprise" then c.typeAbonnement = "enterprise" end
    end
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

-- Notification macOS au passage de « dépenses possibles » à « bloquées », et inversement (une seule fois : l'état est
-- mémorisé avec le relevé, donc un rechargement ne la répète pas)
function obj:_notifierBlocage(c, avant, apres)
  if (avant ~= nil) == (apres ~= nil) then return end
  hs.notify.new({
    title = "Claude · " .. c.nom,
    informativeText = apres and ("Dépenses bloquées : " .. apres.texte .. ".") or "Dépenses de nouveau possibles.",
    withdrawAfter = 0,
  }):send()
end

--- ClaudeBudget:actualiser([compte])
--- Method
--- Lance un relevé immédiat d'un compte, ou de tous (ignoré pour un compte dont un relevé est en cours).
function obj:actualiser(c)
  if not c then
    for _, x in ipairs(self.comptes or {}) do self:actualiser(x) end
    return
  end
  if c.tache and c.tache:isRunning() then
    -- Relevé en cours depuis plus que le délai de garde (+ 10 s) : figé, arrêté de force, puis relance
    if os.time() - (c.tacheDebut or 0) <= self.config.delaiReleve + 10 then return end
    self.releve.arreter(c.tache)
    c.tache = nil
  end
  if self.enVeille then return end   -- veille ou réveil de maintenance : voir start()
  c.tacheDebut = os.time()
  c.tache = self.releve.lancer(c.dossierConfig, function(reponse, erreur)
    c.deconnecte = (erreur == self.releve.DECONNECTE)
    if reponse then
      c.nomMode = self:_choisirMode(reponse.typeAbonnement or c.typeAbonnement, reponse.rateLimits)
      local mode = self.modes[c.nomMode]
      local v = mode.extraire(reponse.rateLimits)
      if v then
        local s = hs.settings.get(c.cle)
        if type(s) ~= "table" or (s.mode and s.mode ~= c.nomMode) then s = nil end
        local avant = s and s.blocage
        s = mode.memoriser(s, v, os.time())
        s.mode = c.nomMode
        self:_notifierBlocage(c, avant, s.blocage)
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
    reconnecter = c.deconnecte and function() self:reconnecter(c) end or nil,
  }
  -- Première ligne : « Claude » d'abord, pour que l'élément reste identifiable sans l'icône Claude
  local lignes = { { "Claude · " .. c.organisation .. " · " .. mode.LIBELLE } }
  for _, l in ipairs(mode.lignesMenu(self:_etat(c), c.prefs)) do lignes[#lignes + 1] = l end
  local d = hs.settings.get(CLE_DEBUT)
  if type(d) == "table" and d.jour == os.date("%Y-%m-%d") then
    lignes[#lignes + 1] = { string.format("Journée commencée à %02d:%02d", math.floor(d.heure), math.floor(d.heure % 1 * 60 + 0.5)) }
  end
  return self.menu.construire(lignes, actions, c.prefs, c.erreur, mode.NOMS, self.preferences.positionMontants(c.prefs),
    self:_menuAbsences(c))
end

-- Absences de plusieurs jours (0, 0.5 ou 1) : enregistrées dans absences.json, puis calendrier et affichage mis à jour
function obj:_fixerAbsences(dates, valeur)
  for _, date in ipairs(dates) do self.absences[date] = valeur > 0 and valeur or nil end
  hs.fs.mkdir(os.getenv("HOME") .. "/.config")
  hs.fs.mkdir(os.getenv("HOME") .. "/.config/claude-budget")
  hs.json.write(self.absences, FICHIER_ABSENCES, true, true)
  self.calendrier.fixerAbsences(self.absences)
  self:maj()
end

-- Entrée « Absences… » du menu (tous les modes) : total du mois, ouvre la fenêtre de saisie (absences.lua)
function obj:_menuAbsences(c)
  local cal, n, total = self.calendrier, os.date("*t"), 0
  for _, d in ipairs(cal.joursOuvrables(n.year, n.month)) do total = total + cal.absence(n.year, n.month, d) end
  return { title = "Absences… (" .. self.format.jours(total) .. " j ce mois-ci)",
           fn = function()
             local ok, ancre = pcall(function() return c.barre:frame() end)   -- fenêtre sous l'élément du compte
             self.saisieAbsences.ouvrir(function(dates, v) self:_fixerAbsences(dates, v) end, ok and ancre or nil)
           end }
end

--- ClaudeBudget:reconnecter(compte)
--- Method
--- Reconnexion guidée d'un profil Claude Code déconnecté : explications, « claude auth login » lancé en arrière-plan,
--- page de connexion ouverte dans la surface du compte (profil Chrome de la PWA, sinon navigateur par défaut), champ
--- pour le code de connexion si la page en affiche un, puis vérification de l'organisation obtenue. Fenêtres non
--- bloquantes (dialogue.lua) ; celle d'attente se ferme seule à la fin de la connexion.
function obj:reconnecter(c)
  if c.connexion and c.connexion:isRunning() then return self:_codeConnexion(c) end   -- fenêtre d'attente rappelée
  local s = not c.inconnu and self:_surface(c) or nil
  local navigateur = (s and s.navigateur and s.profil) and s or nil   -- surface de navigateur (PWA ou onglet)
  local ou = navigateur and (navigateur.navigateur .. ", " .. navigateur.profil) or "le navigateur par défaut"
  local compte = c.organisation .. (c.email and (", " .. c.email) or "")
  self.dialogue.ouvrir({ ancre = self:_ancre(c), boutons = { "Annuler", "Continuer" },
    titre = c.inconnu and "Reconnecter le profil Claude Code" or ("Reconnecter Claude Code au compte " .. c.nom),
    texte = "La page de connexion claude.ai va s'ouvrir (" .. ou .. ").\n\n"
    .. (c.inconnu and "1. Se connecter au compte claude.ai voulu pour ce profil.\n"
                   or ("1. Se connecter au compte " .. compte .. ", et à aucun autre.\n"))
    .. "2. Autoriser Claude Code.\n"
    .. "3. Si la page affiche un code, le coller dans la fenêtre qui s'ouvrira ici.\n\n"
    .. "Profil Claude Code : " .. c.dossier,
    action = function(b) if b == "Continuer" then self:_lancerConnexion(c, navigateur) end end })
end

-- Cadre de l'élément du compte dans la barre des menus (nil s'il n'en a pas)
function obj:_ancre(c)
  local ok, a = pcall(function() return c.barre:frame() end)
  return ok and a or nil
end

function obj:_lancerConnexion(c, navigateur)
  if c.connexion and c.connexion:isRunning() then return end
  c.abandon = nil
  -- Page de connexion : Claude Code passe l'adresse complète (retour automatique vers Claude Code) à BROWSER, ici
  -- ouvrir-connexion.sh, qui l'ouvre dans le profil de navigateur du compte. L'adresse affichée par Claude Code est
  -- une forme courte entourée de codes de lien de terminal (OSC 8) : seulement en secours, nettoyée, si le script n'a
  -- pas été appelé dans les 3 s.
  local tampon, vue = "", false
  local temoin = os.tmpname()
  os.remove(temoin)
  local function q(v) return string.format("%q", v) end
  local env = "BROWSER=" .. q(DOSSIER .. "ouvrir-connexion.sh") .. " CB_TEMOIN=" .. q(temoin)
    .. (navigateur and (" CB_NAVIGATEUR=" .. q(navigateur.navigateur) .. " CB_PROFIL=" .. q(navigateur.profil)) or "")
  local args = "auth login --claudeai" .. (c.email and (" --email " .. q(c.email)) or "")
  c.connexion = hs.task.new("/bin/zsh",
    function(code, out, err) hs.timer.doAfter(0, function() self:_finConnexion(c, tampon .. (out or "") .. (err or "")) end) end,
    function(_, out, err)
      tampon = tampon .. (out or "") .. (err or "")
      if not vue and tampon:find("https://", 1, true) then
        vue = true
        hs.timer.doAfter(3, function()
          if not (c.connexion and c.connexion:isRunning()) then return end
          if not hs.fs.attributes(temoin) then
            local url = tampon:match("(https://[^%s%c]+)")   -- s'arrête au premier caractère de contrôle (BEL, ESC)
            if url then
              print("ClaudeBudget : adresse de connexion ouverte en secours")
              if navigateur then
                hs.task.new("/usr/bin/open", nil, { "-na", navigateur.navigateur, "--args",
                  "--profile-directory=" .. navigateur.profil, url }):start()
              else
                hs.urlevent.openURL(url)
              end
            end
          end
          os.remove(temoin)
          self:_codeConnexion(c)
        end)
      end
      return true
    end,
    { "-lc", env .. " " .. self.releve.commande(c.dossierConfig, args) })
  if not c.connexion or not c.connexion:start() then
    c.connexion = nil
    self.dialogue.ouvrir({ titre = "Reconnexion impossible", texte = "Claude Code n'a pas pu être lancé.",
      boutons = { "OK" }, ancre = self:_ancre(c) })
    return
  end
  c.delaiConnexion = hs.timer.doAfter(600, function()   -- abandon après 10 minutes
    if c.connexion and c.connexion:isRunning() then c.connexion:terminate() end
  end)
end

-- Fenêtre d'attente, avec champ pour le code (affiché par la page quand le retour automatique vers Claude Code n'a pas
-- lieu). Fermée par _finConnexion ; la fermer à la main n'interrompt pas la connexion (« Reconnecter… » la rappelle).
function obj:_codeConnexion(c)
  if not (c.connexion and c.connexion:isRunning()) then return end
  self.dialogue.ouvrir({ titre = "Reconnexion " .. c.nom, ancre = self:_ancre(c), discret = true,
    texte = "Connexion en attente dans le navigateur. Cette fenêtre se fermera seule une fois Claude Code autorisé.\n\n"
      .. "Si la page affiche un code, le coller ici :",
    champ = "Code de connexion", boutons = { "Abandonner", "Valider le code" },
    action = function(bouton, code)
      if not (c.connexion and c.connexion:isRunning()) then return end
      if bouton == "Abandonner" then
        c.abandon = true
        return c.connexion:terminate()
      end
      local connexion = c.connexion
      connexion:setInput(code:gsub("%s", "") .. "\n")
      -- Code refusé : la commande attendrait ; vérification dans 20 s au plus tard
      hs.timer.doAfter(20, function() if connexion:isRunning() then connexion:terminate() end end)
    end })
end

-- Fin de « claude auth login » : organisation obtenue vérifiée par « claude auth status »
function obj:_finConnexion(c, sortie)
  c.connexion = nil
  self.dialogue.fermer()
  if c.delaiConnexion then c.delaiConnexion:stop(); c.delaiConnexion = nil end
  self.releve.executer(c.dossierConfig, "auth status", function(_, s)
    s = (s or ""):match("^%s*(.-)%s*$")
    local ok, j = false, nil
    if s:sub(1, 1) == "{" then ok, j = pcall(hs.json.decode, s) end
    j = ok and type(j) == "table" and j or {}
    if j.loggedIn and c.inconnu then
      -- Organisation inconnue jusque-là : compte choisi accepté, mémorisé, puis Spoon relancé pour l'afficher
      self.detection.memoriser(c.dossier, j)
      hs.alert.show("Claude Code connecté au compte " .. tostring(j.orgName or j.orgId))
      return hs.timer.doAfter(1, function() self:stop(); self:start() end)
    elseif j.loggedIn and j.orgId == c.id then
      self.detection.memoriser(c.dossier, j)
      c.email, c.deconnecte, c.erreur = j.email, false, nil
      hs.alert.show("Claude Code reconnecté au compte " .. c.nom)
      self:actualiser(c)
    elseif j.loggedIn then
      -- Mauvais compte : profil déconnecté aussitôt, pour ne pas mélanger les comptes
      self.releve.executer(c.dossierConfig, "auth logout", function() end)
      self.dialogue.ouvrir({ titre = "Mauvais compte", boutons = { "OK" }, ancre = self:_ancre(c), texte = "Le profil " .. c.dossier .. " s'est connecté à " .. tostring(j.orgName)
        .. " (" .. tostring(j.email) .. ") au lieu de " .. c.organisation .. ".\n\nIl a été déconnecté : recommencer "
        .. "avec « Reconnecter… » en choisissant le compte " .. c.organisation .. "." })
    elseif not c.abandon then
      local fin = sortie:gsub("https://%S+", "[adresse]"):sub(-300)
      self.dialogue.ouvrir({ titre = "Reconnexion non aboutie", boutons = { "OK" }, ancre = self:_ancre(c),
        texte = "Claude Code n'est toujours pas connecté au compte " .. c.nom
        .. ".\n\nDernières lignes de Claude Code :\n" .. fin })
    end
    if not c.inconnu then self:maj(c) end
  end)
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
      self.dialogue.ouvrir({ titre = "ClaudeBudget : vérification de l'installation", texte = texte, mono = true,
        largeur = 720, boutons = { "Copier", "OK" },
        action = function(b) if b == "Copier" then hs.pasteboard.setContents(texte) end end })
    end)
  end)
end

return obj

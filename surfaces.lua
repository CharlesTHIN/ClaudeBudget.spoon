-- Surfaces claude.ai (application de bureau, PWA, onglet de navigateur) : où tourne chaque compte, pour ouvrir
-- sa page Utilisation au bon endroit, sans connaître d'avance les applications installées.
--
-- Principe : chaque surface garde, dans son stockage de site claude.ai (IndexedDB, Local Storage ; non chiffrés),
-- l'identifiant de l'organisation connectée (orgId, connu par « claude auth status »). Chacun des deux stockages
-- peut garder aussi d'autres organisations (constaté le 03/12/2026 : Akvize dans le Local Storage de l'application
-- Pixid, Pixid dans l'IndexedDB du profil Chrome de la PWA Akvize), mais seule l'organisation active figure
-- dans les deux. Organisation active : présente dans l'IndexedDB et le Local Storage ; à défaut, dans l'un des
-- deux (IndexedDB d'abord) ; si plusieurs candidates, celle du fichier modifié le plus récemment.
-- Priorité entre surfaces d'un même compte : application de bureau, puis PWA, puis onglet de navigateur ;
-- à égalité, la plus récemment utilisée. Aucune surface : lien par défaut (navigateur par défaut).
--
-- Inventaire (au clic, quelques lectures de fichiers) :
--   application de bureau : dossier de ~/Library/Application Support contenant un IndexedDB claude.ai ;
--     instance trouvée par les processus en cours (--user-data-dir, sinon dossier par défaut « Claude ») ;
--   navigateurs Chromium (Chrome, Edge, Brave, Chromium) : chaque profil contenant un IndexedDB claude.ai ;
--   PWA : raccourcis ~/Applications/*Apps.localized/*.app dont l'adresse est sur claude.ai (Info.plist).
-- Safari et Firefox ne sont pas inventoriés (stockage hors de portée ou format différent).
-- PWA déjà ouverte : réutilisée (AppleScript du navigateur ; autorisation « Automatisation » de Hammerspoon
-- envers le navigateur demandée une fois par macOS).
return function(CONF)
  local S = {}
  local HOME = os.getenv("HOME")
  local AS = HOME .. "/Library/Application Support/"
  local IDB = "IndexedDB/https_claude.ai_0.indexeddb.leveldb"
  local LS = "Local Storage/leveldb"
  local PRIORITE = { application = 1, pwa = 2, navigateur = 3 }

  local NAVIGATEURS = {
    { dossier = "Google/Chrome",               app = "Google Chrome",  apps = "Chrome Apps.localized",        pwa = "com.google.Chrome.app." },
    { dossier = "Microsoft Edge",              app = "Microsoft Edge", apps = "Edge Apps.localized",          pwa = "com.microsoft.edgemac.app." },
    { dossier = "BraveSoftware/Brave-Browser", app = "Brave Browser",  apps = "Brave Browser Apps.localized", pwa = "com.brave.Browser.app." },
    { dossier = "Chromium",                    app = "Chromium",       apps = "Chromium Apps.localized",      pwa = "org.chromium.Chromium.app." },
  }

  ---------------------------------------------------------------------------------------------------------------
  -- Partie pure (testable sans Hammerspoon)

  -- Organisation active d'une surface. s.idb, s.ls : { [orgId] = date de modification la plus récente }
  function S.organisationActive(s)
    local idb, ls, deux = s.idb or {}, s.ls or {}, {}
    for o, d in pairs(idb) do
      if ls[o] then deux[o] = math.max(d, ls[o]) end
    end
    for _, t in ipairs({ deux, idb, ls }) do
      local org, date = nil, -1
      for o, d in pairs(t) do
        if d > date or (d == date and o < org) then org, date = o, d end   -- égalité : ordre stable
      end
      if org then return org, date end
    end
  end

  -- Surface à ouvrir pour un compte (nil si aucune)
  function S.choisir(surfaces, orgId)
    local meilleure, rang, recence
    for _, s in ipairs(surfaces) do
      local org, date = S.organisationActive(s)
      if org == orgId and s.ouvrable ~= false then
        local r = PRIORITE[s.type] or 9
        if not meilleure or r < rang or (r == rang and date > recence) then
          meilleure, rang, recence = s, r, date
        end
      end
    end
    return meilleure
  end

  -- Libellé lisible (menu, diagnostic)
  function S.libelle(s)
    if not s then return "navigateur par défaut (aucune surface trouvée)" end
    if s.type == "application" then return "application " .. s.nom end
    if s.type == "pwa" then return "PWA " .. s.nom .. " (" .. s.navigateur .. ", " .. s.profil .. ")" end
    return "onglet " .. s.navigateur .. " (" .. s.profil .. ")"
  end

  ---------------------------------------------------------------------------------------------------------------
  -- Partie Hammerspoon : inventaire et ouverture

  local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
  local function estDossier(p) return hs.fs.attributes(p, "mode") == "directory" end

  local function sousDossiers(p)
    local l = {}
    if not estDossier(p) then return l end
    for f in hs.fs.dir(p) do
      if f:sub(1, 1) ~= "." and estDossier(p .. "/" .. f) then l[#l + 1] = f end
    end
    table.sort(l)
    return l
  end

  -- { [orgId] = date du fichier le plus récent qui le contient } dans un dossier de stockage
  local function chercher(dossier, orgIds)
    local r = {}
    if not estDossier(dossier) then return r end
    for _, o in ipairs(orgIds) do
      local sortie = hs.execute("/usr/bin/grep -rlF -- " .. q(o) .. " " .. q(dossier) .. " 2>/dev/null")
      for f in (sortie or ""):gmatch("[^\n]+") do
        local d = hs.fs.attributes(f, "modification") or 0
        if not r[o] or d > r[o] then r[o] = d end
      end
    end
    return r
  end

  -- Applications Claude de bureau en cours : { [dossier de données] = chemin de l'application }
  local function instancesEnCours()
    local l = {}
    for ligne in (hs.execute("/bin/ps -axww -o args=") or ""):gmatch("[^\n]+") do
      -- Exécutable principal « Claude » d'un paquet .app (ni Claude Usage, ni les processus « Claude Helper »)
      local app = ligne:match("^(/.-%.app)/Contents/MacOS/Claude$") or ligne:match("^(/.-%.app)/Contents/MacOS/Claude %-")
      if app and not app:find("/Contents/", 1, true) then
        local dd = ligne:match("%-%-user%-data%-dir=(.-)%s+%-%-") or ligne:match("%-%-user%-data%-dir=(.+)$")
        l[dd or (AS .. "Claude")] = app
      end
    end
    return l
  end

  -- Inventaire des surfaces et de leurs organisations (orgIds : identifiants des comptes connus)
  function S.inventaire(orgIds)
    local surfaces = {}
    local connus = {}
    for _, n in ipairs(NAVIGATEURS) do connus[n.dossier:match("^[^/]+")] = true end

    -- Applications de bureau (Electron) : IndexedDB claude.ai directement sous le dossier de données
    local enCours = instancesEnCours()
    for _, d in ipairs(sousDossiers(AS)) do
      local chemin = AS .. d
      if not connus[d] and estDossier(chemin .. "/" .. IDB) then
        local app = enCours[chemin]
        surfaces[#surfaces + 1] = { type = "application", nom = app and app:match("([^/]+)%.app$") or d,
          dossier = chemin, app = app, defaut = (d == "Claude"),
          ouvrable = (app ~= nil or d == "Claude"),
          idb = chercher(chemin .. "/" .. IDB, orgIds), ls = chercher(chemin .. "/" .. LS, orgIds) }
      end
    end

    -- Navigateurs Chromium : profils, et PWA claude.ai de chaque profil
    for _, n in ipairs(NAVIGATEURS) do
      local racine = AS .. n.dossier
      local pwas = {}
      local dossierApps = HOME .. "/Applications/" .. n.apps
      for _, a in ipairs(sousDossiers(dossierApps)) do
        local info = hs.plist.read(dossierApps .. "/" .. a .. "/Contents/Info.plist") or {}
        local id, url = info.CrAppModeShortcutID, info.CrAppModeShortcutURL or ""
        if id and url:find("claude.ai", 1, true) then
          local profil = info.CrAppModeProfileDir
          if profil then profil = profil:match("([^/]+)$") end
          pwas[#pwas + 1] = { id = id, nom = info.CrAppModeShortcutName or a:gsub("%.app$", ""), profil = profil }
        end
      end
      for _, p in ipairs(sousDossiers(racine)) do
        local chemin = racine .. "/" .. p
        if estDossier(chemin .. "/" .. IDB) then
          local idb, ls = chercher(chemin .. "/" .. IDB, orgIds), chercher(chemin .. "/" .. LS, orgIds)
          local pwa
          for _, w in ipairs(pwas) do
            if w.profil == p or (not w.profil and estDossier(chemin .. "/Web Applications/Manifest Resources/" .. w.id)) then
              pwa = w
            end
          end
          surfaces[#surfaces + 1] = { type = pwa and "pwa" or "navigateur", nom = pwa and pwa.nom or n.app,
            navigateur = n.app, profil = p, idPwa = pwa and pwa.id, prefixePwa = n.pwa, idb = idb, ls = ls }
        end
      end
    end
    return surfaces
  end

  local WEB = "https://claude.ai/settings/usage"

  local function lancerPwa(s)
    hs.task.new("/usr/bin/open", nil, { "-na", s.navigateur, "--args", "--profile-directory=" .. s.profil,
      "--app-id=" .. s.idPwa, "--app-launch-url-for-shortcuts-menu-item=" .. WEB }):start()
  end

  -- PWA déjà ouverte : sa fenêtre est mise au premier plan, et le panneau Réglages › Utilisation s'ouvre par-dessus
  -- la page affichée (conversation comprise), comme depuis le menu de claude.ai.
  -- Le navigateur liste la fenêtre de PWA dans son AppleScript, mais sans la distinguer d'un onglet ordinaire
  -- ni la placer en tête (« front window » reste une fenêtre ordinaire, constaté le 03/12/2026) : elle est donc
  -- reconnue par sa position et sa taille, identiques à celles de la fenêtre de l'application PWA vue par macOS
  -- (donc de ce profil), et vérifiée sur claude.ai. Si d'autres fenêtres claude.ai ont la même géométrie (autres
  -- profils, fenêtres agrandies), la fenêtre de la PWA est raccourcie d'un point le temps de la distinguer. Sinon, ou en cas d'échec : lancement de la PWA sur la page (nouvelle fenêtre, inévitable quand
  -- aucune n'est ouverte).
  local function ouvrirPwa(s)
    local app = hs.application.get(s.prefixePwa .. s.idPwa)
    local fenetre = app and app:mainWindow()
    if fenetre and not fenetre:isStandard() then fenetre = nil end
    if app and not fenetre then
      for _, w in ipairs(app:allWindows()) do
        if w:isStandard() then fenetre = w; break end
      end
    end
    if not fenetre then return lancerPwa(s) end
    fenetre:focus()
    local SCRIPT = 'tell application "' .. s.navigateur .. '"\n'
      .. '  set r to ""\n'
      .. '  repeat with w in windows\n'
      .. '    set b to bounds of w\n'
      .. '    set r to r & (id of w) & "|" & (item 1 of b) & "|" & (item 2 of b) & "|" & (item 3 of b) & "|" & (item 4 of b) & "|" & (URL of active tab of w) & linefeed\n'
      .. '  end repeat\n'
      .. '  return r\n'
      .. 'end tell'
    -- Fenêtres du navigateur sur claude.ai ayant la position et la taille f
    local function candidates(f)
      local ok, liste = hs.osascript.applescript(SCRIPT)
      local l = {}
      for ligne in (ok and liste or ""):gmatch("[^\n]+") do
        local id, g, h, d, b, url = ligne:match("^(%d+)|(%-?%d+)|(%-?%d+)|(%-?%d+)|(%-?%d+)|(.*)$")
        if id and url:find("^https://claude%.ai")
           and math.abs(g - f.x) <= 1 and math.abs(h - f.y) <= 1
           and math.abs((d - g) - f.w) <= 1 and math.abs((b - h) - f.h) <= 1 then
          l[#l + 1] = { id = id, url = url }
        end
      end
      return l, ok and "aucune correspondance" or tostring(liste)
    end
    local f = fenetre:frame()
    local l, raison = candidates(f)
    if #l > 1 then
      -- Plusieurs fenêtres claude.ai de même géométrie (fenêtres agrandies, autres profils…) : la fenêtre de
      -- la PWA est raccourcie d'un point le temps de la reconnaître, puis remise à sa taille
      local f2 = hs.geometry.rect(f.x, f.y, f.w, f.h - 1)
      fenetre:setFrame(f2, 0)
      l, raison = candidates(fenetre:frame())
      fenetre:setFrame(f, 0)
      if #l > 1 then raison = "plusieurs fenêtres possibles" end
    end
    local cible = (#l == 1) and l[1] or nil
    if not cible then
      print("ClaudeBudget : fenêtre de PWA introuvable dans l'AppleScript (" .. raison .. "), nouvelle fenêtre")
      return lancerPwa(s)
    end
    -- Panneau Réglages › Utilisation par-dessus la page en cours : même adresse, ancre #settings/usage (ce que
    -- fait claude.ai lui-même ; un changement d'ancre ne recharge pas la page, la conversation reste en place).
    -- Page déjà sur /settings… (page pleine) : chargée telle quelle sur la page Utilisation.
    local base = cible.url:gsub("#.*$", "")
    local adresse = base:find("^https://claude%.ai/settings") and WEB or (base .. "#settings/usage")
    hs.osascript.applescript('tell application "' .. s.navigateur .. '" to set URL of active tab of (window id '
      .. cible.id .. ') to "' .. adresse:gsub('"', '%%22') .. '"')
  end

  -- Application de bureau en cours : premier plan, puis son menu « Paramètres… » (⌘,), qui ouvre le panneau des
  -- réglages par-dessus la page affichée (conversation conservée), sur le dernier onglet consulté.
  -- Les Paramètres s'ouvrent sur la dernière rubrique vue : choisirRubrique sélectionne ensuite « Utilisation » par
  -- l'accessibilité (voir plus haut), ou se rabat sur le lien direct.
  -- Application fermée : lien claude://…/settings/usage (page Utilisation pleine).
  -- Rubrique « Utilisation » des Paramètres de l'application de bureau, choisie par l'accessibilité. Le contenu web
  -- d'Electron n'est exposé qu'avec AXEnhancedUserInterface (attribut posé par VoiceOver ; AXManualAccessibility seul
  -- ne suffit pas : 10 éléments, contre 1 011 avec, constaté le 16/12/2026), remis à faux à la fin car il peut gêner
  -- le placement des fenêtres par d'autres outils. Recherche asynchrone ; élément cliquable de préférence (bouton,
  -- lien…), sinon texte dont un parent sait être « pressé » ; à défaut d'action, clic au centre, souris remise en
  -- place. Nouvel essai toutes les 0,25 s le temps que les Paramètres s'affichent (essais restants : n) ; en dernier
  -- recours, lien direct claude://…/settings/usage (page Utilisation pleine, conversation quittée).
  local LIBELLES = { Utilisation = true, Usage = true }
  local LIEN_USAGE = "claude://claude.ai/settings/usage"
  local function choisirRubrique(app, chemin, n)
    local axApp = hs.axuielement.applicationElement(app)
    if not axApp then return end
    local function finir() pcall(function() axApp:setAttributeValue("AXEnhancedUserInterface", false) end) end
    if n <= 0 then
      finir()
      print("ClaudeBudget : rubrique Utilisation introuvable dans les Paramètres : lien direct")
      return hs.task.new("/usr/bin/open", nil, { "-a", chemin, LIEN_USAGE }):start()
    end
    pcall(function() axApp:setAttributeValue("AXManualAccessibility", true) end)
    pcall(function() axApp:setAttributeValue("AXEnhancedUserInterface", true) end)
    local fenetre = axApp:attributeValue("AXFocusedWindow") or axApp:attributeValue("AXMainWindow") or axApp
    local function libelle(e)
      for _, a in ipairs({ "AXTitle", "AXDescription", "AXValue" }) do
        local v = e:attributeValue(a)
        if type(v) == "string" and LIBELLES[v:match("^%s*(.-)%s*$")] then return true end
      end
      return false
    end
    fenetre:elementSearch(function(_, resultats)
      local cible
      for i = 1, #(resultats or {}) do
        local e = resultats[i]
        if e:attributeValue("AXRole") ~= "AXStaticText" then cible = e; break end
        local p = e:attributeValue("AXParent")   -- texte : premier parent qui sait être « pressé »
        for _ = 1, 4 do
          if not p then break end
          if hs.fnutils.contains(p:actionNames() or {}, "AXPress") then cible = p; break end
          p = p:attributeValue("AXParent")
        end
        cible = cible or e
        break
      end
      if not cible then
        return hs.timer.doAfter(0.25, function() choisirRubrique(app, chemin, n - 1) end)
      end
      local ok = pcall(function() return cible:performAction("AXPress") end)
      if not ok then
        local f = cible:attributeValue("AXFrame")
        if f then
          local souris = hs.mouse.absolutePosition()
          hs.eventtap.leftClick({ x = f.x + f.w / 2, y = f.y + f.h / 2 })
          hs.mouse.absolutePosition(souris)
        end
      end
      hs.timer.doAfter(0.5, finir)
    end, libelle, { count = 8, depth = 60 })
  end

  local function ouvrirApplication(s)
    local lien = LIEN_USAGE
    local app
    if s.app then
      for _, a in ipairs(hs.application.runningApplications()) do
        local ok, p = pcall(function() return a:path() end)   -- path() lève une erreur pour certains processus
        if ok and p == s.app then app = a; break end
      end
    end
    if not app then
      if s.app then return hs.task.new("/usr/bin/open", nil, { "-a", s.app, lien }):start() end
      return hs.urlevent.openURL(lien)
    end
    app:activate(true)
    hs.timer.doAfter(0.3, function()
      if not app:selectMenuItem({ "Claude", "Paramètres…" }) and not app:selectMenuItem({ "Claude", "Settings…" }) then
        hs.eventtap.keyStroke({ "cmd" }, ",", 0, app)
      end
      -- Les Paramètres s'ouvrent sur la dernière rubrique vue (constaté le 16/12/2026, version 19.28495.1 : sur
      -- « Application de bureau ») : rubrique « Utilisation » choisie ensuite dans la barre latérale
      choisirRubrique(app, s.app, 12)
    end)
  end

  -- Ouvre la page Utilisation sur une surface (nil : lien par défaut dans le navigateur par défaut)
  function S.ouvrir(s, lienParDefaut)
    local web = WEB
    if not s then return hs.urlevent.openURL(lienParDefaut) end
    if s.type == "application" then
      ouvrirApplication(s)
    elseif s.type == "pwa" then
      ouvrirPwa(s)
    else
      hs.task.new("/usr/bin/open", nil, { "-na", s.navigateur, "--args", "--profile-directory=" .. s.profil, web }):start()
    end
  end

  return S
end

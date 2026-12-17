-- Comptes Claude : profils Claude Code (~/.claude et ~/.claude-*) identifiés par leur organisation.
-- Le nom du dossier n'a pas de sens : sur l'ordi Akvize, ~/.claude est le compte Akvize. Chaque profil est
-- interrogé par « claude auth status » (local, sans appel au modèle) : organisation, courriel, offre, expiration.
-- Un compte par organisation (deux profils sur la même organisation : le premier trouvé est gardé).
-- Nom affiché, icône et lien vers la page Utilisation : CONF.organisations, reconnues par un motif du nom.
-- Profil déconnecté (connexion expirée) : gardé comme compte « déconnecté » s'il est connu, pour proposer la
-- reconnexion. Connu : organisation mémorisée lors d'une détection précédente (hs.settings CLE_PROFILS), ou, à
-- défaut, déduite du nom du dossier (~/.claude-akvize) et des comptes du fichier de préférences.
return function(CONF, releve)
  local K = {}
  local HOME = os.getenv("HOME")
  local CLE_PROFILS = "claudeBudget.profils"   -- hs.settings : { [dossier] = { orgId, orgName, email, subscriptionType } }

  -- Mémorise l'organisation d'un profil connecté (j : JSON de « claude auth status »)
  function K.memoriser(dossier, j)
    local t = hs.settings.get(CLE_PROFILS)
    if type(t) ~= "table" then t = {} end
    t[dossier] = { orgId = j.orgId, orgName = j.orgName or j.orgId, email = j.email, subscriptionType = j.subscriptionType }
    hs.settings.set(CLE_PROFILS, t)
  end

  -- Organisation connue d'un profil déconnecté, ou nil
  local function connu(p)
    local t = hs.settings.get(CLE_PROFILS)
    if type(t) == "table" and type(t[p.dossier]) == "table" and t[p.dossier].orgId then return t[p.dossier] end
    local suffixe = p.dossier:match("/%.claude%-([^/]+)$")
    if not suffixe then return nil end
    local chemin = HOME .. "/.config/claude-budget/preferences.json"
    local f = hs.fs.attributes(chemin) and hs.json.read(chemin) or nil
    for id, c in pairs((type(f) == "table" and f.comptes) or {}) do
      if type(c) == "table" and type(c.organisation) == "string" and c.organisation:lower():find(suffixe:lower(), 1, true) then
        return { orgId = id, orgName = c.organisation }
      end
    end
    return nil
  end

  -- Profils présents : ~/.claude d'abord (sans CLAUDE_CONFIG_DIR, voir releve.lua), puis ~/.claude-* par ordre alphabétique
  function K.profils()
    local l, noms = {}, {}
    if hs.fs.attributes(HOME .. "/.claude", "mode") == "directory" then
      l[#l + 1] = { dossier = HOME .. "/.claude" }
    end
    for f in hs.fs.dir(HOME) do
      if f:match("^%.claude%-[%w%._%-]+$") and hs.fs.attributes(HOME .. "/" .. f, "mode") == "directory" then
        noms[#noms + 1] = f
      end
    end
    table.sort(noms)
    for _, f in ipairs(noms) do l[#l + 1] = { dossier = HOME .. "/" .. f, dossierConfig = HOME .. "/" .. f } end
    return l
  end

  -- Réglages d'une organisation : { nom, icone, lienUtilisation }
  function K.reglages(organisation)
    local o = (organisation or ""):lower()
    for _, r in ipairs(CONF.organisations) do
      if o:find(r.motif, 1, true) then return r end
    end
    return { nom = organisation or "?" }
  end

  -- Décodage d'une sortie JSON : seulement si elle commence par « { » (hs.json.decode écrit sinon
  -- « ERROR: LuaSkin: Error deserialising JSON » dans la console, même sous pcall) ; sinon nil, et une ligne de
  -- journal avec le début de la sortie brute
  local function decoder(sortie, quoi, code)
    local s = (sortie or ""):match("^%s*(.-)%s*$")
    if s:sub(1, 1) ~= "{" then
      print("ClaudeBudget : " .. quoi .. " : " .. (code == nil and "pas de réponse dans le délai"
        or ("réponse non JSON (code " .. tostring(code) .. ") : [" .. s:sub(1, 200):gsub("\n", "⏎") .. "]")))
      return nil
    end
    local ok, j = pcall(hs.json.decode, s)
    return ok and type(j) == "table" and j or nil
  end

  -- Statut d'un profil (JSON de « claude auth status », « --json » essayé en second)
  local function statut(p, rappel)
    local quoi = "claude auth status (" .. p.dossier .. ")"
    releve.executer(p.dossierConfig, "auth status", function(code, sortie)
      local j = decoder(sortie, quoi, code)
      if j then return rappel(j, code) end
      releve.executer(p.dossierConfig, "auth status --json", function(code2, sortie2)
        rappel(decoder(sortie2, quoi .. " --json", code2), code2)
      end)
    end)
  end

  -- rappel(comptes, profils) : comptes affichés (un par organisation) ; profils : tous, avec statut ou erreur
  function K.detecter(rappel)
    local profils, comptes, vus, i, deconnectes = K.profils(), {}, {}, 0, {}
    local function suivant()
      i = i + 1
      local p = profils[i]
      if not p then
        -- Profils déconnectés connus, sauf si leur organisation est déjà affichée par un autre profil
        for _, d in ipairs(deconnectes) do
          local m = connu(d)
          if m and not vus[m.orgId] then
            vus[m.orgId] = d.dossier
            d.organisation, d.idOrganisation, d.email = m.orgName, m.orgId, m.email
            local r = K.reglages(m.orgName)
            comptes[#comptes + 1] = { id = m.orgId, organisation = m.orgName, nom = r.nom, icone = r.icone,
              iconeCouleur = r.iconeCouleur, lienForce = r.lienUtilisation, dossier = d.dossier,
              dossierConfig = d.dossierConfig, typeAbonnement = m.subscriptionType, email = m.email, profil = d,
              deconnecte = true }
          end
        end
        return rappel(comptes, profils)
      end
      statut(p, function(j, code)
        if j and j.loggedIn and j.orgId then
          p.organisation, p.idOrganisation, p.email = j.orgName or j.orgId, j.orgId, j.email
          p.typeAbonnement, p.expiration = j.subscriptionType, j.loginExpiresAt
          K.memoriser(p.dossier, j)
          if vus[j.orgId] then
            p.doublon = vus[j.orgId]
          else
            vus[j.orgId] = p.dossier
            local r = K.reglages(p.organisation)
            comptes[#comptes + 1] = { id = j.orgId, organisation = p.organisation, nom = r.nom, icone = r.icone,
              iconeCouleur = r.iconeCouleur,
              lienForce = r.lienUtilisation, dossier = p.dossier,
              dossierConfig = p.dossierConfig, typeAbonnement = p.typeAbonnement, email = p.email, profil = p }
          end
        elseif j and j.loggedIn == false then
          p.erreur = "non connecté (menu du compte › Reconnecter…, ou « "
            .. (p.dossierConfig and ("CLAUDE_CONFIG_DIR=" .. p.dossier .. " ") or "") .. "claude auth login »)"
          deconnectes[#deconnectes + 1] = p
        else
          p.erreur = code == nil and "pas de réponse de Claude Code" or ("statut illisible (code " .. tostring(code) .. ")")
        end
        suivant()
      end)
    end
    suivant()
  end

  return K
end

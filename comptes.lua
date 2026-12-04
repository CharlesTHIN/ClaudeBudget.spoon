-- Comptes Claude : profils Claude Code (~/.claude et ~/.claude-*) identifiés par leur organisation.
-- Le nom du dossier n'a pas de sens : sur l'ordi Akvize, ~/.claude est le compte Akvize. Chaque profil est
-- interrogé par « claude auth status » (local, sans appel au modèle) : organisation, courriel, offre, expiration.
-- Un compte par organisation (deux profils sur la même organisation : le premier trouvé est gardé).
-- Nom affiché, icône et lien vers la page Utilisation : CONF.organisations, reconnues par un motif du nom.
return function(CONF, releve)
  local K = {}
  local HOME = os.getenv("HOME")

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

  -- Statut d'un profil (JSON de « claude auth status », « --json » essayé en second)
  local function statut(p, rappel)
    releve.executer(p.dossierConfig, "auth status", function(code, sortie)
      local ok, j = pcall(hs.json.decode, sortie)
      if ok and type(j) == "table" then return rappel(j, code) end
      releve.executer(p.dossierConfig, "auth status --json", function(code2, sortie2)
        local ok2, j2 = pcall(hs.json.decode, sortie2)
        rappel(ok2 and type(j2) == "table" and j2 or nil, code2)
      end)
    end)
  end

  -- rappel(comptes, profils) : comptes affichés (un par organisation) ; profils : tous, avec statut ou erreur
  function K.detecter(rappel)
    local profils, comptes, vus, i = K.profils(), {}, {}, 0
    local function suivant()
      i = i + 1
      local p = profils[i]
      if not p then return rappel(comptes, profils) end
      statut(p, function(j, code)
        if j and j.loggedIn and j.orgId then
          p.organisation, p.idOrganisation, p.email = j.orgName or j.orgId, j.orgId, j.email
          p.typeAbonnement, p.expiration = j.subscriptionType, j.loginExpiresAt
          if vus[j.orgId] then
            p.doublon = vus[j.orgId]
          else
            vus[j.orgId] = p.dossier
            local r = K.reglages(p.organisation)
            comptes[#comptes + 1] = { id = j.orgId, organisation = p.organisation, nom = r.nom, icone = r.icone,
              iconeCouleur = r.iconeCouleur,
              lienForce = r.lienUtilisation, dossier = p.dossier,
              dossierConfig = p.dossierConfig, typeAbonnement = p.typeAbonnement, profil = p }
          end
        elseif j and j.loggedIn == false then
          p.erreur = "non connecté (lancer « " .. (p.dossierConfig and ("CLAUDE_CONFIG_DIR=" .. p.dossier .. " ") or "")
            .. "claude » puis /login)"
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

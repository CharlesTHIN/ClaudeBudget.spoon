-- Relevé de consommation via Claude Code (requête de contrôle get_usage, sans appel au modèle ni jeton consommé).
-- Renvoie au rappel les rate_limits bruts ; l'interprétation appartient au mode (Entreprise, Team…).
--
-- Seule voie fiable trouvée : pas d'API officielle de dépense pour un membre Entreprise, et Claude Usage diverge.
-- get_usage est marquée expérimentale par Anthropic (forme de réponse susceptible de changer) ; Claude Code ≥ 2.1.261.
-- Lancement par zsh -l pour hériter de l'environnement de connexion (Netskope) ; compte choisi par CLAUDE_CONFIG_DIR.
-- Coût mesuré : ≈ 0,7 s de calcul et ≈ 270 Mo de mémoire pendant moins d'une seconde par relevé.
-- Profil par défaut (~/.claude) : lancé sans CLAUDE_CONFIG_DIR, car le fixer changerait l'entrée du trousseau
-- où Claude Code range sa connexion.
return function(CONF)
  local R = {}
  R.DECONNECTE = "profil Claude Code déconnecté (menu › Reconnecter…)"

  local REQUETES = '{"type":"control_request","request_id":"1","request":{"subtype":"initialize"}}\n'
    .. '{"type":"control_request","request_id":"2","request":{"subtype":"get_usage","skip_behaviors":true}}\n'
  local OPTIONS = '-p --setting-sources "" --no-session-persistence '
    .. '--input-format stream-json --output-format stream-json --verbose'

  local function commande(dossierConfig, arguments)
    return (dossierConfig and ('CLAUDE_CONFIG_DIR=' .. string.format("%q", dossierConfig) .. ' ') or '')
      .. 'exec "' .. CONF.claude .. '" ' .. arguments
  end

  R.commande = commande

  -- Commande Claude Code ponctuelle (auth status, --version) : rappel(code de sortie ou nil, sortie standard)
  function R.executer(dossierConfig, arguments, rappel)
    local fini, delai, tache = false, nil, nil
    local function conclure(code, sortie)
      if fini then return end
      fini = true
      if delai then delai:stop() end
      if tache and tache:isRunning() then tache:terminate() end
      rappel(code, sortie or "")
    end
    tache = hs.task.new("/bin/zsh", function(code, out) conclure(code, out) end, { "-lc", commande(dossierConfig, arguments) })
    if not tache or not tache:start() then
      conclure(nil, "")
      return nil
    end
    -- Délai dépassé, sauf si la commande est déjà terminée : sa fonction de fin est alors en attente (Hammerspoon
    -- bloqué plus longtemps que le délai, par exemple pendant un chargement lent de init.lua) et conclura elle-même
    delai = hs.timer.doAfter(CONF.delaiReleve, function()
      if tache and not tache:isRunning() then return end
      conclure(nil, "")
    end)
    return tache
  end

  -- Arrêt d'une tâche : SIGTERM, puis SIGKILL si elle tourne encore 2 s plus tard (un relevé figé par une mise en
  -- veille ignorait SIGTERM et bloquait tous les relevés suivants du compte, constaté du 23 au 28/12/2026)
  function R.arreter(tache)
    if not (tache and tache:isRunning()) then return end
    local ok, pid = pcall(function() return tache:pid() end)
    if not ok then pid = nil end
    tache:terminate()
    hs.timer.doAfter(2, function()
      if tache:isRunning() and pid then
        print("ClaudeBudget : relevé figé arrêté de force (processus " .. pid .. ")")
        os.execute("/bin/kill -9 " .. pid .. " 2>/dev/null")
      end
    end)
  end

  -- rappel(reponse, erreur) : reponse = { rateLimits, typeAbonnement } ou nil, erreur = texte ou nil
  -- dossierConfig : dossier de profil Claude Code (CLAUDE_CONFIG_DIR), nil = profil par défaut
  function R.lancer(dossierConfig, rappel)
    local tache, delai
    local tampon, fini = "", false
    local function conclure(reponse, erreur)
      if fini then return end
      fini = true
      if delai then delai:stop() end
      R.arreter(tache)
      rappel(reponse, erreur)
    end
    tache = hs.task.new("/bin/zsh",
      function(code, _, err)
        conclure(nil, "Claude Code s'est arrêté sans réponse (code " .. tostring(code) .. ")"
          .. ((err and #err > 0) and (" : " .. err:sub(1, 150)) or ""))
      end,
      function(_, out, _)
        tampon = tampon .. (out or "")
        while true do
          local i = tampon:find("\n", 1, true)
          if not i then break end
          local ligne = tampon:sub(1, i - 1)
          tampon = tampon:sub(i + 1)
          if ligne:find('"request_id":"2"', 1, true) then
            local ok, j = pcall(hs.json.decode, ligne)
            local r = ok and j and j.response and j.response.response
            if r and r.rate_limits then
              conclure({ rateLimits = r.rate_limits, typeAbonnement = r.subscription_type })
            elseif r and r.rate_limits_available == false and r.subscription_type == nil then
              -- profil déconnecté (claude auth status : loggedIn false) : réponse valide, mais sans consommation
              conclure(nil, R.DECONNECTE)
            elseif ok and j and j.response and j.response.subtype == "error" then
              conclure(nil, "Claude Code : " .. tostring(j.response.error):sub(1, 150))
            else
              conclure(nil, "réponse de Claude Code illisible")
            end
            return false
          end
        end
        return true
      end,
      { "-lc", commande(dossierConfig, OPTIONS) })
    if not tache or not tache:start() then
      fini = true
      rappel(nil, "impossible de lancer Claude Code")
      return nil
    end
    tache:setInput(REQUETES)
    delai = hs.timer.doAfter(CONF.delaiReleve, function()
      if tache and not tache:isRunning() then return end   -- terminée : sa fonction de fin conclura (voir plus haut)
      conclure(nil, "pas de réponse de Claude Code en " .. CONF.delaiReleve .. " s")
    end)
    return tache
  end

  return R
end

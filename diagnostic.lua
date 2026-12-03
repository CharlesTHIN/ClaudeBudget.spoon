-- Diagnostic « Vérifier l'installation » : rapport texte des prérequis et des comptes.
-- Module pur : reçoit les constats rassemblés par init.lua, renvoie le texte affiché (et copiable).
-- Contrôles : Hammerspoon et hs.ipc, Claude Code (présence, version), profils trouvés et leur connexion
-- (organisation, offre, expiration proche), comptes affichés (mode, dernier relevé, erreur, surface où ouvrir la
-- page Utilisation), icônes, préférences.
local DG = {}

local OK, KO, ATT = "✓", "✗", "!"

-- d : { versionSpoon, versionHammerspoon, ipc, cli, claude = { chemin, present, version },
--       profils, comptes, illisibles, fichierPreferences, preferencesPresentes, maintenant, format }
function DG.rapport(d)
  local L = {}
  local function l(s) L[#L + 1] = s end
  l("ClaudeBudget " .. d.versionSpoon .. ", Hammerspoon " .. tostring(d.versionHammerspoon))
  l((d.ipc and OK or ATT) .. " hs.ipc " .. (d.ipc and "chargé" or "absent (require(\"hs.ipc\") en tête de init.lua)"))
  l((d.cli and OK or ATT) .. " commande hs " .. (d.cli and ("présente : " .. d.cli) or "absente (hs.ipc.cliInstall())"))
  if d.claude.present then
    l((d.claude.version and OK or KO) .. " Claude Code : " .. d.claude.chemin .. " — "
      .. (d.claude.version or "ne répond pas à --version"))
  else
    l(KO .. " Claude Code introuvable : " .. d.claude.chemin)
  end

  l("")
  l("Profils Claude Code (" .. #d.profils .. ")")
  if #d.profils == 0 then l(KO .. " aucun dossier ~/.claude ou ~/.claude-*") end
  for _, p in ipairs(d.profils) do
    if p.erreur then
      l(KO .. " " .. p.dossier .. " : " .. p.erreur)
    else
      local s = (p.doublon and ATT or OK) .. " " .. p.dossier .. " : " .. p.organisation
        .. " (" .. tostring(p.typeAbonnement) .. ", " .. tostring(p.email) .. ")"
      if p.doublon then s = s .. " — même organisation que " .. p.doublon .. ", ignoré" end
      l(s)
      local fin = p.expiration and d.format.dateISO(p.expiration)
      if fin then
        local jours = math.floor((fin - d.maintenant) / 86400)
        l("    " .. (jours < 7 and ATT or " ") .. " connexion valable jusqu'au " .. os.date("%d/%m/%Y", fin)
          .. (jours < 0 and " (expirée)" or (" (" .. jours .. " j)")))
      end
    end
  end

  l("")
  l("Comptes affichés (" .. #d.comptes .. ")")
  for _, c in ipairs(d.comptes) do
    local s = c.erreur and KO or (c.releve and OK or ATT)
    l(s .. " " .. c.nom .. " — mode " .. c.mode .. ", dernier relevé : "
      .. (c.releve and os.date("%H:%M:%S", c.releve) or "aucun") .. (c.erreur and (" — échec : " .. c.erreur) or ""))
    if c.ouverture then l("      page Utilisation : " .. c.ouverture) end
  end

  l("")
  l((#d.illisibles == 0 and OK or KO) .. " icônes" .. (#d.illisibles == 0 and " lisibles" or (" illisibles : " .. table.concat(d.illisibles, ", "))))
  l(OK .. " préférences : " .. d.fichierPreferences .. (d.preferencesPresentes and "" or " (pas encore créé : valeurs par défaut)"))
  return table.concat(L, "\n")
end

return DG

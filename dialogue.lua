-- Fenêtre de dialogue non bloquante (hs.webview) : texte, champ de saisie éventuel, boutons.
-- Remplace hs.dialog.blockAlert et textPrompt : tant qu'une fenêtre modale est ouverte (souvent cachée derrière les
-- autres), les menus de Hammerspoon sont grisés ; cause probable des relevés sans réponse du 28/12/2026 (ordi Pixid,
-- menus grisés constatés, relevés rétablis en relançant Hammerspoon).
-- Une seule fenêtre à la fois : un nouveau contenu remplace le précédent. Hauteur ajustée au contenu.
-- Échap ou bouton de fermeture : ferme sans appeler l'action.
return function()
  local D = {}
  local fenetre, action

  local PAGE = [==[
<!DOCTYPE html><html><head><meta charset="utf-8"><style>
:root { color-scheme: light dark; --fond:#e9e9ec; --texte:#1d1d1f; --case:#ffffff; --bord:#c4c4ca; --accent:#D97757 }
@media (prefers-color-scheme: dark) { :root { --fond:#252528; --texte:#f5f5f7; --case:#38383c; --bord:#4a4a50 } }
html, body { margin:0; background:var(--fond); color:var(--texte); font:13px -apple-system, sans-serif }
#cadre { padding:16px 18px }
#texte { white-space:pre-wrap; overflow-wrap:anywhere; line-height:1.45; max-height:560px; overflow-y:auto }
#texte.mono { font:11.5px Menlo, monospace }
input { width:100%; box-sizing:border-box; margin-top:12px; padding:6px 8px; font:13px Menlo, monospace;
  color:var(--texte); background:var(--case); border:1px solid var(--bord); border-radius:6px }
#boutons { display:flex; justify-content:flex-end; gap:8px; margin-top:16px }
button { font:inherit; padding:5px 14px; border:1px solid var(--bord); border-radius:6px; background:var(--case);
  color:var(--texte) }
button.defaut { background:var(--accent); border-color:var(--accent); color:#fff }
button:disabled { opacity:.45 }
</style></head><body><div id="cadre"><div id="texte"></div><div id="boutons"></div></div><script>
var d = __DONNEES__, champ = null, defaut = null;
function envoyer(o) { window.webkit.messageHandlers.claudeBudgetDialogue.postMessage(o) }
var t = document.getElementById('texte'); t.textContent = d.texte; if (d.mono) t.className = 'mono';
var zone = document.getElementById('boutons');
if (d.champ) { champ = document.createElement('input'); champ.placeholder = d.champ;
  champ.spellcheck = false; zone.parentNode.insertBefore(champ, zone) }
// Dernier bouton : action par défaut (Entrée), inactif tant qu'un champ présent est vide
d.boutons.forEach(function (nom, i) { var b = document.createElement('button'); b.textContent = nom;
  b.onclick = function () { envoyer({ type: 'bouton', nom: nom, valeur: champ ? champ.value : '' }) };
  if (i == d.boutons.length - 1) { b.className = 'defaut'; defaut = b; b.disabled = !!champ }
  zone.appendChild(b) });
if (champ) { champ.oninput = function () { defaut.disabled = !champ.value.trim() }; champ.focus() }
document.addEventListener('keydown', function (e) {
  if (e.key == 'Escape') envoyer({ type: 'fermer' });
  else if (e.key == 'Enter' && !defaut.disabled) { e.preventDefault(); defaut.click() } });
envoyer({ type: 'hauteur', valeur: document.getElementById('cadre').offsetHeight });
</script></body></html>]==]

  function D.fermer()
    local f = fenetre
    fenetre, action = nil, nil
    if f then f:delete() end
  end

  -- o : { titre, texte, champ (texte indicatif, nil = pas de saisie), boutons (le dernier = par défaut), mono, largeur,
  --   ancre (cadre de l'élément de la barre des menus), discret (ne prend pas le focus),
  --   action(bouton, valeur) (la fenêtre est déjà fermée quand elle est appelée) }
  function D.ouvrir(o)
    D.fermer()
    local contenu = hs.webview.usercontent.new("claudeBudgetDialogue")
    local w = o.largeur or 420
    local a = o.ancre
    local ecran = a and hs.screen.find({ x = a.x + a.w / 2, y = a.y + a.h / 2, w = 1, h = 1 })
    ecran = (ecran or hs.screen.mainScreen()):frame()
    local x = a and (a.x + a.w / 2 - w / 2) or (ecran.x + (ecran.w - w) / 2)
    x = math.max(ecran.x + 4, math.min(x, ecran.x + ecran.w - w - 4))
    local cadre = { x = x, y = ecran.y + 4, w = w, h = 260 }
    local f
    contenu:setCallback(function(msg)
      if fenetre ~= f then return end
      local b = msg.body or {}
      if b.type == "hauteur" then
        cadre.h = math.min((tonumber(b.valeur) or 232) + 28, ecran.h - 8)   -- 28 : barre de titre
        f:frame(cadre)
      elseif b.type == "fermer" then
        D.fermer()
      elseif b.type == "bouton" then
        local rappel = action
        D.fermer()
        if rappel then rappel(b.nom, b.valeur or "") end
      end
    end)
    local donnees = hs.json.encode({ texte = o.texte, champ = o.champ, boutons = o.boutons, mono = o.mono })
    donnees = donnees:gsub("</", "<\\/")
    f = hs.webview.new(cadre, {}, contenu)
    fenetre, action = f, o.action
    f:windowStyle({ "titled", "closable" })
      :windowTitle(o.titre)
      :level(hs.drawing.windowLevels.floating)
      :shadow(true)
      :allowTextEntry(true)
      :windowCallback(function(e) if e == "closing" and fenetre == f then fenetre, action = nil, nil end end)
      :deleteOnClose(true)
      :html((PAGE:gsub("__DONNEES__", function() return donnees end)))
      :show()
      :bringToFront(true)
    if not o.discret then
      hs.timer.doAfter(0.05, function()
        if fenetre ~= f then return end
        hs.focus()
        local h = f:hswindow()
        if h then h:focus() end
      end)
    end
  end

  return D
end

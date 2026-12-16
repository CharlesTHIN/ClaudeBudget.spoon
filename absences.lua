-- Fenêtre de saisie des absences : calendrier d'un mois (hs.webview), qui reste ouverte pendant la saisie.
-- Pinceau « Journée » ou « ½ journée » ; un clic ou un cliquer-glisser sur des jours ouvrables les marque. Si le
-- premier jour touché porte déjà la valeur du pinceau, le geste efface (jours remis à « présent »).
-- Week-ends et jours fériés affichés en grisé, non sélectionnables. Navigation ‹ › entre les mois ; Échap ferme.
-- Chaque geste est enregistré aussitôt (rappel fixer), puis le mois est redessiné avec ses totaux.
return function(calendrier, format)
  local A = {}
  local MOIS = { "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre",
                 "novembre", "décembre" }
  local fenetre, contenu, y, m

  -- Données d'un mois pour la page : jours, état, totaux
  local function donnees()
    local auj = os.date("*t")
    local d = { titre = MOIS[m] .. " " .. y, jours = {}, premier = 0, ouvrables = 0, travailles = 0, absences = 0 }
    for j = 1, 31 do
      local dj = os.date("*t", os.time({ year = y, month = m, day = j, hour = 12 }))
      if dj.month ~= m then break end
      if j == 1 then d.premier = (dj.wday + 5) % 7 end   -- colonne du 1er (lundi = 0)
      local ouvrable = calendrier.ouvrable(y, m, j)
      local a = ouvrable and calendrier.absence(y, m, j) or 0
      d.jours[#d.jours + 1] = { j = j, date = string.format("%04d-%02d-%02d", y, m, j), ouvrable = ouvrable,
        weekend = dj.wday == 1 or dj.wday == 7, absence = a,
        aujourdhui = (y == auj.year and m == auj.month and j == auj.day) }
      if ouvrable then
        d.ouvrables = d.ouvrables + 1
        d.absences = d.absences + a
      end
    end
    d.resume = "Absences : " .. format.jours(d.absences) .. " j  ·  jours ouvrés : "
      .. format.jours(d.ouvrables - d.absences) .. " / " .. d.ouvrables
    return d
  end

  local function afficher()
    if fenetre then fenetre:evaluateJavaScript("afficher(" .. hs.json.encode(donnees()) .. ")") end
  end

  local PAGE = [[
<!DOCTYPE html><html><head><meta charset="utf-8"><style>
:root { color-scheme: light dark; --fond:#fff; --texte:#1d1d1f; --gris:#b0b0b5; --case:#f2f2f4; --abs:#D97757; --bord:#d0d0d5 }
@media (prefers-color-scheme: dark) { :root { --fond:#1e1e20; --texte:#f5f5f7; --gris:#5a5a60; --case:#2c2c2f; --bord:#3a3a3e } }
html, body { margin:0; background:var(--fond); color:var(--texte); font:13px -apple-system, sans-serif;
  -webkit-user-select:none; cursor:default }
body { padding:12px 14px }
.haut { display:flex; align-items:center; justify-content:space-between; margin-bottom:10px }
.haut b { font-size:15px; text-transform:capitalize }
button { font:inherit; border:1px solid var(--bord); background:var(--case); color:var(--texte); border-radius:6px;
  padding:3px 10px }
.pinceaux button.actif { background:var(--abs); border-color:var(--abs); color:#fff }
.pinceaux { display:flex; gap:6px; margin-bottom:10px }
.grille { display:grid; grid-template-columns:repeat(7, 1fr); gap:4px }
.ent { text-align:center; color:var(--gris); font-size:11px }
.j { height:34px; border-radius:6px; background:var(--case); display:flex; align-items:center; justify-content:center;
  font-variant-numeric:tabular-nums; border:2px solid transparent; box-sizing:border-box }
.j.off { background:transparent; color:var(--gris) }
.j.demi { background:linear-gradient(135deg, var(--abs) 50%, var(--case) 50%) }
.j.plein { background:var(--abs); color:#fff }
.j.auj { border-color:var(--texte) }
.j.vise { outline:2px dashed var(--abs); outline-offset:-2px }
.bas { margin-top:10px; color:var(--gris); font-size:12px }
</style></head><body>
<div class="haut"><button onclick="envoyer({type:'mois', delta:-1})">‹</button><b id="titre"></b>
<button onclick="envoyer({type:'mois', delta:1})">›</button></div>
<div class="pinceaux"><button id="p1" onclick="pinceau(1)">Journée</button>
<button id="p05" onclick="pinceau(0.5)">½ journée</button></div>
<div class="grille" id="grille"></div>
<div class="bas" id="resume"></div>
<div class="bas">Clic ou cliquer-glisser pour marquer ; même geste sur un jour déjà marqué pour l'effacer.</div>
<script>
var valeurPinceau = 1, geste = null, donnees = null;
function envoyer(o) { window.webkit.messageHandlers.claudeBudget.postMessage(o) }
function pinceau(v) { valeurPinceau = v; document.getElementById('p1').className = v == 1 ? 'actif' : '';
  document.getElementById('p05').className = v == 0.5 ? 'actif' : '' }
function afficher(d) {
  donnees = d;
  document.getElementById('titre').textContent = d.titre;
  document.getElementById('resume').textContent = d.resume;
  var g = document.getElementById('grille'); g.innerHTML = '';
  ['lun','mar','mer','jeu','ven','sam','dim'].forEach(function (n) { var e = document.createElement('div');
    e.className = 'ent'; e.textContent = n; g.appendChild(e) });
  for (var i = 0; i < d.premier; i++) g.appendChild(document.createElement('div'));
  d.jours.forEach(function (j) {
    var e = document.createElement('div'); e.textContent = j.j; e.dataset.date = j.date;
    e.className = 'j' + (j.ouvrable ? (j.absence >= 1 ? ' plein' : j.absence > 0 ? ' demi' : '') : ' off')
      + (j.aujourdhui ? ' auj' : '');
    if (j.ouvrable) {
      e.onmousedown = function (ev) { ev.preventDefault();
        geste = { valeur: j.absence == valeurPinceau ? 0 : valeurPinceau, dates: {} }; viser(e) };
      e.onmouseenter = function () { if (geste) viser(e) };
    } else if (!j.weekend) e.title = 'Jour férié';
    g.appendChild(e);
  });
}
function viser(e) { geste.dates[e.dataset.date] = true; e.classList.add('vise') }
document.addEventListener('mouseup', function () {
  if (!geste) return;
  envoyer({ type: 'peindre', dates: Object.keys(geste.dates), valeur: geste.valeur }); geste = null });
document.addEventListener('keydown', function (ev) { if (ev.key == 'Escape') envoyer({ type: 'fermer' }) });
pinceau(1);
afficher(__DONNEES__);
</script></body></html>]]

  -- fixer(dates, valeur) : enregistre l'absence (0, 0.5 ou 1) de chaque date, puis met à jour calendrier et affichage
  function A.ouvrir(fixer)
    if fenetre then fenetre:show():bringToFront(true); return end
    local auj = os.date("*t")
    y, m = auj.year, auj.month
    contenu = hs.webview.usercontent.new("claudeBudget")
    contenu:setCallback(function(msg)
      local b = msg.body or {}
      if b.type == "peindre" and type(b.dates) == "table" and #b.dates > 0 then
        fixer(b.dates, tonumber(b.valeur) or 0)
        afficher()
      elseif b.type == "mois" then
        m = m + (tonumber(b.delta) or 0)
        if m < 1 then m, y = 12, y - 1 elseif m > 12 then m, y = 1, y + 1 end
        afficher()
      elseif b.type == "fermer" and fenetre then
        fenetre:delete()
        fenetre = nil
      end
    end)
    local ecran = hs.screen.mainScreen():frame()
    local w, h = 340, 400
    fenetre = hs.webview.new({ x = ecran.x + (ecran.w - w) / 2, y = ecran.y + 40, w = w, h = h }, {}, contenu)
    fenetre:windowStyle({ "titled", "closable" })
      :windowTitle("Absences — Claude Budget")
      :level(hs.drawing.windowLevels.floating)
      :allowTextEntry(true)
      :windowCallback(function(action) if action == "closing" then fenetre = nil end end)
      :deleteOnClose(true)
      :html((PAGE:gsub("__DONNEES__", function() return hs.json.encode(donnees()) end)))
      :show()
      :bringToFront(true)
  end

  function A.fermer()
    if fenetre then fenetre:delete(); fenetre = nil end
  end

  return A
end

-- Fenêtre de saisie des absences : calendrier d'un mois (hs.webview), qui reste ouverte pendant la saisie.
-- Pinceau « Journée » ou « ½ journée » ; un clic ou un cliquer-glisser marque une plage de jours consécutifs, du jour
-- de départ au jour survolé (ordre des dates : un glisser vertical prend les jours intermédiaires ; revenir en arrière
-- réduit la plage). Si le jour de départ porte déjà la valeur du pinceau, le geste efface (jours remis à « présent »).
-- Aperçu : pointillés sur le jour survolé ou la plage en cours ; panneau « interdit » rouge quand le geste efface.
-- Échap annule un glisser en cours, sinon ferme la fenêtre.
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

  local PAGE = [==[
<!DOCTYPE html><html><head><meta charset="utf-8"><style>
:root { color-scheme: light dark; --fond:#e9e9ec; --texte:#1d1d1f; --gris:#a0a0a6; --case:#ffffff; --abs:#D97757;
  --bord:#c4c4ca; --rouge:#E5484D }
@media (prefers-color-scheme: dark) { :root { --fond:#252528; --texte:#f5f5f7; --gris:#606066; --case:#38383c;
  --bord:#4a4a50 } }
html, body { margin:0; height:100%; background:var(--fond); color:var(--texte); font:13px -apple-system, sans-serif;
  -webkit-user-select:none; cursor:default }
body { padding:12px 14px; box-sizing:border-box; box-shadow:inset 0 0 0 1px var(--bord) }
.haut { display:flex; align-items:center; justify-content:space-between; margin-bottom:10px }
.haut b { font-size:15px; text-transform:capitalize }
button { font:inherit; border:1px solid var(--bord); background:var(--case); color:var(--texte); border-radius:6px;
  padding:3px 10px }
.pinceaux button.actif { background:var(--abs); border-color:var(--abs); color:#fff }
.pinceaux { display:flex; gap:6px; margin-bottom:10px }
.grille { display:grid; grid-template-columns:repeat(7, 1fr); gap:4px }
.ent { text-align:center; color:var(--gris); font-size:11px }
.j { position:relative; height:34px; border-radius:6px; background:var(--case); display:flex; align-items:center;
  justify-content:center; font-variant-numeric:tabular-nums; border:1px solid var(--bord); box-sizing:border-box }
.j.off { background:transparent; border-color:transparent; color:var(--gris) }
.j.demi { background:linear-gradient(135deg, var(--abs) 50%, var(--case) 50%) }
.j.plein { background:var(--abs); border-color:var(--abs); color:#fff }
.j.auj { box-shadow:0 0 0 2px var(--texte) }
.j.vise { outline:2px dashed var(--texte); outline-offset:-4px }
.j.rouge { outline-color:var(--rouge) }
.j.efface::after { content:''; position:absolute; width:28px; height:28px; background:url("data:image/svg+xml;utf8,\
<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><circle cx='12' cy='12' r='10' fill='none' \
stroke='%23E5484D' stroke-width='2.2'/><line x1='4.9' y1='19.1' x2='19.1' y2='4.9' stroke='%23E5484D' \
stroke-width='2.2'/></svg>") center / contain no-repeat }
.bas { margin-top:10px; color:var(--gris); font-size:12px }
</style></head><body>
<div class="haut"><button onclick="envoyer({type:'mois', delta:-1})">‹</button><b id="titre"></b>
<button onclick="envoyer({type:'mois', delta:1})">›</button></div>
<div class="pinceaux"><button id="p1" onclick="pinceau(1)">Journée</button>
<button id="p05" onclick="pinceau(0.5)">½ journée</button></div>
<div class="grille" id="grille"></div>
<div class="bas" id="resume"></div>
<div class="bas">Clic ou cliquer-glisser pour marquer des jours consécutifs ; même geste sur un jour déjà marqué
pour l'effacer.</div>
<script>
// Geste : du jour de départ au jour survolé, dans l'ordre des dates (jours contigus, réduit en revenant en arrière).
// Effacement si le jour de départ porte déjà la valeur du pinceau. Seuls les jours ouvrables de la plage comptent.
var valeurPinceau = 1, geste = null, survol = null, donnees = null, cases = {}, index = {};
function envoyer(o) { window.webkit.messageHandlers.claudeBudget.postMessage(o) }
function pinceau(v) { valeurPinceau = v; document.getElementById('p1').className = v == 1 ? 'actif' : '';
  document.getElementById('p05').className = v == 0.5 ? 'actif' : ''; rafraichir() }
function plage(a, b) { var i = index[a], k = index[b], l = [];
  if (i > k) { var t = i; i = k; k = t }
  for (; i <= k; i++) if (donnees.jours[i].ouvrable) l.push(donnees.jours[i].date);
  return l }
function rafraichir() {
  if (!donnees) return;
  donnees.jours.forEach(function (j) { cases[j.date].classList.remove('vise', 'rouge', 'efface') });
  var dates = [], efface = false;
  if (geste) { dates = plage(geste.debut, geste.fin); efface = geste.valeur == 0 }
  else if (survol) { var j = donnees.jours[index[survol]];
    if (j.ouvrable) { dates = [survol]; efface = j.absence == valeurPinceau } }
  // Effacement : pointillés rouges sur toute la plage, panneau « interdit » sur les jours réellement marqués
  dates.forEach(function (d) { var c = cases[d]; c.classList.add('vise');
    if (efface) { c.classList.add('rouge'); if (donnees.jours[index[d]].absence > 0) c.classList.add('efface') } });
}
function afficher(d) {
  donnees = d; cases = {}; index = {};
  document.getElementById('titre').textContent = d.titre;
  document.getElementById('resume').textContent = d.resume;
  var g = document.getElementById('grille'); g.innerHTML = '';
  ['lun','mar','mer','jeu','ven','sam','dim'].forEach(function (n) { var e = document.createElement('div');
    e.className = 'ent'; e.textContent = n; g.appendChild(e) });
  for (var i = 0; i < d.premier; i++) g.appendChild(document.createElement('div'));
  d.jours.forEach(function (j, i) {
    var e = document.createElement('div'); e.textContent = j.j; cases[j.date] = e; index[j.date] = i;
    e.className = 'j' + (j.ouvrable ? (j.absence >= 1 ? ' plein' : j.absence > 0 ? ' demi' : '') : ' off')
      + (j.aujourdhui ? ' auj' : '');
    if (j.ouvrable) e.onmousedown = function (ev) { ev.preventDefault();
      geste = { debut: j.date, fin: j.date, valeur: j.absence == valeurPinceau ? 0 : valeurPinceau }; rafraichir() };
    else if (!j.weekend) e.title = 'Jour férié';
    e.onmouseenter = function () { survol = j.date; if (geste) geste.fin = j.date; rafraichir() };
    e.onmouseleave = function () { if (survol == j.date) survol = null; if (!geste) rafraichir() };
    g.appendChild(e);
  });
  rafraichir();
}
document.addEventListener('mouseup', function () {
  if (!geste) return;
  var dates = plage(geste.debut, geste.fin), v = geste.valeur;
  geste = null; rafraichir();
  if (dates.length) envoyer({ type: 'peindre', dates: dates, valeur: v });
});
document.addEventListener('keydown', function (ev) {
  if (ev.key == 'Escape') { if (geste) { geste = null; rafraichir() } else envoyer({ type: 'fermer' }) } });
pinceau(1);
afficher(__DONNEES__);
</script></body></html>]==]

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
      :shadow(true)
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

-- Fenêtre de saisie des absences : calendrier d'un mois (hs.webview), qui reste ouverte pendant la saisie.
-- Clic sur un jour ouvrable : présent → ½ journée → journée → présent. Cliquer-glisser : plage de jours consécutifs,
-- du jour de départ au jour survolé dans l'ordre des dates (un glisser vertical prend les jours intermédiaires ; revenir
-- en arrière réduit la plage) : journées complètes, ou effacement s'il part d'un jour absent toute la journée.
-- Aperçu de l'état que donnerait le geste : triangle en pointillés (½ journée), cadre en pointillés (journée),
-- panneau « interdit » rouge (effacement ; barre du coin haut gauche au coin bas droit, perpendiculaire à la
-- diagonale de la demi-journée pour ne pas s'y confondre) ; mis à jour après chaque clic, sans mouvement de la souris.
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
  --bord:#c4c4ca; --rouge:#E5484D; --triangle:url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100' preserveAspectRatio='none'><polygon points='4,4 96,4 4,96' fill='none' stroke='%231d1d1f' stroke-width='2' stroke-dasharray='5 4' vector-effect='non-scaling-stroke'/></svg>") }
@media (prefers-color-scheme: dark) { :root { --fond:#252528; --texte:#f5f5f7; --gris:#606066; --case:#38383c;
  --bord:#4a4a50; --triangle:url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100' preserveAspectRatio='none'><polygon points='4,4 96,4 4,96' fill='none' stroke='%23f5f5f7' stroke-width='2' stroke-dasharray='5 4' vector-effect='non-scaling-stroke'/></svg>") } }
html, body { margin:0; height:100%; background:var(--fond); color:var(--texte); font:13px -apple-system, sans-serif;
  -webkit-user-select:none; cursor:default }
body { padding:12px 14px; box-sizing:border-box; box-shadow:inset 0 0 0 1px var(--bord) }
.haut { display:flex; align-items:center; justify-content:space-between; margin-bottom:12px }
.haut b { font-size:15px; text-transform:capitalize }
button { font:inherit; border:1px solid var(--bord); background:var(--case); color:var(--texte); border-radius:6px;
  padding:3px 10px }
.grille { display:grid; grid-template-columns:repeat(7, 1fr); gap:4px }
.ent { text-align:center; color:var(--gris); font-size:11px }
.j { position:relative; height:34px; border-radius:6px; background:var(--case); display:flex; align-items:center;
  justify-content:center; font-variant-numeric:tabular-nums; border:1px solid var(--bord); box-sizing:border-box }
.j.off { background:transparent; border-color:transparent; color:var(--gris) }
.j.demi { background:linear-gradient(135deg, var(--abs) 50%, var(--case) 50%) }
/* Panneau d'effacement détouré de blanc : lisible sur l'orange des absences */
.j.plein { background:var(--abs); border-color:var(--abs); color:#fff }
.j.auj { box-shadow:0 0 0 2px var(--texte) }
/* Aperçu de l'état que donnerait le geste : demi-journée (triangle), journée (cadre), effacement (panneau) */
.j.p-demi::after { content:''; position:absolute; inset:3px; background:var(--triangle) center / 100% 100% no-repeat }
.j.p-plein { outline:2px dashed var(--texte); outline-offset:-4px }
.j.p-efface, .j.p-rouge { outline:2px dashed var(--rouge); outline-offset:-4px }
.j.p-efface::after { content:''; position:absolute; width:28px; height:28px; background:url("data:image/svg+xml;utf8,\
<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'><g fill='none' stroke='white' stroke-width='4' \
stroke-opacity='0.8'><circle cx='12' cy='12' r='10'/><line x1='4.9' y1='4.9' x2='19.1' y2='19.1'/></g><g \
fill='none' stroke='%23E5484D' stroke-width='2.2'><circle cx='12' cy='12' r='10'/><line x1='4.9' y1='4.9' \
x2='19.1' y2='19.1'/></g></svg>") center / contain no-repeat }
.bas { margin-top:10px; color:var(--gris); font-size:12px; line-height:1.45 }
</style></head><body>
<div class="haut"><button onclick="envoyer({type:'mois', delta:-1})">‹</button><b id="titre"></b>
<button onclick="envoyer({type:'mois', delta:1})">›</button></div>
<div class="grille" id="grille"></div>
<div class="bas" id="resume"></div>
<div class="bas">Clic : ½ journée → journée → présent.<br>Cliquer-glisser : journées complètes sur des jours
consécutifs ; depuis un jour absent, efface la plage.</div>
<script>
// Clic sur un jour ouvrable : cycle présent → ½ journée → journée → présent. Cliquer-glisser (dès que la souris
// quitte le jour de départ) : plage de jours consécutifs, du jour de départ au jour survolé dans l'ordre des dates
// (glisser vertical compris, réduite en revenant en arrière) ; journées complètes, sauf s'il part d'un jour absent
// toute la journée : la plage est alors effacée. Seuls les jours ouvrables de la plage comptent. L'aperçu montre l'état que donnerait le geste, et se met à jour après chaque clic
// sans mouvement de la souris.
var geste = null, survol = null, donnees = null, cases = {}, index = {};
function envoyer(o) { window.webkit.messageHandlers.claudeBudget.postMessage(o) }
function suivant(a) { return a == 0 ? 0.5 : a == 0.5 ? 1 : 0 }
function plage(a, b) { var i = index[a], k = index[b], l = [];
  if (i > k) { var t = i; i = k; k = t }
  for (; i <= k; i++) if (donnees.jours[i].ouvrable) l.push(donnees.jours[i].date);
  return l }
function apercu(d, v) { cases[d].classList.add(v == 0.5 ? 'p-demi' : v == 1 ? 'p-plein' : 'p-efface') }
function rafraichir() {
  if (!donnees) return;
  donnees.jours.forEach(function (j) { cases[j.date].classList.remove('p-demi', 'p-plein', 'p-efface', 'p-rouge') });
  if (geste && geste.glisse) plage(geste.debut, geste.fin).forEach(function (d) {
    // Effacement : pointillés rouges sur toute la plage, panneau sur les jours réellement marqués
    if (geste.valeur == 0) { cases[d].classList.add(donnees.jours[index[d]].absence > 0 ? 'p-efface' : 'p-rouge') }
    else apercu(d, 1) });
  else { var d = geste ? geste.debut : survol;
    if (d && index[d] !== undefined) { var j = donnees.jours[index[d]]; if (j.ouvrable) apercu(d, suivant(j.absence)) } }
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
      geste = { debut: j.date, fin: j.date, glisse: false, valeur: j.absence >= 1 ? 0 : 1 }; rafraichir() };
    else if (!j.weekend) e.title = 'Jour férié';
    e.onmouseenter = function () { survol = j.date;
      if (geste) { geste.fin = j.date; if (j.date != geste.debut) geste.glisse = true }
      rafraichir() };
    e.onmouseleave = function () { if (survol == j.date) survol = null; if (!geste) rafraichir() };
    g.appendChild(e);
  });
  rafraichir();
}
document.addEventListener('mouseup', function () {
  if (!geste) return;
  var g = geste; geste = null;
  if (g.glisse) { var dates = plage(g.debut, g.fin); if (dates.length) envoyer({ type: 'peindre', dates: dates, valeur: g.valeur }) }
  else envoyer({ type: 'peindre', dates: [g.debut], valeur: suivant(donnees.jours[index[g.debut]].absence) });
  rafraichir();
});
document.addEventListener('keydown', function (ev) {
  if (ev.key == 'Escape') { if (geste) { geste = null; rafraichir() } else envoyer({ type: 'fermer' }) } });
afficher(__DONNEES__);
</script></body></html>]==]

  -- Cadre de la fenêtre : sous l'élément de la barre des menus (ancre, cadre en coordonnées d'écran), centrée sur
  -- lui et gardée dans son écran ; à défaut, en haut et au centre de l'écran principal
  local function cadre(ancre, w, h)
    local ecran = ancre and hs.screen.find({ x = ancre.x + ancre.w / 2, y = ancre.y + ancre.h / 2, w = 1, h = 1 })
    ecran = (ecran or hs.screen.mainScreen()):frame()
    if not ancre then return { x = ecran.x + (ecran.w - w) / 2, y = ecran.y + 40, w = w, h = h } end
    local x = math.max(ecran.x + 4, math.min(ancre.x + ancre.w / 2 - w / 2, ecran.x + ecran.w - w - 4))
    return { x = x, y = math.max(ecran.y, ancre.y + ancre.h) + 4, w = w, h = h }
  end

  -- Focus clavier et souris : Hammerspoon activé (application en arrière-plan sinon), puis la fenêtre ; léger délai
  -- pour laisser la fenêtre apparaître
  local function focaliser()
    hs.timer.doAfter(0.05, function()
      if not fenetre then return end
      hs.focus()
      local f = fenetre:hswindow()
      if f then f:focus() end
    end)
  end

  -- fixer(dates, valeur) : enregistre l'absence (0, 0.5 ou 1) de chaque date, puis met à jour calendrier et affichage
  -- ancre : cadre de l'élément de la barre des menus d'où vient la demande (nil : position par défaut)
  function A.ouvrir(fixer, ancre)
    local w, h = 340, 430   -- mois sur six semaines compris
    if fenetre then fenetre:frame(cadre(ancre, w, h)):show():bringToFront(true); focaliser(); return end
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
    fenetre = hs.webview.new(cadre(ancre, w, h), {}, contenu)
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
    focaliser()
  end

  function A.fermer()
    if fenetre then fenetre:delete(); fenetre = nil end
  end

  return A
end

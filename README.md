# ClaudeBudget.spoon

Spoon Hammerspoon : suivi de la consommation Claude dans la barre des menus.

- **v2** : un élément de barre des menus par compte Claude. Les profils Claude Code `~/.claude` et
  `~/.claude-*` sont détectés et identifiés par leur organisation (le nom du dossier est sans importance) ;
  préférences propres à chaque compte.
- Mode déduit de l'offre du compte :
  - **Entreprise** (budget mensuel en dollars) : jauge longue = mois, jauge courte = jour (plafond du jour
    en équirépartition du disponible sur les jours ouvrés restants) ;
  - **Team** (limites de débit en pourcentage) : jauge longue = semaine glissante (repère en temps de travail),
    jauge courte = session de 5 h (repère en temps écoulé), sans plafond.
- Jauges en barres (superposées ou côte à côte), en cercles (concentriques, éventuellement inversés, ou côte à
  côte) ou en étoiles Claude ; montants à droite, sous les jauges ou dans les cercles côte à côte, affichés ou non
  (Entreprise : en dollars ou en pourcentage) ; icône Claude affichée ou non (l'icône de l'organisation reste), logos
  blancs ou colorisés (Claude sur fond orangé ; logos d'organisation en couleur : `pixid-embleme.svg`,
  `akvize-a-orange.svg` dans `icones/`).
- Couleurs selon la barre des menus (préférence sombre ou claire) ; option « Fond sombre » (pastille) pour rester
  lisible sur un fond d'écran de luminance moyenne ou sur l'écran inactif.
- Relevé via Claude Code (`get_usage`, sans appel au modèle), toutes les 60 s par compte, décalés entre comptes.
- Journée de travail jusqu'à 19 h, lundi au vendredi, jours fériés français exclus ; elle commence à la première
  action de l'utilisateur (clavier, souris, trackpad) à partir de 6 h, ou à 8 h 30 pour les jours non observés.
- Définitions des repères et des couleurs : en tête de `modes/entreprise.lua` et de `modes/team.lua`.
- Menu › Ouvrir Claude › Utilisation : là où tourne le compte (application de bureau, PWA ou onglet de navigateur,
  trouvés par l'organisation présente dans leur stockage claude.ai), sinon navigateur par défaut.
- Menu › Vérifier l'installation : Hammerspoon, Claude Code, profils et leur connexion, icônes (rapport copiable).

Un nouveau compte : `CLAUDE_CONFIG_DIR=~/.claude-<nom> claude`, puis `/login`, puis recharger le Spoon.
Organisations reconnues (nom, icône, lien vers la page Utilisation) : `config.organisations` dans `init.lua`.

## Installation

Cloné dans `~/.hammerspoon/Spoons/ClaudeBudget.spoon`, puis dans `~/.hammerspoon/init.lua` :

```lua
hs.loadSpoon("ClaudeBudget")
spoon.ClaudeBudget:start()
```

## Organisation du code

| Fichier | Rôle |
|---|---|
| `init.lua` | Orchestration : comptes, éléments de barre des menus, minuteurs, configuration |
| `comptes.lua` | Détection des profils Claude Code et de leur organisation (`claude auth status`) |
| `calendrier.lua` | Jours ouvrés, fériés, absences, fraction de journée écoulée (pur) |
| `fenetres.lua` | Règle de couleur commune à toutes les fenêtres (pur) |
| `format.lua` | Mise en forme des nombres, dates ISO 8601 (pur) |
| `modes/entreprise.lua` | Entreprise : relevé → état mémorisé → fenêtres et lignes de menu (pur) |
| `modes/team.lua` | Team : relevé → état mémorisé → fenêtres et lignes de menu (pur) |
| `releve.lua` | Appels à Claude Code (`get_usage`, commandes ponctuelles) |
| `preferences.lua` | Préférences d'affichage par compte (`~/.config/claude-budget/preferences.json`) |
| `surfaces.lua` | Surfaces claude.ai (application, PWA, onglet) et choix de celle à ouvrir |
| `diagnostic.lua` | Rapport « Vérifier l'installation » (pur) |
| `icones.lua` | Silhouettes blanches des icônes du dossier `icones/` |
| `dessin.lua` | Rendu de l'élément de la barre des menus |
| `dialogue.lua` | Fenêtre de dialogue non bloquante (reconnexion, vérification) |
| `menu.lua` | Menu déroulant et sous-menu Préférences |

Les modules marqués « pur » ne dépendent pas de Hammerspoon et se testent avec un interpréteur Lua ordinaire.

# ClaudeBudget.spoon

Spoon Hammerspoon : suivi de la consommation Claude dans la barre des menus.

- **v1.2.x** : compte Entreprise (budget mensuel en dollars). Jauge longue = mois, jauge courte = jour
  (plafond du jour en équirépartition du disponible sur les jours ouvrés restants). Barres ou cercles,
  concentriques (éventuellement inversés) ou non, montants affichés ou non.
- Relevé via Claude Code (`get_usage`, sans appel au modèle), toutes les 60 s par défaut.
- Journée de travail 8 h 30 → 19 h, lundi au vendredi, jours fériés français exclus.
- Définitions du plafond du jour et du rythme du mois : en tête de `modes/entreprise.lua`.

## Installation

Cloné dans `~/.hammerspoon/Spoons/ClaudeBudget.spoon`, puis dans `~/.hammerspoon/init.lua` :

```lua
hs.loadSpoon("ClaudeBudget")
spoon.ClaudeBudget:start()
```

## Organisation du code

| Fichier | Rôle |
|---|---|
| `init.lua` | Orchestration : démarrage, arrêt, minuteurs, configuration |
| `calendrier.lua` | Jours ouvrés, fériés, absences, fraction de journée écoulée (pur) |
| `fenetres.lua` | Règle de couleur commune à toutes les fenêtres (pur) |
| `format.lua` | Mise en forme des nombres (pur) |
| `modes/entreprise.lua` | Relevé → état mémorisé → fenêtres et lignes de menu (pur) |
| `releve.lua` | Appel à Claude Code (`get_usage`) |
| `preferences.lua` | Préférences d'affichage (`~/.config/claude-budget/preferences.json`) |
| `icones.lua` | Silhouettes blanches des icônes du dossier `icones/` |
| `dessin.lua` | Rendu de l'élément de la barre des menus |
| `menu.lua` | Menu déroulant et sous-menu Préférences |

Les modules marqués « pur » ne dépendent pas de Hammerspoon et se testent avec un interpréteur Lua ordinaire.

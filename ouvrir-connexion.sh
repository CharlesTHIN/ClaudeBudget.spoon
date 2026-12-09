#!/bin/sh
# « Navigateur » de Claude Code pendant ClaudeBudget › Reconnecter… (variable BROWSER) : reçoit l'adresse complète de
# la page de connexion (avec le retour automatique vers Claude Code) et l'ouvre dans le profil de navigateur du compte
# (CB_NAVIGATEUR, CB_PROFIL), sinon dans le navigateur par défaut. CB_TEMOIN : fichier créé pour signaler l'ouverture.
[ -n "$CB_TEMOIN" ] && : > "$CB_TEMOIN"
if [ -n "$CB_NAVIGATEUR" ] && [ -n "$CB_PROFIL" ]; then
  exec /usr/bin/open -na "$CB_NAVIGATEUR" --args --profile-directory="$CB_PROFIL" "$1"
fi
exec /usr/bin/open "$1"

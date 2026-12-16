#!/bin/bash
# Ajoute une marketplace de plugins à Claude Code, puis installe chacun de ses plugins (portée utilisateur).
# Usage : bash install-marketplace.sh <url>
# Code de sortie : 0 en cas de succès, 5 si une étape échoue.

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib/ui.sh"
. "$DIR/lib/checks.sh"
. "$DIR/lib/marketplace.sh"
ccaudit_load_brew

URL="$1"
stop_step() { # libellé message
  printf '\n%s\n' "$(ccaudit_status_line FAIL "$1 : $2")"
  exit 5
}

ccaudit_valid_url "$URL" || stop_step 'Marketplace' "URL invalide : $URL"
command -v claude >/dev/null 2>&1 || stop_step 'Marketplace' 'commande claude introuvable'
command -v node >/dev/null 2>&1 || stop_step 'Marketplace' 'commande node introuvable'

# Ajout de la marketplace (sans effet si elle est déjà déclarée).
label='Marketplace'
ccaudit_step_progress "$label" 0 2 'ajout'
IFS='|' read -r outcome message name <<EOF
$(ccaudit_cli_outcome "$(claude plugin marketplace add "$URL" --json 2>&1)")
EOF
[ "$outcome" = ok ] && [ -n "$name" ] || stop_step "$label" "ajout impossible : $message"

ccaudit_step_progress "$label" 1 2 'lecture des plugins'
plugins="$(ccaudit_marketplace_plugins "$(claude plugin list --available --json 2>/dev/null)" "$name")"
count=$(printf '%s\n' "$plugins" | grep -c .)
[ "$count" -gt 0 ] || stop_step "$label" "aucun plugin trouvé dans $name"
ccaudit_step_progress "$label" 2 2 "$name : $count plugins"

# Installation de chaque plugin.
for id in $plugins; do
  short="${id%@*}"
  ccaudit_step_progress "$short" 0 1 'installation'
  IFS='|' read -r outcome message _ <<EOF
$(ccaudit_cli_outcome "$(claude plugin install "$id" --json -y 2>&1)")
EOF
  [ "$outcome" = ok ] || stop_step "$short" "$message"
  case "$message" in *'already installed'*) note='déjà présent' ;; *) note='installé' ;; esac
  ccaudit_step_progress "$short" 1 1 "$note"
done
exit 0

#!/bin/bash
# Installe Git, Git Credential Manager, Azure CLI, Node.js et Claude Code CLI par Homebrew,
# puis l'extension azure-devops d'Azure CLI.
# Usage : bash install-outils.sh <organisation>
# Code de sortie : 0 en cas de succès, 2 si une étape échoue.

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib/ui.sh"
. "$DIR/lib/checks.sh"

ORGANIZATION="$1"
[ -n "$ORGANIZATION" ] || { echo "Usage : $0 <organisation>"; exit 2; }
ccaudit_load_brew

stop_step() { # libellé message
  printf '\n%s\n' "$(ccaudit_status_line FAIL "$1 : $2")"
  exit 2
}

# libellé | commande de détection | paquet Homebrew (--cask pour une application)
TOOLS='Git|git|git
Git Credential Manager|gcm|--cask git-credential-manager
Azure CLI|az|azure-cli
Node.js|node|node
Claude Code CLI|claude|--cask claude-code'

while IFS='|' read -r label cmd pkg; do
  ccaudit_step_progress "$label" 0 3 'détection'
  version="$(ccaudit_get_tool_version "$cmd")"
  if [ -n "$version" ]; then ccaudit_step_progress "$label" 3 3 'déjà présent'; continue; fi
  ccaudit_step_progress "$label" 1 3 'installation'
  # shellcheck disable=SC2086
  brew install --quiet $pkg >/dev/null 2>&1 < /dev/null
  code=$?
  ccaudit_load_brew; hash -r
  # brew peut échouer alors que l'outil est présent : seul l'outil qui ne répond pas arrête le script.
  version="$(ccaudit_get_tool_version "$cmd")"
  ccaudit_step_progress "$label" 2 3 'vérification'
  [ -n "$version" ] || stop_step "$label" "brew install $pkg a échoué (code $code)"
  ccaudit_step_progress "$label" 3 3 "$version"
done <<EOF
$TOOLS
EOF

label='Extension devops'
ccaudit_step_progress "$label" 0 2 "ajout de l'extension"
az extension add --name azure-devops --only-show-errors >/dev/null 2>&1 || stop_step "$label" 'az extension add --name azure-devops a échoué'
ccaudit_step_progress "$label" 1 2 "configuration de l'organisation"
az devops configure --defaults "organization=https://dev.azure.com/$ORGANIZATION" >/dev/null 2>&1 || stop_step "$label" 'az devops configure a échoué'
ccaudit_step_progress "$label" 2 2 "$(az extension show --name azure-devops --query version -o tsv 2>/dev/null)"
exit 0

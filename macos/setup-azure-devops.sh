#!/bin/bash
# Script chapeau (macOS) : contrôle le poste, installe les outils, configure Git, teste l'accès à
# Azure DevOps, puis installe une marketplace de plugins Claude Code et tous ses plugins.
# Le code d'installation, demandé au début, ouvre le bloc chiffré de paramètres qui lui correspond
# (commons/configurations.txt) : organisation Azure DevOps et URL de la marketplace.
#
# Options :
#   --check-only            contrôles seuls, sans rien installer
#   --dry-run               contrôles et code, puis affichage des actions sans les exécuter
#   --organization <nom>    remplace l'organisation déchiffrée (le code n'est plus demandé si l'URL est aussi fournie)
#   --marketplace-url <url> remplace l'URL déchiffrée
#   --install-code <code>   code fourni sans saisie (tests)
# Codes de sortie : 0 succès, 1 prérequis bloquant, 2 échec d'installation, 3 échec d'accès,
# 5 échec de la marketplace, 6 code d'installation incorrect.

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib/ui.sh"
. "$DIR/lib/checks.sh"
. "$DIR/lib/secret.sh"
. "$DIR/lib/marketplace.sh"

# Blocs chiffrés de paramètres, communs à Windows et macOS : un bloc par configuration.
CONFIGURATION_FILE="$DIR/../commons/configurations.txt"

CHECK_ONLY="${CCAUDIT_CHECKONLY:-0}"; DRY_RUN="${CCAUDIT_DRYRUN:-0}"
ORGANIZATION="${CCAUDIT_ORG:-}"; MARKETPLACE_URL="${CCAUDIT_MARKETPLACE:-}"; INSTALL_CODE=''
while [ $# -gt 0 ]; do
  case "$1" in
    --check-only) CHECK_ONLY=1 ;;
    --dry-run) DRY_RUN=1 ;;
    --organization) ORGANIZATION="$2"; shift ;;
    --marketplace-url) MARKETPLACE_URL="$2"; shift ;;
    --install-code) INSTALL_CODE="$2"; shift ;;
    *) echo "Option inconnue : $1"; exit 1 ;;
  esac
  shift
done

HOSTS='dev.azure.com login.microsoftonline.com github.com formulae.brew.sh'
SECONDS=0

finish() { # code titre [détail...]
  local code="$1"; shift
  local title="$1"; shift
  printf '\n'
  ccaudit_conclusion "$title" "$SECONDS" "$@"
  exit "$code"
}
finish_failure() { # code étape marche_à_suivre
  finish "$1" 'POSTE NON PRÊT' "Étape en échec : $2" "Marche à suivre : $3" "Code de sortie : $1"
}

ccaudit_load_brew
ccaudit_banner 1.0.0
printf '\n'

# --- Code d'installation : ouvre le bloc chiffré de paramètres qui lui correspond ---
if [ "$CHECK_ONLY" != 1 ] && { [ -z "$ORGANIZATION" ] || [ -z "$MARKETPLACE_URL" ]; }; then
  config=''; attempt=1
  while [ $attempt -le 3 ] && [ -z "$config" ]; do
    if [ -n "$INSTALL_CODE" ]; then code="$INSTALL_CODE"; INSTALL_CODE=''; attempt=3
    else
      # Lecture sur le terminal : fonctionne aussi quand le script arrive par un tube.
      printf "Code d'installation : " > /dev/tty
      IFS= read -r -s code < /dev/tty; printf '\n' > /dev/tty
    fi
    # Les actions crypto s'affichent au fil de l'eau (sortie d'erreur).
    config="$(ccaudit_find_configuration "$CONFIGURATION_FILE" "$code")"
    code=''
    [ -n "$config" ] || { ccaudit_status_line WARN "Code d'installation incorrect ($attempt/3)"; printf '\n'; }
    attempt=$((attempt + 1))
  done
  if [ -z "$config" ]; then
    printf '\n'; ccaudit_status_line FAIL 'Le code saisi ne correspond à aucun bloc chiffré de paramètres'; printf '\n'
    finish_failure 6 "Code d'installation" "Demander le code d'installation à l'administrateur, puis relancer."
  fi
  IFS='|' read -r cfg_index cfg_count cfg_org cfg_url <<CFG
$config
CFG
  [ -n "$ORGANIZATION" ] || ORGANIZATION="$cfg_org"
  [ -n "$MARKETPLACE_URL" ] || MARKETPLACE_URL="$cfg_url"
  ccaudit_status_line OK "Code d'installation accepté : configuration $cfg_index/$cfg_count"; printf '\n\n'
fi

# --- [1/5] Vérification des prérequis ---
echo '[1/5] Vérification des prérequis'
CHECKS='macos brew network admin disk tool:Git:git tool:Git_Credential_Manager:gcm tool:Azure_CLI:az tool:Node.js:node tool:Claude_Code_CLI:claude'
total=0; for c in $CHECKS; do total=$((total + 1)); done
i=0; ok=0; warn=0; fail=0; first_fail=-1; first_remedy=''
for c in $CHECKS; do
  case "$c" in
    macos)   r="$(ccaudit_test_macos_version "$(ccaudit_get_macos_version)")" ;;
    brew)    r="$(ccaudit_test_brew "$(ccaudit_get_brew_version)")" ;;
    network) set --; for h in $HOSTS; do set -- "$@" "$h=$(ccaudit_host_reachable "$h")"; done
             r="$(ccaudit_test_network "$@")" ;;
    admin)   r="$(ccaudit_test_admin "$(ccaudit_get_is_admin)")" ;;
    disk)    r="$(ccaudit_test_disk "$(ccaudit_get_free_kb)")" ;;
    tool:*)  name="$(echo "$c" | cut -d: -f2 | tr '_' ' ')"; cmd="${c##*:}"
             r="$(ccaudit_test_tool "$name" "$(ccaudit_get_tool_version "$cmd")")" ;;
  esac
  status="${r%%|*}"; rest="${r#*|}"; message="${rest%%|*}"; remedy="${rest#*|}"
  printf '\r%-100s\r' ''
  ccaudit_status_line "$status" "$message"; printf '\n'
  case "$status" in
    OK) ok=$((ok + 1)) ;;
    WARN) warn=$((warn + 1)) ;;
    FAIL) fail=$((fail + 1)); printf '          -> %s\n' "$remedy"
          if [ $first_fail -lt 0 ]; then first_fail=$i; first_remedy="$remedy"; fi ;;
  esac
  i=$((i + 1))
  [ $i -lt $total ] && printf '  %s' "$(ccaudit_progress_bar $i $total)"
done
plural() { if [ "$1" -gt 1 ]; then echo "$1 $2s"; else echo "$1 $2"; fi; }
if [ $fail -gt 0 ]; then
  s=''; [ $fail -gt 1 ] && s='s'
  printf '  %s   ARRÊT : %s bloquant%s\n' "$(ccaudit_progress_bar $first_fail $total)" "$(plural $fail échec)" "$s"
  finish_failure 1 'Vérification des prérequis' "$first_remedy"
fi
printf '  %s   %d OK, %s, 0 échec\n' "$(ccaudit_progress_bar 1 1)" $ok "$(plural $warn avertissement)"

if [ "$CHECK_ONLY" = 1 ]; then
  finish 0 'CONTRÔLES RÉUSSIS' "Mode contrôle seul : rien n'a été installé."
fi

if [ "$DRY_RUN" = 1 ]; then
  info() { ccaudit_status_line INFO "à exécuter : $1"; printf '\n'; }
  printf '\n[2/5] Installation des outils\n'
  info 'brew install git azure-cli node ; brew install --cask git-credential-manager claude-code (outils absents seulement)'
  info 'az extension add --name azure-devops'
  info "az devops configure --defaults organization=https://dev.azure.com/$ORGANIZATION"
  printf '\n[3/5] Configuration de Git\n'
  info 'git credential-manager configure ; credential.azreposCredentialType oauth'
  info "git credential-manager erase (identifiant enregistré pour $ORGANIZATION)"
  printf "\n[4/5] Connexion et test d'accès\n"
  info 'az login --allow-no-subscriptions'
  info 'az devops project list'
  printf '\n[5/5] Marketplace de plugins\n'
  info "claude plugin marketplace add $MARKETPLACE_URL"
  info 'claude plugin install <plugin>@<marketplace> -y (chaque plugin)'
  finish 0 'SIMULATION TERMINÉE' "Organisation : https://dev.azure.com/$ORGANIZATION" "Marketplace : $MARKETPLACE_URL" "Mode simulation : rien n'a été installé ni modifié."
fi

# --- [2/5] Installation des outils ---
printf '\n[2/5] Installation des outils\n'
bash "$DIR/install-outils.sh" "$ORGANIZATION" ||
  finish_failure 2 'Installation des outils' 'Corriger la cause indiquée par la ligne [FAIL] ci-dessus, puis relancer.'
ccaudit_load_brew; hash -r

# --- [3/5] Configuration de Git ---
printf '\n[3/5] Configuration de Git\n'
bash "$DIR/configure-git-azure-devops.sh" "$ORGANIZATION"

# --- [4/5] Connexion et test d'accès ---
printf "\n[4/5] Connexion et test d'accès\n"
# --allow-no-subscriptions : un compte Azure DevOps n'a souvent aucun abonnement Azure.
az login --allow-no-subscriptions --only-show-errors >/dev/null
projects=$(az devops project list --query 'value[].name' -o tsv 2>/dev/null | grep -c .)
if [ "${projects:-0}" -eq 0 ]; then
  ccaudit_status_line FAIL "Accès à $ORGANIZATION impossible"; printf '\n'
  finish_failure 3 "Connexion et test d'accès" "Vérifier le compte utilisé par az login et ses droits sur $ORGANIZATION."
fi
ccaudit_status_line OK "Accès à $ORGANIZATION : $projects projets visibles"; printf '\n'

# --- [5/5] Marketplace de plugins ---
printf '\n[5/5] Marketplace de plugins\n'
bash "$DIR/install-marketplace.sh" "$MARKETPLACE_URL" ||
  finish_failure 5 'Marketplace de plugins' "Vérifier l'URL et l'accès Git au dépôt de la marketplace, puis relancer."
mk_name="$(ccaudit_marketplace_name "$(claude plugin marketplace list --json 2>/dev/null)" "$MARKETPLACE_URL")"
mk_count=$(ccaudit_marketplace_plugins "$(claude plugin list --available --json 2>/dev/null)" "$mk_name" installed | grep -c .)

versions="Git $(ccaudit_get_tool_version git) · Azure CLI $(ccaudit_get_tool_version az) · Node.js $(ccaudit_get_tool_version node) · Claude Code $(ccaudit_get_tool_version claude) · azure-devops $(az extension show --name azure-devops --query version -o tsv 2>/dev/null)"
finish 0 'POSTE PRÊT' "$versions" "Organisation : https://dev.azure.com/$ORGANIZATION" "Marketplace : $mk_name ($mk_count plugins installés)" 'Suite : quitter puis relancer Claude Desktop pour charger les plugins.'

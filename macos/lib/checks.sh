# Contrôles des prérequis d'un poste macOS. Compatible bash 3.2. À sourcer.
# Les fonctions ccaudit_test_* reçoivent la mesure et écrivent « STATUT|Message|Marche à suivre ».
# Les collecteurs ccaudit_get_* interrogent le poste.

ccaudit_test_macos_version() { # version (ex. 14.5)
  local major="${1%%.*}"
  if [ "${major:-0}" -ge 13 ] 2>/dev/null; then echo "OK|macOS $1|"
  else echo "FAIL|macOS $1 : 13 (Ventura) minimum requis|Mettre à jour macOS, puis relancer."; fi
}

ccaudit_test_brew() { # sortie de « brew --version » (vide si absent)
  if [ -n "$1" ]; then echo "OK|${1%%$'\n'*}|"
  else echo 'FAIL|Homebrew introuvable|Installer Homebrew (https://brew.sh), puis relancer.'; fi
}

ccaudit_test_network() { # hôte=1|0 ...
  local down='' all='' kv
  for kv in "$@"; do
    all="$all, ${kv%%=*}"
    [ "${kv##*=}" = 1 ] || down="$down, ${kv%%=*}"
  done
  if [ -n "$down" ]; then echo "FAIL|Réseau : injoignable(s) ${down#, }|Vérifier la connexion, le proxy ou le VPN, puis relancer."
  else echo "OK|Réseau : ${all#, }|"; fi
}

ccaudit_test_admin() { # 1 si administrateur
  if [ "$1" = 1 ]; then echo 'OK|Compte administrateur|'
  else echo "WARN|Compte non administrateur : certaines installations demanderont un mot de passe administrateur|"; fi
}

ccaudit_test_disk() { # espace libre en Ko
  local go=$(($1 / 1048576))
  if [ "$1" -ge 2097152 ]; then echo "OK|Espace disque : $go Go libres|"
  else echo "WARN|Espace disque : $go Go libres, 2 Go conseillés|"; fi
}

ccaudit_test_tool() { # nom version
  if [ -n "$2" ]; then echo "INFO|$1 $2 déjà installé : étape sautée|"
  else echo "INFO|$1 absent : sera installé|"; fi
}

# --- Collecteurs ---

ccaudit_get_macos_version() { sw_vers -productVersion 2>/dev/null; }
ccaudit_get_brew_version() { command -v brew >/dev/null 2>&1 && brew --version 2>/dev/null | head -1; }
ccaudit_get_is_admin() { if id -Gn 2>/dev/null | tr ' ' '\n' | grep -qx admin; then echo 1; else echo 0; fi; }
ccaudit_get_free_kb() { df -k / | awk 'NR==2 { print $4 }'; }
ccaudit_host_reachable() { # hôte
  if curl -s -o /dev/null --connect-timeout 3 --max-time 5 "https://$1"; then echo 1; else echo 0; fi
}

ccaudit_get_tool_version() { # git|az|node|claude|gcm
  case "$1" in
    git)    command -v git >/dev/null 2>&1 && git --version 2>/dev/null | awk '{ print $3 }' ;;
    az)     command -v az >/dev/null 2>&1 && az version --query '"azure-cli"' -o tsv 2>/dev/null ;;
    node)   command -v node >/dev/null 2>&1 && node --version 2>/dev/null | sed 's/^v//' ;;
    claude) command -v claude >/dev/null 2>&1 && claude --version 2>/dev/null | awk '{ print $1 }' ;;
    gcm)    command -v git-credential-manager >/dev/null 2>&1 && git-credential-manager --version 2>/dev/null | awk '{ print $1 }' | cut -d+ -f1 ;;
  esac
  return 0
}

# Rend Homebrew disponible dans la session (Apple Silicon : /opt/homebrew, Intel : /usr/local).
ccaudit_load_brew() {
  local b
  for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then eval "$("$b" shellenv)"; return 0; fi
  done
  return 1
}

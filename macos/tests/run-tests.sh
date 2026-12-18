#!/bin/bash
# Tests des bibliothèques macOS (bash 3.2 compatible). Lancement : bash macos/tests/run-tests.sh
# Code de sortie : 0 si tous les tests passent.

DIR="$(cd "$(dirname "$0")/.." && pwd)"
. "$DIR/lib/ui.sh"
. "$DIR/lib/checks.sh"
. "$DIR/lib/secret.sh"
. "$DIR/lib/marketplace.sh"

PASS=0; FAIL=0
assert_eq() { # nom attendu obtenu
  if [ "$2" = "$3" ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); printf '[-] %s\n    attendu : [%s]\n    obtenu  : [%s]\n' "$1" "$2" "$3"; fi
}
repeat() { local i=0 s=''; while [ $i -lt "$2" ]; do s="$s$1"; i=$((i + 1)); done; printf '%s' "$s"; }

# --- ui.sh ---
assert_eq 'barre 50 %'  "[$(repeat '▒' 15)$(repeat '·' 15)]  50%" "$(ccaudit_progress_bar 1 2)"
assert_eq 'barre 0 %'   "[$(repeat '·' 30)]   0%" "$(ccaudit_progress_bar 0 3)"
assert_eq 'barre 100 %' "[$(repeat '▒' 30)] 100%" "$(ccaudit_progress_bar 3 3)"
assert_eq 'total 0'     "[$(repeat '▒' 30)] 100%" "$(ccaudit_progress_bar 0 0)"
assert_eq 'plafond'     "[$(repeat '▒' 30)] 100%" "$(ccaudit_progress_bar 5 3)"
assert_eq 'arrondi 1/3' "[$(repeat '▒' 10)$(repeat '·' 20)]  33%" "$(ccaudit_progress_bar 1 3)"
assert_eq 'statut OK'   '  [OK]    x' "$(ccaudit_status_line OK x)"
assert_eq 'statut WARN' '  [WARN]  x' "$(ccaudit_status_line WARN x)"
assert_eq 'ligne etape' "  Git $(repeat '.' 18) [$(repeat '▒' 30)] 100%   déjà présent" "$(ccaudit_step_line Git 1 1 'déjà présent')"
assert_eq 'duree s'     '12 s' "$(ccaudit_duration 12)"
assert_eq 'duree min'   '4 min 12 s' "$(ccaudit_duration 252)"
CONC="$(ccaudit_conclusion 'POSTE PRÊT' 252 'Ligne A' 'Ligne B')"
assert_eq 'conclusion regle'  "$(repeat '=' 78)" "$(printf '%s\n' "$CONC" | sed -n 1p)"
assert_eq 'conclusion titre'  "  POSTE PRÊT$(repeat ' ' 48)Durée : 4 min 12 s" "$(printf '%s\n' "$CONC" | sed -n 2p)"
assert_eq 'conclusion detail' '  Ligne A' "$(printf '%s\n' "$CONC" | sed -n 3p)"
assert_eq 'conclusion lignes' '5' "$(printf '%s\n' "$CONC" | wc -l | tr -d ' ')"
assert_eq 'banniere lignes'   '8' "$(ccaudit_banner 1.0.0 | wc -l | tr -d ' ')"
assert_eq 'banniere macOS'    '1' "$(ccaudit_banner 1.0.0 | grep -c 'macOS')"
assert_eq 'banniere CC'       '  ___   ___' "$(ccaudit_banner 1.0.0 | sed -n 2p)"
assert_eq 'banniere titre'    ' \___| \___|   cli desktop configuration' "$(ccaudit_banner 1.0.0 | sed -n 5p)"

# --- checks.sh ---
assert_eq 'macOS 14 OK'    'OK'   "$(ccaudit_test_macos_version 14.5 | cut -d'|' -f1)"
assert_eq 'macOS 12 FAIL'  'FAIL' "$(ccaudit_test_macos_version 12.7 | cut -d'|' -f1)"
assert_eq 'brew absent'    'FAIL' "$(ccaudit_test_brew '' | cut -d'|' -f1)"
assert_eq 'brew present'   'OK'   "$(ccaudit_test_brew 'Homebrew 4.4.0' | cut -d'|' -f1)"
assert_eq 'reseau ko'      'FAIL' "$(ccaudit_test_network 'dev.azure.com=1' 'github.com=0' | cut -d'|' -f1)"
assert_eq 'reseau nomme'   '1'    "$(ccaudit_test_network 'dev.azure.com=1' 'github.com=0' | grep -c 'github.com')"
assert_eq 'reseau ok'      'OK'   "$(ccaudit_test_network 'dev.azure.com=1' 'github.com=1' | cut -d'|' -f1)"
assert_eq 'admin absent'   'WARN' "$(ccaudit_test_admin 0 | cut -d'|' -f1)"
assert_eq 'disque 1 Go'    'WARN' "$(ccaudit_test_disk 1048576 | cut -d'|' -f1)"
assert_eq 'disque 2 Go'    'OK'   "$(ccaudit_test_disk 2097152 | cut -d'|' -f1)"
assert_eq 'outil absent'   'INFO|Git absent : sera installé|' "$(ccaudit_test_tool Git '')"
assert_eq 'outil present'  'INFO|Git 2.47.1 déjà installé : étape sautée|' "$(ccaudit_test_tool Git 2.47.1)"

# --- secret.sh (charge produite par le module Windows : même format) ---
VECTOR='v1:Vk5VZjHp1gqfCBqY+S3mlQ==:BxW6u0EbxcFmmT3J6r3gSQ==:YootIU+xCCIZ9IMpPZo5YyasoQmJM29dTdnC/NGnNyk=:ogxnzw67Rb+CzIMT+Td6Xf5+o5YwrY3T7YlEuqp9WxE='
assert_eq 'dechiffre charge Windows' 'Organisation-Exemple dépôt' "$(ccaudit_unprotect "$VECTOR" 'code-de-test')"
assert_eq 'mauvais code'             '' "$(ccaudit_unprotect "$VECTOR" 'mauvais' 2>/dev/null)"
ccaudit_unprotect "$VECTOR" 'mauvais' >/dev/null 2>&1; assert_eq 'mauvais code : retour 1' '1' "$?"
assert_eq 'charge mal formee'        '' "$(ccaudit_unprotect 'pas-une-charge' 'code-de-test' 2>/dev/null)"

# --- secret.sh : blocs de configuration (produits par le module Windows) ---
CFG="${TMPDIR:-/tmp}/cc-audit-test-config.txt"
cat > "$CFG" <<'BLOCS'
# commentaire

v1:wMFNAuYjYOUYjnWS1z4DEA==:400ohyOA5DxhqcIf6Lf1PA==:GLbbl932hrp0kUoDExBEGOIFRSG1Ngyr9Znthz3/MMkmOTqrXoJug0PDVJQNOmhfroS7QmEoHG29MdvtiY3rIa2/OVbcApIk+nhWEGCPZ6c=:1GAXFnzBh/6if3Q0lG7swCo1zV0ahKYgO+sjAmfOWQM=
  v1:jfLSnPFO31q2i7lchuycAw==:cGS4dk8DhWr3W9hoKgbMGg==:sr5IKoBfamre2EhbzJUFjV/oityB9alzw0ayk8TvEdG6LTFlH1AnjabPcr9fexf2QUoCYFa7qYZiLX2/oBAdLNNeVmAO51SH05R+vuyyR34=:3z0ukAZlfB9crzFXzgkJlCKwWIkudg4bFAU+BG9TMOU=
BLOCS
assert_eq 'blocs lus (commentaires ignores)' '2' "$(ccaudit_read_blocks "$CFG" | grep -c .)"
assert_eq 'configuration du 2e bloc' '2|2|OrgB|https://dev.azure.com/OrgB/P/_git/M' "$(ccaudit_find_configuration "$CFG" code-b 2>/dev/null)"
STEPS="$(ccaudit_find_configuration "$CFG" code-b 2>&1 >/dev/null | sed 's/ *\.* *\(OK\|échec\)$/ \1/')"
assert_eq 'actions crypto affichees' 'Bloc 1/2 : dérivation de la clé (PBKDF2-SHA256, 200 000 itérations) OK
Bloc 1/2 : vérification de l'"'"'intégrité (HMAC-SHA256) échec
Bloc 2/2 : dérivation de la clé (PBKDF2-SHA256, 200 000 itérations) OK
Bloc 2/2 : vérification de l'"'"'intégrité (HMAC-SHA256) OK
Bloc 2/2 : déchiffrement (AES-256-CBC) OK' "$(printf '%s\n' "$STEPS" | sed 's/^ *//')"
ccaudit_find_configuration "$CFG" aucun >/dev/null 2>&1; assert_eq 'aucun bloc : retour 1' '1' "$?"
rm -f "$CFG"

# --- marketplace.sh ---
LIST='{"installed":[{"id":"doc@exemple-skills"},{"id":"sp@officiel"}],"available":[{"pluginId":"qa@exemple-skills","marketplaceName":"exemple-skills"}]}'
MKS='[{"name":"officiel","source":"github"},{"name":"exemple-skills","source":"git","url":"https://dev.azure.com/Org/Projet/_git/Depot"}]'
assert_eq 'plugins de la marketplace' 'doc@exemple-skills qa@exemple-skills' "$(ccaudit_marketplace_plugins "$LIST" exemple-skills | tr '\n' ' ' | sed 's/ $//')"
assert_eq 'plugins installes seuls'   'doc@exemple-skills' "$(ccaudit_marketplace_plugins "$LIST" exemple-skills installed | tr '\n' ' ' | sed 's/ $//')"
assert_eq 'nom par URL'               'exemple-skills' "$(ccaudit_marketplace_name "$MKS" 'https://dev.azure.com/org/Projet/_git/Depot/')"
assert_eq 'URL inconnue'              '' "$(ccaudit_marketplace_name "$MKS" 'https://exemple.com/x')"
assert_eq 'resultat CLI ok'           'ok|done|m' "$(ccaudit_cli_outcome "$(printf 'bruit\n{"outcome":"ok","message":"done","marketplace":"m"}')")"
assert_eq 'resultat CLI sans JSON'    'error' "$(ccaudit_cli_outcome 'Error: boom' | cut -d'|' -f1)"
assert_eq 'URL https acceptee'        '0' "$(ccaudit_valid_url 'https://dev.azure.com/x'; echo $?)"
assert_eq 'URL http refusee'          '1' "$(ccaudit_valid_url 'http://dev.azure.com/x'; echo $?)"

printf 'Passed: %d Failed: %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]

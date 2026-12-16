# Affichage commun aux scripts CC Audit (macOS) : bannière, lignes de statut, barres en damier, conclusion.
# Compatible bash 3.2 (version livrée avec macOS). À sourcer.

CCAUDIT_FILLED='▒'
CCAUDIT_EMPTY='·'
CCAUDIT_LABEL_WIDTH=22

# Longueur en caractères (et non en octets), quelle que soit la locale.
ccaudit_len() { perl -CSA -e 'print length($ARGV[0])' "$1"; }

ccaudit_repeat() { # texte nombre
  local i=0 s=''
  while [ "$i" -lt "$2" ]; do s="$s$1"; i=$((i + 1)); done
  printf '%s' "$s"
}

ccaudit_banner() { # version
  local rule tag sub pad
  rule="$(ccaudit_repeat '=' 78)"
  sub='  macOS'; tag="v$1"
  pad=$((78 - ${#sub} - ${#tag}))
  printf '%s\n' "$rule"
  printf '%s\n' '  ___   ___       _    _   _  ___   ___  _____'
  printf '%s\n' ' / __| / __|     /_\  | | | ||   \ |_ _||_   _|'
  printf '%s\n' '| (__ | (__     / _ \ | |_| || |) | | |   | |'
  printf '%s\n' ' \___| \___|   /_/ \_\ \___/ |___/ |___|  |_|'
  printf '\n'
  printf '%s%s%s\n' "$sub" "$(ccaudit_repeat ' ' "$pad")" "$tag"
  printf '%s\n' "$rule"
}

ccaudit_progress_bar() { # fait total [largeur]
  local done_n="$1" total="$2" width="${3:-30}" cells pct
  if [ "$total" -le 0 ] || [ "$done_n" -ge "$total" ]; then cells=$width; pct=100
  else
    [ "$done_n" -lt 0 ] && done_n=0
    cells=$((width * done_n / total)); pct=$((100 * done_n / total))
  fi
  printf '[%s%s] %3d%%' "$(ccaudit_repeat "$CCAUDIT_FILLED" "$cells")" "$(ccaudit_repeat "$CCAUDIT_EMPTY" $((width - cells)))" "$pct"
}

ccaudit_status_line() { # statut message
  printf '  %-8s%s' "[$1]" "$2"
}

ccaudit_step_line() { # libellé fait total note
  local head="$1 " line
  while [ "${#head}" -lt "$CCAUDIT_LABEL_WIDTH" ]; do head="$head."; done
  line="  $head $(ccaudit_progress_bar "$2" "$3")   $4"
  printf '%s' "${line%"${line##*[! ]}"}"
}

ccaudit_step_progress() { # libellé fait total note : réécrit la ligne en place
  printf '\r%-100s' "$(ccaudit_step_line "$@")"
  [ "$2" -ge "$3" ] && printf '\n'
  return 0
}

ccaudit_duration() { # secondes
  if [ "$1" -lt 60 ]; then printf '%d s' "$1"; else printf '%d min %d s' $(($1 / 60)) $(($1 % 60)); fi
}

ccaudit_conclusion() { # titre secondes [détail...]
  local title="  $1" right pad rule
  right="Durée : $(ccaudit_duration "$2")"; shift 2
  rule="$(ccaudit_repeat '=' 78)"
  pad=$((78 - $(ccaudit_len "$title") - $(ccaudit_len "$right")))
  [ "$pad" -lt 1 ] && pad=1
  printf '%s\n%s%s%s\n' "$rule" "$title" "$(ccaudit_repeat ' ' "$pad")" "$right"
  for d in "$@"; do printf '  %s\n' "$d"; done
  printf '%s\n' "$rule"
}

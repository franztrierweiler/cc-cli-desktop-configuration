# Déchiffrement des blocs de paramètres par le code d'installation. Compatible bash 3.2. À sourcer.
# Même format que windows/lib/CcAuditSecret.psm1 : v1:<sel>:<iv>:<chiffré>:<hmac> en Base64,
# clé dérivée par PBKDF2-SHA256 (200 000 itérations, 64 octets : chiffrement puis HMAC),
# AES-256-CBC, HMAC-SHA256 sur sel + iv + chiffré.
# Nécessite ui.sh (ccaudit_len), à sourcer avant.
# PBKDF2, HMAC et JSON sont traités par perl (Digest::SHA, JSON::PP, livrés avec macOS), AES par openssl.

# Dérivation PBKDF2 puis vérification HMAC : écrit « clé_hex iv_hex chiffré_b64 », retour 1 si le code
# est faux ou la charge mal formée. Le code passe par l'environnement, jamais par la ligne de commande.
ccaudit_derive_verify() { # charge code
  CCAUDIT_P="$1" CCAUDIT_C="$2" perl -MDigest::SHA=hmac_sha256 -MMIME::Base64 -e '
    my @p = split /:/, $ENV{CCAUDIT_P};
    exit 1 unless @p == 5 && $p[0] eq "v1";
    my ($salt, $iv, $cipher, $mac) = map { decode_base64($_) } @p[1..4];
    my ($code, $out) = ($ENV{CCAUDIT_C}, "");
    for (my $i = 1; length($out) < 64; $i++) {
      my $u = hmac_sha256($salt . pack("N", $i), $code); my $t = $u;
      for (2 .. 200000) { $u = hmac_sha256($u, $code); $t ^= $u; }
      $out .= $t;
    }
    my ($enc, $mk) = (substr($out, 0, 32), substr($out, 32, 32));
    my $exp = hmac_sha256($salt . $iv . $cipher, $mk);
    my $d = length($exp) ^ length($mac);
    $d |= ord(substr($exp, $_, 1)) ^ ord(substr($mac, $_, 1)) for 0 .. length($exp) - 1;
    exit 1 if $d;
    print unpack("H*", $enc), " ", unpack("H*", $iv), " ", $p[3];
  ' 2>/dev/null
}

ccaudit_decrypt_aes() { # clé_hex iv_hex chiffré_b64
  printf '%s' "$3" | openssl enc -d -aes-256-cbc -a -A -K "$1" -iv "$2" 2>/dev/null
}

ccaudit_unprotect() { # charge code → texte ; retour 1 si code faux ou charge invalide
  local keys
  keys="$(ccaudit_derive_verify "$1" "$2")" && [ -n "$keys" ] || return 1
  set -- $keys
  ccaudit_decrypt_aes "$1" "$2" "$3" || return 1
}

ccaudit_read_blocks() { # fichier : un bloc par ligne, sans commentaires ni lignes vides
  sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$1" | grep -v '^#' | grep .
}

# Affiche sur la sortie d'erreur l'action crypto en cours, puis son résultat sur la même ligne.
ccaudit_crypto_step_start() { # n° nombre libellé
  local text="  Bloc $1/$2 : $3 " len
  len=$(ccaudit_len "$text")
  while [ "$len" -lt 72 ]; do text="$text."; len=$((len + 1)); done
  printf '%s' "$text" >&2
}
ccaudit_crypto_step_end() { if [ "$1" = 0 ]; then printf ' OK\n' >&2; else printf ' échec\n' >&2; fi; }

# Essaie le code sur chaque bloc ; le premier qui s'ouvre fournit la configuration.
# Écrit « n°|nombre|organisation|url » ; retour 1 si aucun bloc ne s'ouvre.
ccaudit_find_configuration() { # fichier code
  local blocks n i=0 block keys rc text
  blocks="$(ccaudit_read_blocks "$1")"
  n=$(printf '%s\n' "$blocks" | grep -c .)
  for block in $blocks; do
    i=$((i + 1))
    ccaudit_crypto_step_start $i $n 'dérivation de la clé (PBKDF2-SHA256, 200 000 itérations)'
    keys="$(ccaudit_derive_verify "$block" "$2")"; rc=$?
    ccaudit_crypto_step_end 0
    ccaudit_crypto_step_start $i $n "vérification de l'intégrité (HMAC-SHA256)"
    ccaudit_crypto_step_end $rc
    [ $rc = 0 ] || continue
    ccaudit_crypto_step_start $i $n 'déchiffrement (AES-256-CBC)'
    set -- "$1" "$2" $keys
    text="$(ccaudit_decrypt_aes "$3" "$4" "$5")"; rc=$?
    ccaudit_crypto_step_end $rc
    [ $rc = 0 ] || continue
    CCAUDIT_J="$text" perl -MJSON::PP -e '
      my $j = JSON::PP->new->decode($ENV{CCAUDIT_J});
      print join("|", $ARGV[0], $ARGV[1], $j->{organization} // "", $j->{marketplaceUrl} // "");
    ' "$i" "$n" 2>/dev/null && return 0
  done
  return 1
}

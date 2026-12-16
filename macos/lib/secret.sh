# Déchiffrement des paramètres sensibles par le code d'installation. Compatible bash 3.2. À sourcer.
# Même format que windows/lib/CcAuditSecret.psm1 : v1:<sel>:<iv>:<chiffré>:<hmac> en Base64,
# clé dérivée par PBKDF2-SHA256 (200 000 itérations, 64 octets : chiffrement puis HMAC),
# AES-256-CBC, HMAC-SHA256 sur sel + iv + chiffré.
# PBKDF2 et HMAC sont calculés par perl (Digest::SHA, livré avec macOS), AES par openssl.

ccaudit_unprotect() { # charge code → texte ; retour 1 si code faux ou charge invalide
  local keys
  # Le code passe par l'environnement, jamais par la ligne de commande (visible dans ps).
  keys="$(CCAUDIT_P="$1" CCAUDIT_C="$2" perl -MDigest::SHA=hmac_sha256 -MMIME::Base64 -e '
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
  ' 2>/dev/null)" || return 1
  [ -n "$keys" ] || return 1
  set -- $keys
  printf '%s' "$3" | openssl enc -d -aes-256-cbc -a -A -K "$1" -iv "$2" 2>/dev/null || return 1
}

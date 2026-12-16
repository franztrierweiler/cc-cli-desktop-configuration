#!/bin/bash
# Amorçage sans Git (macOS) : télécharge l'archive du dépôt depuis GitHub, l'extrait et lance le script chapeau.
# Usage, depuis Terminal :
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/macos/bootstrap.sh)"
# Variables facultatives, à définir avant la commande :
#   CCAUDIT_CHECKONLY=1  contrôles seuls     CCAUDIT_DRYRUN=1  simulation
#   CCAUDIT_ORG=<nom>    CCAUDIT_MARKETPLACE=<url>  (dispensent du code d'installation)

ZIP_URL='https://github.com/franztrierweiler/cc-cli-desktop-configuration/archive/refs/heads/main.zip'
WORK_DIR="${TMPDIR:-/tmp}/cc-audit-setup"
SETUP="$WORK_DIR/cc-cli-desktop-configuration-main/macos/setup-azure-devops.sh"

rm -rf "$WORK_DIR" && mkdir -p "$WORK_DIR" || exit 4
echo "Téléchargement de $ZIP_URL"
if ! curl -fsSL "$ZIP_URL" -o "$WORK_DIR/depot.zip" || ! unzip -q "$WORK_DIR/depot.zip" -d "$WORK_DIR"; then
  echo "  [FAIL]  Téléchargement impossible"
  echo "          -> Télécharger $ZIP_URL à la main, l'extraire, puis lancer : bash macos/setup-azure-devops.sh (voir le README)."
  exit 4
fi
if [ ! -f "$SETUP" ]; then
  echo "  [FAIL]  Script chapeau absent de l'archive : $SETUP"
  exit 4
fi
# Retire l'attribut de quarantaine posé sur les fichiers téléchargés.
xattr -dr com.apple.quarantine "$WORK_DIR" 2>/dev/null

bash "$SETUP"

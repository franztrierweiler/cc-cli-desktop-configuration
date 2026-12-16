#!/bin/bash
# Configure Git Credential Manager pour s'authentifier à Azure DevOps (OAuth, navigateur).
# Sur macOS, pas de session Windows : la première connexion ouvre le navigateur, puis l'identifiant
# est conservé dans le trousseau.
# Usage : bash configure-git-azure-devops.sh <organisation> [url d'un dépôt pour tester l'accès]

ORGANIZATION="$1"
TEST_REPO_URL="$2"
[ -n "$ORGANIZATION" ] || { echo "Usage : $0 <organisation> [url du dépôt]"; exit 2; }

# 1. Déclarer Git Credential Manager comme gestionnaire d'identifiants
git credential-manager configure >/dev/null 2>&1

# 2. Retirer l'éventuel forçage du fournisseur générique
git config --global --unset credential.https://dev.azure.com.provider 2>/dev/null

# 3. Authentification OAuth pour Azure DevOps
git config --global credential.https://dev.azure.com.useHttpPath true
git config --global credential.azreposCredentialType oauth

# 4. Effacer l'identifiant déjà enregistré pour l'organisation
printf 'protocol=https\nhost=dev.azure.com\npath=%s\n\n' "$ORGANIZATION" | git credential-manager erase 2>/dev/null

# 5. Tester : la liste des références s'affiche (le navigateur peut s'ouvrir la première fois)
if [ -n "$TEST_REPO_URL" ]; then git ls-remote "$TEST_REPO_URL"; fi
exit 0

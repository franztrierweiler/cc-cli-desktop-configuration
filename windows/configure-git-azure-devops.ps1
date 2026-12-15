# Configure Git Credential Manager pour s'authentifier à Azure DevOps
# avec la session Windows (Entra ID), sans saisie d'identifiant.

# 0. Vérifier que le poste est joint à Entra ID (les deux doivent afficher YES)
dsregcmd /status | findstr "AzureAdJoined AzureAdPrt"

# 1. Retirer l'éventuel forçage du fournisseur générique
#    (une erreur « no such section or key » veut dire qu'il n'y en avait pas)
git config --global --unset credential.https://dev.azure.com.provider

# 2. Utiliser la session Windows pour Azure DevOps
git config --global credential.https://dev.azure.com.useHttpPath true
git config --global credential.msauthUseBroker true
git config --global credential.msauthUseDefaultAccount true
git config --global credential.azreposCredentialType oauth

# 3. Effacer l'identifiant déjà enregistré
"protocol=https`nhost=dev.azure.com`npath=<organisation>`n" | git credential-manager erase

# 4. Tester : la liste des références s'affiche sans demande d'identifiant
git ls-remote https://dev.azure.com/<organisation>/<projet>/_git/<depot>

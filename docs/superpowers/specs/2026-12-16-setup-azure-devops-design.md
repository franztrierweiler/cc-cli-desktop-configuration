# Préparation d'un poste pour Azure DevOps : conception

## Intention

Préparer un poste Windows pour que Claude Code puisse :

- importer les plugins de la marketplace <entreprise> (`git clone` sur Azure DevOps) ;
- laisser les plugins <entreprise> créer des tickets (soumission de specs) dans Azure DevOps.

Les plugins créent les tickets avec `az boards` (Azure CLI et son extension `azure-devops`) et vérifient la session avec un script Node.js (`jeton-ado.cjs`). Il faut donc installer Git, Azure CLI et son extension `azure-devops`, et Node.js.

## Objectifs

- Un seul point d'entrée, qui contrôle le poste avant d'installer quoi que ce soit.
- Pouvoir relancer le script sans risque : un outil déjà présent n'est pas réinstallé.
- Un affichage lisible : une bannière, une barre de progression par phase et par étape.

## Hors périmètre

- Ajouter la marketplace dans Claude Code (`claude plugin marketplace add …`), faute d'en connaître l'URL exacte.
- Variante macOS : la règle du dépôt impose une variante pour chaque système. Je propose de la faire dans un second temps (`macos/`, avec Homebrew et sans contrôle Entra ID).

## Approche retenue

La conception est découpée en trois scripts :

| Fichier | Rôle |
|---|---|
| `windows/setup-azure-devops.ps1` | Script chapeau : bannière, contrôles, enchaînement des phases, bilan. Le paramètre `-CheckOnly` exécute les contrôles sans rien installer. |
| `windows/install-outils-azure-devops.ps1` | Installe Git, Azure CLI et Node.js LTS par `winget`, recharge le `PATH`, ajoute l'extension `azure-devops` et définit l'organisation par défaut `https://dev.azure.com/<organisation>`. |
| `windows/configure-git-azure-devops.ps1` | Script existant, inchangé : configure l'authentification Git. |

## Amorçage sans Git

Git n'est pas encore installé quand on récupère les scripts. Le dépôt est public sur GitHub, ce qui permet de s'en passer. Le script `windows/bootstrap.ps1` se lance par une seule ligne :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1 | iex"
```

Il force TLS 1.2, télécharge `https://github.com/franztrierweiler/cc-cli-desktop-configuration/archive/refs/heads/main.zip`, l'extrait dans `%TEMP%`, débloque les fichiers (`Unblock-File`) et lance `setup-azure-devops.ps1` avec `-ExecutionPolicy Bypass`. La variable d'environnement `SDDIA_CHECKONLY=1` transmet `-CheckOnly`, puisque `irm | iex` n'accepte pas d'argument.

Solution de secours, si un proxy bloque `irm` : télécharger l'archive ZIP depuis la page GitHub, l'extraire, puis lancer `windows\setup-azure-devops.ps1`. Le README décrit cette procédure.

Alternative écartée : un seul script monolithique. Elle a été écartée parce que le script de configuration Git existe déjà et doit pouvoir être lancé seul.

## Phases du script chapeau

1. **Vérification des prérequis**

   | Contrôle | Bloquant |
   |---|---|
   | Windows 10 1809 ou plus récent | Oui |
   | `winget` présent | Oui |
   | Pas de politique d'exécution `Restricted` ou `AllSigned` imposée par GPO (`MachinePolicy`, `UserPolicy`), seule capable de l'emporter sur `-ExecutionPolicy Bypass` | Oui |
   | Accès réseau à `dev.azure.com`, `login.microsoftonline.com`, `cdn.winget.microsoft.com` et `github.com` | Oui |
   | Poste joint à Entra ID (`dsregcmd`) | Oui |
   | Droits administrateur ou élévation possible | Non, avertissement |
   | Au moins 2 Go d'espace disque libre | Non, avertissement |
   | Outils déjà installés, avec leur version | Non, information |

   Un échec bloquant arrête le script et affiche la marche à suivre.
2. **Installation des outils** : appel de `install-outils-azure-devops.ps1`.
3. **Configuration de Git** : appel de `configure-git-azure-devops.ps1`.
4. **Connexion et test d'accès** : `az login`, puis `az devops project list`.

## Affichage

- Bannière ASCII « SDD-IA - AUDIT » (police figlet « small »), suivie d'un sous-titre et de la version. Dans le README, la même bannière illustre le script chapeau, dans la section Windows, avec la ligne à coller dans PowerShell.
- Préfixes `[OK]`, `[WARN]`, `[FAIL]` et `[INFO]` pour chaque contrôle.
- Barre de progression de 30 cases, avec la partie remplie en damier `▒` et la partie restante en `·`, suivie du pourcentage et d'un libellé :

  ```
    Azure CLI ............ [▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒···············]  50%   telechargement
  ```

- Le pourcentage compte les sous-tâches terminées. Il ne reflète pas la progression des téléchargements, que `winget` ne fournit pas de façon exploitable.
- Les scripts sont enregistrés en UTF-8 avec BOM pour que `▒` et `·` s'affichent dans PowerShell 5.1.

## Contraintes

- Compatibles avec Windows PowerShell 5.1, sans dépendance à PowerShell 7.
- Pas de secret dans les scripts : l'authentification passe par la session Windows et `az login`.

## Laissé au développeur

- Les identifiants `winget` exacts (`Git.Git`, `Microsoft.AzureCLI` et `OpenJS.NodeJS.LTS` sont à confirmer).
- La méthode de test réseau (`Test-NetConnection` sur le port 443 ou une requête HTTPS).
- La mise à jour du `README.md` et du `CLAUDE.md`.

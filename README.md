# cc-cli-desktop-configuration

## 🥾 [Marche rapide !](https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1)

Sous Windows, coller cette ligne dans une fenêtre PowerShell :

```powershell
irm https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1 | iex
```

![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?logo=claude&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-0078D4?logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0id2hpdGUiIGQ9Ik0wIDBoMTEuNHYxMS40SDB6TTEyLjYgMEgyNHYxMS40SDEyLjZ6TTAgMTIuNmgxMS40VjI0SDB6TTEyLjYgMTIuNkgyNFYyNEgxMi42eiIvPjwvc3ZnPg==)
![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-FCC624?logo=linux&logoColor=black)

Ensemble de configuration et d'outils pour configurer Claude Code CLI et Claude Code Desktop, sous Windows et macOS.

## Arborescence

```
.
├── commons/      Fichiers communs à tous les systèmes
│   └── configurations.txt               Blocs chiffrés de paramètres
├── linux/        Fichiers propres à Linux
├── macos/        Fichiers propres à macOS
│   ├── bootstrap.sh                     Amorçage sans Git, depuis GitHub
│   ├── setup-azure-devops.sh            Script chapeau
│   ├── install-outils.sh                Installation des outils par Homebrew
│   ├── configure-git-azure-devops.sh    Authentification Git à Azure DevOps
│   ├── install-marketplace.sh           Ajout d'une marketplace et de tous ses plugins
│   ├── lib/                             Bibliothèques d'affichage, de contrôles, de déchiffrement
│   └── tests/                           Tests (bash)
└── windows/      Fichiers propres à Windows
    ├── bootstrap.ps1                    Amorçage sans Git, depuis GitHub
    ├── setup-azure-devops.ps1           Script chapeau
    ├── install-outils-azure-devops.ps1  Installation de Git, Azure CLI, Node.js et Claude Code CLI
    ├── install-marketplace.ps1          Ajout d'une marketplace et de tous ses plugins
    ├── new-configuration.ps1            Ajout d'un bloc chiffré de paramètres (administrateur)
    ├── configure-git-azure-devops.ps1   Authentification Git à Azure DevOps
    ├── lib/                             Modules d'affichage et de contrôles
    └── tests/                           Tests Pester
```

## Configurations chiffrées

Les paramètres propres à une organisation ne figurent jamais en clair dans ce dépôt public : nom de l'organisation Azure DevOps et URL de la marketplace de plugins. Ils sont rangés dans `commons/configurations.txt`, sous forme de **blocs chiffrés**, avec un bloc par configuration. Ce fichier est commun aux scripts Windows et macOS.

### Principe

1. Chaque bloc contient une configuration complète, chiffrée avec son propre code d'installation. Le contenu en clair est un JSON : `{"organization":"…","marketplaceUrl":"…"}`.
2. Au lancement, le code saisi est essayé sur chaque bloc, dans l'ordre du fichier. Le premier bloc qui s'ouvre fournit la configuration. Un autre code ouvre donc un autre bloc, et donc d'autres paramètres.
3. Le script affiche chaque action cryptographique en cours :

   ```
     Bloc 1/2 : dérivation de la clé (PBKDF2-SHA256, 200 000 itérations) .. OK
     Bloc 1/2 : vérification de l'intégrité (HMAC-SHA256) ................. échec
     Bloc 2/2 : dérivation de la clé (PBKDF2-SHA256, 200 000 itérations) .. OK
     Bloc 2/2 : vérification de l'intégrité (HMAC-SHA256) ................. OK
     Bloc 2/2 : déchiffrement (AES-256-CBC) ............................... OK
     [OK]    Code d'installation accepté : configuration 2/2
   ```

4. Après trois codes qui n'ouvrent aucun bloc, le script affiche « Le code saisi ne correspond à aucun bloc chiffré de paramètres », puis s'arrête avec le code de sortie 6.

### Format d'un bloc

Un bloc tient sur une ligne : `v1:<sel>:<iv>:<chiffré>:<hmac>`, chaque partie étant encodée en Base64.

| Étape | Algorithme |
|---|---|
| Dérivation de la clé | PBKDF2-SHA256, 200 000 itérations, sel aléatoire de 16 octets ; 64 octets dérivés : 32 pour le chiffrement, 32 pour l'authentification |
| Chiffrement | AES-256-CBC, IV aléatoire |
| Authentification | HMAC-SHA256 sur sel + IV + chiffré. Un code faux est détecté ici, avant tout déchiffrement. |

Dans `commons/configurations.txt`, les lignes vides et les lignes qui commencent par `#` sont ignorées. Les commentaires sont lisibles par tous : ils ne doivent contenir aucune information sensible.

Chaque bloc essayé coûte une dérivation de clé, soit environ 0,3 s sous Windows et 1 à 2 s sous macOS. Au-delà d'une dizaine de configurations, la saisie d'un code faux devient lente.

### Ajouter une configuration (administrateur)

Sous Windows, depuis le dépôt :

```powershell
.\windows\new-configuration.ps1 -Organization <nom> -MarketplaceUrl <url> -Label "Configuration 3"
```

Le script demande le code sans l'afficher (12 caractères minimum). Il refuse un code qui ouvre déjà un bloc existant, puis ajoute le nouveau bloc à la fin du fichier. Le code n'est écrit nulle part : il faut le conserver hors du dépôt et le transmettre aux utilisateurs par un autre canal. Pour retirer une configuration, supprimer sa ligne.

### Configuration de démonstration

Le deuxième bloc est une configuration **fictive**, prévue pour les essais :
- code : `demo-cc-audit` ;
- organisation : `Demo-CC-Audit` ;
- marketplace : `https://dev.azure.com/Demo-CC-Audit/Demo/_git/Marketplace`.

Elle permet de tester le mode simulation sans connaître le code réel :

```powershell
.\windows\setup-azure-devops.ps1 -DryRun -InstallCode demo-cc-audit
```

```bash
bash macos/setup-azure-devops.sh --dry-run --install-code demo-cc-audit
```

## Windows

### Préparer un poste pour Azure DevOps : `windows/setup-azure-devops.ps1`

```
  ___   ___       _    _   _  ___   ___  _____
 / __| / __|     /_\  | | | ||   \ |_ _||_   _|
| (__ | (__     / _ \ | |_| || |) | | |   | |
 \___| \___|   /_/ \_\ \___/ |___/ |___|  |_|
```

Prépare le poste pour que Claude Code importe des plugins depuis une marketplace hébergée sur Azure DevOps (`git clone`) et que ces plugins créent des tickets dans Azure DevOps.

Au lancement, le script demande un **code d'installation**, fourni par l'administrateur, et le saisit sans l'afficher. Ce code ouvre l'une des configurations décrites à la section [Configurations chiffrées](#configurations-chiffrées). En mode contrôle seul, le code n'est pas demandé.

Pour se passer du code, on peut fournir ces valeurs directement :

| Information | Paramètre | Variable d'amorçage |
|---|---|---|
| Nom de l'organisation Azure DevOps (`https://dev.azure.com/<nom>`) | `-Organization` | `CCAUDIT_ORG` |
| URL du dépôt de la marketplace de plugins | `-MarketplaceUrl` | `CCAUDIT_MARKETPLACE` |

Le script se déroule en cinq phases, chacune avec sa barre de progression :

1. **Vérification des prérequis** : version de Windows, `winget`, politique d'exécution imposée par GPO, accès réseau, jonction à Entra ID, droits administrateur, espace disque et outils déjà installés. Un échec bloquant arrête le script.
2. **Installation des outils** : Git, Azure CLI avec l'extension `azure-devops`, Node.js LTS et Claude Code CLI (en complément de Claude Desktop), par `winget`. Un outil déjà présent n'est pas réinstallé.
3. **Configuration de Git** : appel de `configure-git-azure-devops.ps1`.
4. **Connexion et test d'accès** : `az login`, puis lecture des projets de l'organisation.
5. **Marketplace de plugins** : `claude plugin marketplace add`, puis `claude plugin install` pour chacun de ses plugins. Un plugin déjà installé est laissé tel quel.

Le script se termine par un bloc de conclusion : `POSTE PRÊT` avec les versions installées et l'organisation, `POSTE NON PRÊT` avec l'étape en échec et la marche à suivre, ou `CONTRÔLES RÉUSSIS` en mode contrôle seul. Ce bloc indique aussi la durée totale.

Codes de sortie : 0 succès, 1 prérequis bloquant, 2 échec d'installation, 3 échec d'accès, 4 échec du téléchargement (amorçage), 5 échec de la marketplace, 6 code d'installation incorrect.

#### Lancement sur un poste sans Git

Ouvrir PowerShell (Windows PowerShell 5.1 ou PowerShell 7), puis coller cette ligne :

```powershell
irm https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1 | iex
```

Tout s'exécute dans la fenêtre ouverte, sans lancer de nouveau processus `powershell.exe` : certains postes l'interdisent (« Accès refusé »).

Cette ligne télécharge l'archive du dépôt dans `%TEMP%\cc-audit-setup` et lance le script chapeau. Git n'est pas nécessaire, puisque le dépôt est public.

Pour faire les contrôles seuls, sans rien installer :

```powershell
$env:CCAUDIT_CHECKONLY='1'; irm https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1 | iex
```

**Solution de secours**, si un proxy bloque le téléchargement : télécharger l'archive https://github.com/franztrierweiler/cc-cli-desktop-configuration/archive/refs/heads/main.zip, l'extraire, puis lancer depuis le dossier extrait :

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force; .\windows\setup-azure-devops.ps1
```

#### Lancement depuis un clone du dépôt

```powershell
.\windows\setup-azure-devops.ps1              # parcours complet (code d'installation demandé)
.\windows\setup-azure-devops.ps1 -CheckOnly   # contrôles seuls
.\windows\setup-azure-devops.ps1 -DryRun      # simulation : contrôles et code, puis affichage des actions sans les exécuter
```

### `windows/install-outils-azure-devops.ps1`

Installe Git, Azure CLI, Node.js LTS et Claude Code CLI par `winget`, ajoute l'extension `azure-devops` et définit l'organisation passée par `-Organization` comme organisation par défaut. Appelé par le script chapeau, il peut aussi être lancé seul.

### `windows/install-marketplace.ps1`

Ajoute à Claude Code la marketplace dont l'URL est passée par `-Url`, puis installe chacun de ses plugins en portée utilisateur. Appelé par le script chapeau, il peut aussi être lancé seul :

```powershell
.\windows\install-marketplace.ps1 -Url https://dev.azure.com/<org>/<projet>/_git/<depot>
```

### `windows/configure-git-azure-devops.ps1`

Configure Git Credential Manager pour que Git s'authentifie à Azure DevOps avec la session Windows (Entra ID), sans demander d'identifiant.

Le script vérifie que le poste est joint à Entra ID et retire l'éventuel forçage du fournisseur générique. Il active ensuite l'authentification par la session Windows, efface l'identifiant déjà enregistré pour l'organisation passée par `-Organization` et, si `-TestRepoUrl` est fourni, teste l'accès à ce dépôt.

Exécution, depuis PowerShell :

```powershell
.\windows\configure-git-azure-devops.ps1 -Organization <nom> [-TestRepoUrl <url du dépôt>]
```

### Tests

```powershell
powershell -NoProfile -Command "Invoke-Pester windows/tests"
```

## macOS

> Les scripts macOS sont écrits mais **pas encore testés sur un Mac**. Ils ont été vérifiés sous bash
> (tests unitaires, simulation avec `sw_vers` et `brew` simulés).

### Préparer un poste pour Azure DevOps : `macos/setup-azure-devops.sh`

Même déroulé que sous Windows, en cinq phases, avec les mêmes codes d'installation et le même fichier de configurations chiffrées. Les différences sont les suivantes :

- **Contrôles** : version de macOS (13 minimum), Homebrew, réseau, compte administrateur, espace disque et outils déjà installés. Le contrôle Entra ID et celui de la politique d'exécution n'ont pas d'équivalent.
- **Installation** : par Homebrew, de Git, Git Credential Manager, Azure CLI, Node.js et Claude Code CLI.
- **Authentification Git** : OAuth par le navigateur à la première connexion, puis l'identifiant est conservé dans le trousseau. Il n'y a pas de session Windows sur macOS.

#### Lancement sur un poste sans Git

Ouvrir Terminal, puis coller cette ligne :

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/macos/bootstrap.sh)"
```

Variables facultatives, à placer avant `bash` : `CCAUDIT_CHECKONLY=1` (contrôles seuls), `CCAUDIT_DRYRUN=1` (simulation), `CCAUDIT_ORG` et `CCAUDIT_MARKETPLACE` (dispensent du code d'installation).

#### Lancement depuis un clone du dépôt

```bash
bash macos/setup-azure-devops.sh              # parcours complet (code d'installation demandé)
bash macos/setup-azure-devops.sh --check-only # contrôles seuls
bash macos/setup-azure-devops.sh --dry-run    # simulation
```

Codes de sortie : identiques à ceux de Windows.

### Tests

```bash
bash macos/tests/run-tests.sh
```

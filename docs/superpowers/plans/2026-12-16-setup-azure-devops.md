# Préparation d'un poste Windows pour Azure DevOps : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un script chapeau `windows/setup-azure-devops.ps1` qui contrôle le poste, installe Git, Azure CLI (extension `azure-devops`) et Node.js LTS, configure Git puis teste l'accès à Azure DevOps.

**Architecture:** Deux modules PowerShell dans `windows/lib/` : un module d'affichage et un module de contrôles. Leurs fonctions de décision sont pures et testées avec Pester. Les scripts restent des orchestrateurs minces : ils collectent les mesures du poste, appellent ces fonctions et affichent le résultat.

**Tech Stack:** Windows PowerShell 5.1, Pester 3.4.0 (fourni avec Windows, syntaxe `Should Be` sans tiret), winget, Azure CLI.

**Spec:** `docs/superpowers/specs/2026-12-16-setup-azure-devops-design.md`

## Global Constraints

- Compatible avec Windows PowerShell 5.1, sans dépendance à PowerShell 7.
- Les fichiers qui contiennent `▒` ou `·` sont enregistrés en UTF-8 avec BOM. Les autres le sont aussi, comme `configure-git-azure-devops.ps1`.
- Barre de progression : 30 cases, partie remplie `▒`, partie restante `·`, entre crochets, suivie du pourcentage sur 4 caractères alignés à droite (`  0%`, ` 50%`, `100%`).
- Préfixes des contrôles : `[OK]`, `[WARN]`, `[FAIL]` et `[INFO]`, complétés à 8 caractères par des espaces.
- Bannière en ASCII : « CC AUDIT », police figlet « small », 47 colonnes, sous-titre `Windows` et version `v1.0.0`.
- Organisation Azure DevOps : paramètre `-Organization` (nom seul), demandé avant l'installation s'il est absent ; `CCAUDIT_ORG` pour l'amorçage.
- Aucun secret dans les scripts.
- Textes affichés en français correctement accentué (fichiers UTF-8 avec BOM).

## Review Focus

- Un nombre de sous-tâches égal à 0 ou un `Done` supérieur à `Total` doivent donner une barre pleine à 100 %, sans exception : tests dans la tâche 1.
- `dsregcmd` peut produire une sortie avec une indentation et des espaces variables autour de `:` ; le contrôle Entra ID doit l'accepter : test dans la tâche 2.
- Une politique d'exécution locale `Restricted`, sans GPO, ne doit pas bloquer, puisque tout est lancé avec `Bypass` ; une GPO `AllSigned`, elle, doit bloquer : tests dans la tâche 2.
- Un outil installé à l'instant n'est pas encore dans le `PATH` de la session ; la suite doit le trouver après le rechargement : vérification manuelle dans la tâche 3.
- Une sortie non nulle de `winget install` doit arrêter le script avec un message, sans laisser croire que l'installation a réussi : vérification dans la tâche 3.

---

### Task 1: Module d'affichage

**Files:**
- Create: `windows/lib/CcAuditUi.psm1`
- Test: `windows/tests/CcAuditUi.Tests.ps1`
- Commit aussi: `docs/superpowers/specs/2026-12-16-setup-azure-devops-design.md`, `docs/superpowers/plans/2026-12-16-setup-azure-devops.md`

**Interfaces:**
- Produces:
  - `Get-CcAuditBanner -Version <string> : string[]` : ligne `=` (78), 4 lignes de bannière, ligne vide, sous-titre et version, ligne `=` (78).
  - `Format-CcAuditProgressBar -Done <int> -Total <int> [-Width <int> = 30] : string`, par exemple `[▒▒▒···] 50%` (barre, une espace, pourcentage sur 4 caractères).
  - `Format-CcAuditStatusLine -Status <OK|WARN|FAIL|INFO> -Message <string> : string`, par exemple `  [OK]    message`.
  - `Format-CcAuditStepLine -Label <string> -Done <int> -Total <int> -Note <string> : string` : 2 espaces, libellé complété par des points jusqu'à 22 caractères (`Git .................`), une espace, barre, 3 espaces, note.
  - `Write-CcAuditStepProgress` (mêmes paramètres) : réécrit la ligne en place (`` `r `` et `Write-Host -NoNewline`), puis passe à la ligne quand `Done -eq Total`.

- [ ] **Step 1: Écrire les tests**

```powershell
Import-Module "$PSScriptRoot\..\lib\CcAuditUi.psm1" -Force
Describe 'Format-CcAuditProgressBar' {
  It '50 %'   { Format-CcAuditProgressBar -Done 1 -Total 2 | Should BeExactly ('[' + ('▒'*15) + ('·'*15) + ']  50%') }
  It '0 %'    { Format-CcAuditProgressBar -Done 0 -Total 3 | Should BeExactly ('[' + ('·'*30) + ']   0%') }
  It '100 %'  { Format-CcAuditProgressBar -Done 3 -Total 3 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'Total 0 donne 100 %' { Format-CcAuditProgressBar -Done 0 -Total 0 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'Done > Total plafonne a 100 %' { Format-CcAuditProgressBar -Done 5 -Total 3 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'arrondit vers le bas : 1/3 donne 10 cases et 33 %' { Format-CcAuditProgressBar -Done 1 -Total 3 | Should BeExactly ('[' + ('▒'*10) + ('·'*20) + ']  33%') }
}
Describe 'Format-CcAuditStatusLine' {
  It 'OK'   { Format-CcAuditStatusLine -Status OK -Message 'x'   | Should BeExactly '  [OK]    x' }
  It 'WARN' { Format-CcAuditStatusLine -Status WARN -Message 'x' | Should BeExactly '  [WARN]  x' }
  It 'FAIL' { Format-CcAuditStatusLine -Status FAIL -Message 'x' | Should BeExactly '  [FAIL]  x' }
}
Describe 'Format-CcAuditStepLine' {
  It 'aligne le libelle sur 22 caracteres' {
    Format-CcAuditStepLine -Label 'Git' -Done 1 -Total 1 -Note 'déjà présent' |
      Should BeExactly ('  Git ' + ('.'*18) + ' [' + ('▒'*30) + '] 100%   déjà présent')
  }
}
Describe 'Get-CcAuditBanner' {
  It 'contient la version et 8 lignes' {
    $b = Get-CcAuditBanner -Version '1.0.0'
    $b.Count | Should Be 8
    ($b -join "`n") | Should Match 'v1\.0\.0'
    $b[1] | Should BeExactly '  ___   ___       _    _   _  ___   ___  _____'
  }
}
```

Les 4 lignes de la bannière, à reprendre telles quelles dans le module et dans le README :

```
  ___   ___       _    _   _  ___   ___  _____
 / __| / __|     /_\  | | | ||   \ |_ _||_   _|
| (__ | (__     / _ \ | |_| || |) | | |   | |
 \___| \___|   /_/ \_\ \___/ |___/ |___|  |_|
```

- [ ] **Step 2: Lancer les tests et vérifier qu'ils échouent**

Run: `powershell -NoProfile -Command "Invoke-Pester windows/tests/CcAuditUi.Tests.ps1"`
Expected: FAIL, module introuvable.

- [ ] **Step 3: Implémenter `windows/lib/CcAuditUi.psm1`** (UTF-8 avec BOM ; nombre de cases = `[math]::Floor(Width * Done / Total)`, pourcentage = `[math]::Floor(100 * Done / Total)` ; exporter les 5 fonctions)

- [ ] **Step 4: Lancer les tests et vérifier qu'ils passent**

Run: `powershell -NoProfile -Command "Invoke-Pester windows/tests/CcAuditUi.Tests.ps1"`
Expected: `Passed: 11 Failed: 0`

- [ ] **Step 5: Commit**

```bash
git add docs/superpowers windows/lib/CcAuditUi.psm1 windows/tests/CcAuditUi.Tests.ps1
git commit -m "Module d'affichage : banniere et barres de progression en damier"
```

### Task 2: Module de contrôles

**Files:**
- Create: `windows/lib/CcAuditChecks.psm1`
- Test: `windows/tests/CcAuditChecks.Tests.ps1`

**Interfaces:**
- Produces : chaque fonction `Test-*` rend un objet `[pscustomobject]@{ Name; Status; Message; Remedy }` avec `Status` parmi `OK`, `WARN`, `FAIL` et `INFO`. Les fonctions reçoivent la mesure en paramètre et n'interrogent pas le poste :
  - `Test-CcAuditWindowsBuild -Build <int>` : `OK` si la valeur est au moins 17763, sinon `FAIL`.
  - `Test-CcAuditWinget -Version <string>` : `$null` ou une chaîne vide donne `FAIL` avec la marche à suivre `Installer "App Installer" depuis le Microsoft Store, puis relancer.`
  - `Test-CcAuditExecutionPolicy -MachinePolicy <string> -UserPolicy <string>` : `FAIL` si l'une des deux vaut `Restricted` ou `AllSigned` (politique imposée par GPO, qui l'emporte sur `Bypass`), sinon `OK`.
  - `Test-CcAuditNetwork -Results <hashtable>` (hôte vers booléen) : `FAIL` qui nomme les hôtes injoignables, sinon `OK`.
  - `Test-CcAuditEntraJoin -DsregOutput <string[]>` : `OK` si `AzureAdJoined` et `AzureAdPrt` valent tous deux `YES`.
  - `Test-CcAuditAdmin -IsAdmin <bool>` : `WARN` si la valeur est fausse.
  - `Test-CcAuditDiskSpace -FreeBytes <long>` : `WARN` sous 2 Go (`2GB`).
  - `Test-CcAuditTool -Name <string> -Version <string>` : `INFO` `<Name> <Version> deja installe : etape sautee`. Une version vide donne `INFO` `<Name> absent : sera installe`.
  - `Get-CcAuditSummary -Results <object[]> : [pscustomobject]@{ Ok; Warn; Fail; Info }`.
- Produces aussi les collecteurs, non testés, qui interrogent le poste : `Get-CcAuditWindowsBuild`, `Get-CcAuditWingetVersion`, `Test-CcAuditHostReachable -HostName <string> -TimeoutMs 3000 : bool` (connexion TCP sur le port 443 avec `System.Net.Sockets.TcpClient`), `Get-CcAuditIsAdmin`, `Get-CcAuditFreeBytes` (lecteur système) et `Get-CcAuditToolVersion -Command <git|az|node>`.
- Hôtes réseau : `dev.azure.com`, `login.microsoftonline.com`, `cdn.winget.microsoft.com` et `github.com`.

- [ ] **Step 1: Écrire les tests**

```powershell
Import-Module "$PSScriptRoot\..\lib\CcAuditChecks.psm1" -Force
Describe 'Test-CcAuditWindowsBuild' {
  It 'OK a 17763'   { (Test-CcAuditWindowsBuild -Build 17763).Status | Should Be 'OK' }
  It 'FAIL a 17134' { (Test-CcAuditWindowsBuild -Build 17134).Status | Should Be 'FAIL' }
}
Describe 'Test-CcAuditWinget' {
  It 'FAIL si absent' { $r = Test-CcAuditWinget -Version $null; $r.Status | Should Be 'FAIL'; $r.Remedy | Should Match 'App Installer' }
  It 'OK si present'  { (Test-CcAuditWinget -Version 'v1.30.320').Status | Should Be 'OK' }
}
Describe 'Test-CcAuditExecutionPolicy' {
  It 'OK sans GPO'          { (Test-CcAuditExecutionPolicy -MachinePolicy 'Undefined' -UserPolicy 'Undefined').Status | Should Be 'OK' }
  It 'FAIL GPO AllSigned'   { (Test-CcAuditExecutionPolicy -MachinePolicy 'AllSigned' -UserPolicy 'Undefined').Status | Should Be 'FAIL' }
  It 'FAIL GPO utilisateur' { (Test-CcAuditExecutionPolicy -MachinePolicy 'Undefined' -UserPolicy 'Restricted').Status | Should Be 'FAIL' }
}
Describe 'Test-CcAuditNetwork' {
  It 'FAIL nomme l hote injoignable' {
    $r = Test-CcAuditNetwork -Results @{ 'dev.azure.com' = $true; 'github.com' = $false }
    $r.Status | Should Be 'FAIL'; $r.Message | Should Match 'github\.com'
  }
}
Describe 'Test-CcAuditEntraJoin' {
  It 'OK malgre indentation et espaces' {
    (Test-CcAuditEntraJoin -DsregOutput @('         AzureAdJoined : YES', '            AzureAdPrt :  YES')).Status | Should Be 'OK'
  }
  It 'FAIL si PRT absent' {
    (Test-CcAuditEntraJoin -DsregOutput @('AzureAdJoined : YES', 'AzureAdPrt : NO')).Status | Should Be 'FAIL'
  }
}
Describe 'Avertissements' {
  It 'Admin absent'   { (Test-CcAuditAdmin -IsAdmin $false).Status | Should Be 'WARN' }
  It 'Disque < 2 Go'  { (Test-CcAuditDiskSpace -FreeBytes 1GB).Status | Should Be 'WARN' }
  It 'Disque >= 2 Go' { (Test-CcAuditDiskSpace -FreeBytes 2GB).Status | Should Be 'OK' }
}
Describe 'Get-CcAuditSummary' {
  It 'compte par statut' {
    $s = Get-CcAuditSummary -Results @([pscustomobject]@{Status='OK'}, [pscustomobject]@{Status='OK'}, [pscustomobject]@{Status='FAIL'})
    $s.Ok | Should Be 2; $s.Fail | Should Be 1; $s.Warn | Should Be 0
  }
}
```

- [ ] **Step 2: Lancer les tests et vérifier qu'ils échouent**

Run: `powershell -NoProfile -Command "Invoke-Pester windows/tests/CcAuditChecks.Tests.ps1"`
Expected: FAIL, module introuvable.

- [ ] **Step 3: Implémenter `windows/lib/CcAuditChecks.psm1`** (contrôle Entra ID par l'expression régulière `^\s*AzureAdJoined\s*:\s*YES\s*$`, et de même pour `AzureAdPrt` ; collecteurs : `[Environment]::OSVersion.Version.Build`, `Get-ExecutionPolicy -Scope MachinePolicy` et `-Scope UserPolicy`, `WindowsPrincipal.IsInRole(Administrator)`, `Get-PSDrive` sur `$env:SystemDrive`)

- [ ] **Step 4: Lancer les tests et vérifier qu'ils passent**

Run: `powershell -NoProfile -Command "Invoke-Pester windows/tests/CcAuditChecks.Tests.ps1"`
Expected: `Passed: 14 Failed: 0`

- [ ] **Step 5: Commit**

```bash
git add windows/lib/CcAuditChecks.psm1 windows/tests/CcAuditChecks.Tests.ps1
git commit -m "Module de controles des prerequis du poste Windows"
```

### Task 3: Script d'installation des outils

**Files:**
- Create: `windows/install-outils-azure-devops.ps1`

**Interfaces:**
- Consumes : `Write-CcAuditStepProgress` (tâche 1) et `Get-CcAuditToolVersion` (tâche 2).
- Produces : un script lançable seul. Code de sortie 0 en cas de succès ; 2 si une installation ou une commande `az` échoue, avec une ligne `[FAIL]` qui nomme l'étape.
- Étapes, chacune affichée sur sa propre ligne de progression :

  | Libellé | Identifiant winget | Sous-tâches |
  |---|---|---|
  | `Git` | `Git.Git` | détection, installation, vérification |
  | `Azure CLI` | `Microsoft.AzureCLI` | idem |
  | `Node.js LTS` | `OpenJS.NodeJS.LTS` | idem |
  | `Extension devops` | sans objet | `az extension add --name azure-devops`, `az devops configure --defaults organization=https://dev.azure.com/<Organization>` |

- Installation : `winget install --id <id> --exact --silent --accept-package-agreements --accept-source-agreements`. Tester `$LASTEXITCODE`.
- Après chaque installation, recharger le `PATH` de la session : `[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')`.
- Un outil déjà détecté par `Get-CcAuditToolVersion` est sauté, avec la note `deja present`.

- [ ] **Step 1: Confirmer les identifiants winget**

Run: `winget show --id Git.Git --exact; winget show --id Microsoft.AzureCLI --exact; winget show --id OpenJS.NodeJS.LTS --exact`
Expected: chaque commande affiche la fiche du paquet. Sinon, corriger le tableau ci-dessus.

- [ ] **Step 2: Écrire le script** (UTF-8 avec BOM, `Import-Module` des deux modules par `$PSScriptRoot\lib\...`)

- [ ] **Step 3: Lancer le script sur le poste de développement**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File windows/install-outils-azure-devops.ps1`
Expected: les outils déjà présents affichent `deja present` à 100 % ; les absents sont installés ; `az extension show --name azure-devops` réussit ensuite ; code de sortie 0 (`echo $LASTEXITCODE`).

- [ ] **Step 4: Vérifier le cas d'échec**

Remplacer temporairement un identifiant par `Inexistant.Paquet`, puis relancer.
Expected: une ligne `[FAIL]` qui nomme l'étape et un code de sortie 2. Remettre ensuite l'identifiant.

- [ ] **Step 5: Commit**

```bash
git add windows/install-outils-azure-devops.ps1
git commit -m "Script d'installation de Git, Azure CLI et Node.js par winget"
```

### Task 4: Script chapeau et documentation

**Files:**
- Create: `windows/setup-azure-devops.ps1`
- Modify: `README.md` (arborescence et section Fichiers), `CLAUDE.md` (section État actuel : commande de test Pester)

**Interfaces:**
- Consumes : toutes les fonctions des tâches 1 et 2, `install-outils-azure-devops.ps1` (code de sortie) et `configure-git-azure-devops.ps1`.
- Paramètre : `[switch]$CheckOnly`.
- Déroulé :
  1. Affiche `Get-CcAuditBanner -Version '1.0.0'`.
  2. `[1/4] Verification des prerequis` : une ligne `Format-CcAuditStatusLine` par contrôle, chaque `Remedy` affiché sur la ligne suivante après `          -> `, puis une barre de phase suivie de `N OK, N avertissement(s), N echec(s)`. Les outils sont contrôlés dans l'ordre Git, Azure CLI, Node.js.
  3. Au moins un `FAIL` : la barre affiche `ARRET : N echec(s) bloquant(s)` et le script sort avec le code 1. Avec `-CheckOnly`, il sort avec le code 0, ou 1 en cas d'échec.
  4. `[2/4] Installation des outils` : appel de `install-outils-azure-devops.ps1` ; un code non nul arrête le script avec le même code.
  5. `[3/4] Configuration de Git` : appel de `configure-git-azure-devops.ps1`.
  6. `[4/4] Connexion et test d'acces` : `az login`, puis `az devops project list --query "value[].name" -o tsv`. Le succès affiche `[OK]` et le nombre de projets ; un échec affiche `[FAIL]` et sort avec le code 3.

- [ ] **Step 1: Écrire le script** (UTF-8 avec BOM)

- [ ] **Step 2: Vérifier le mode contrôle seul**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File windows/setup-azure-devops.ps1 -CheckOnly`
Expected: la bannière, puis 8 lignes de contrôle au moins (4 contrôles système, réseau, Entra ID, droits, disque, et une ligne par outil), la barre à 100 %, le bilan, rien d'installé, code de sortie 0.

- [ ] **Step 3: Vérifier l'arrêt sur un échec bloquant**

Remplacer temporairement, dans le script, la mesure de `MachinePolicy` par la valeur fixe `'AllSigned'`, puis lancer `powershell -NoProfile -ExecutionPolicy Bypass -File windows/setup-azure-devops.ps1 -CheckOnly`.
Expected: `[FAIL]`, `ARRET : 1 echec bloquant`, code de sortie 1. Retirer ensuite la modification temporaire.

- [ ] **Step 4: Lancer le parcours complet**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File windows/setup-azure-devops.ps1`
Expected: les 4 phases s'affichent, `az login` ouvre la connexion, la dernière ligne est `[OK]` avec le nombre de projets, code de sortie 0.

- [ ] **Step 5: Mettre à jour `README.md` et `CLAUDE.md`**

Dans le README, ajouter à l'arborescence `windows/lib/`, `windows/tests/` et les deux nouveaux scripts, puis une section par script avec sa commande d'exécution. Dans `CLAUDE.md`, remplacer « État actuel » par la commande de test : `powershell -NoProfile -Command "Invoke-Pester windows/tests"`.

- [ ] **Step 6: Lancer tous les tests**

Run: `powershell -NoProfile -Command "Invoke-Pester windows/tests"`
Expected: `Passed: 25 Failed: 0`

- [ ] **Step 7: Commit**

```bash
git add windows/setup-azure-devops.ps1 README.md CLAUDE.md
git commit -m "Script chapeau de controle et d'installation du poste pour Azure DevOps"
```

### Task 5: Script d'amorçage sans Git

**Files:**
- Create: `windows/bootstrap.ps1`
- Modify: `README.md` (dans la section Windows, sous-section du script chapeau `setup-azure-devops.ps1` : la bannière de la tâche 1 dans un bloc de code, la ligne à coller dans PowerShell, la variante `-CheckOnly` et la solution de secours ZIP)

**Interfaces:**
- Consumes : `windows/setup-azure-devops.ps1` (tâche 4) et ses codes de sortie.
- Produces : un script autonome, sans `Import-Module`, exécutable par `irm <url> | iex`. Il ne doit donc pas dépendre de `$PSScriptRoot`, qui est vide dans ce mode.
- Constantes : `$ZipUrl = 'https://github.com/franztrierweiler/cc-cli-desktop-configuration/archive/refs/heads/main.zip'` ; dossier de travail `Join-Path $env:TEMP 'cc-audit-setup'`, vidé avant extraction ; dossier extrait `cc-cli-desktop-configuration-main`.
- Déroulé : `[Net.ServicePointManager]::SecurityProtocol` complété avec `Tls12` ; `Invoke-WebRequest -UseBasicParsing -OutFile` ; `Expand-Archive -Force` ; `Get-ChildItem -Recurse | Unblock-File` ; `powershell -NoProfile -ExecutionPolicy Bypass -File <extrait>\windows\setup-azure-devops.ps1`, avec `-CheckOnly` si `$env:CCAUDIT_CHECKONLY -eq '1'`.
- Erreurs : un échec du téléchargement affiche `[FAIL] Téléchargement impossible`, puis l'URL ZIP et le renvoi au README, avec le code de sortie 4. Le code de sortie de `setup-azure-devops.ps1` est retransmis par `exit`, ou par `$global:LASTEXITCODE` quand le script tourne sous `iex`, pour ne pas fermer la fenêtre de l'utilisateur.

- [ ] **Step 1: Écrire le script** (UTF-8 avec BOM, messages accentués)

- [ ] **Step 2: Vérifier depuis le fichier local**

Run: `$env:CCAUDIT_CHECKONLY='1'; Get-Content -Raw windows/bootstrap.ps1 | iex`
Expected: téléchargement de l'archive de `main`, extraction dans `%TEMP%\cc-audit-setup`, puis la bannière et les contrôles de `setup-azure-devops.ps1 -CheckOnly`. La fenêtre PowerShell reste ouverte.

Comme l'archive vient de `main`, cette vérification n'est complète qu'une fois les tâches 1 à 4 poussées. Avant cela, elle vérifie le téléchargement et l'extraction, et le message d'erreur si le chapeau manque.

- [ ] **Step 3: Vérifier l'échec du téléchargement**

Remplacer temporairement `$ZipUrl` par une URL inexistante, puis relancer comme à l'étape 2.
Expected: `[FAIL] Telechargement impossible` et `$LASTEXITCODE` égal à 4. Remettre ensuite l'URL.

- [ ] **Step 4: Mettre à jour le README** (sous-section du script chapeau dans la section Windows : bannière de la tâche 1, ligne à coller dans PowerShell dans un bloc `powershell`, variante `-CheckOnly` avec `$env:CCAUDIT_CHECKONLY='1'`, solution de secours ZIP)

- [ ] **Step 5: Commit**

```bash
git add windows/bootstrap.ps1 README.md
git commit -m "Script d'amorcage sans Git, par telechargement de l'archive du depot"
```

- [ ] **Step 6: Vérifier la ligne de lancement publique, après le push**

Run, dans une nouvelle fenêtre : `powershell -NoProfile -ExecutionPolicy Bypass -Command "$env:CCAUDIT_CHECKONLY='1'; irm https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1 | iex"`
Expected: la même sortie qu'à l'étape 2.

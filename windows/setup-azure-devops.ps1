# Script chapeau : contrôle le poste, installe les outils, configure Git, teste l'accès à Azure DevOps,
# puis installe une marketplace de plugins Claude Code et tous ses plugins.
# Le code d'installation, demandé au début, ouvre le bloc chiffré de paramètres qui lui correspond
# (commons/configurations.txt) : organisation Azure DevOps et URL de la marketplace.
# -Organization, -MarketplaceUrl : remplacent les valeurs déchiffrées (le code n'est alors plus demandé).
# -CheckOnly : contrôles seuls, sans rien installer.
# -DryRun : contrôles et code d'installation, puis affichage de ce que feraient les phases 2 à 5, sans rien exécuter.
# -InstallCode : code d'installation fourni sans saisie (tests) ; sinon il est demandé.
# Codes de sortie : 0 succès, 1 prérequis bloquant, 2 échec d'installation, 3 échec d'accès, 5 échec de la marketplace, 6 code d'installation incorrect.

param([string]$Organization, [string]$MarketplaceUrl, [string]$InstallCode, [switch]$CheckOnly, [switch]$DryRun)

Import-Module "$PSScriptRoot\lib\CcAuditUi.psm1" -Force
Import-Module "$PSScriptRoot\lib\CcAuditChecks.psm1" -Force
Import-Module "$PSScriptRoot\lib\CcAuditMarketplace.psm1" -Force
Import-Module "$PSScriptRoot\lib\CcAuditSecret.psm1" -Force

# Blocs chiffrés de paramètres, communs à Windows et macOS : un bloc par configuration.
$ConfigurationFile = Join-Path $PSScriptRoot '..\commons\configurations.txt'

$Hosts = @('dev.azure.com', 'login.microsoftonline.com', 'cdn.winget.microsoft.com', 'github.com')
$Clock = [Diagnostics.Stopwatch]::StartNew()

# Affiche le bloc de conclusion, puis quitte avec le code donné.
function Exit-CcAudit {
  param([int]$Code, [string]$Title, [string[]]$Details)
  Write-Host ''
  Format-CcAuditConclusion -Title $Title -Duration $Clock.Elapsed -Details $Details | ForEach-Object { Write-Host $_ }
  exit $Code
}

function Exit-CcAuditFailure {
  param([int]$Code, [string]$Step, [string]$Remedy)
  Exit-CcAudit -Code $Code -Title 'POSTE NON PRÊT' -Details @("Étape en échec : $Step", "Marche à suivre : $Remedy", "Code de sortie : $Code")
}

Get-CcAuditBanner -Version '1.0.0' | ForEach-Object { Write-Host $_ }
Write-Host ''

# --- Code d'installation : ouvre le bloc chiffré de paramètres qui lui correspond ---
if (-not $CheckOnly -and (-not $Organization -or -not $MarketplaceUrl)) {
  $blocks = Read-CcAuditConfigurationFile -Path $ConfigurationFile
  $labels = @{
    derive  = 'dérivation de la clé (PBKDF2-SHA256, 200 000 itérations)'
    verify  = "vérification de l'intégrité (HMAC-SHA256)"
    decrypt = 'déchiffrement (AES-256-CBC)'
  }
  # Affiche l'action crypto en cours, puis son résultat sur la même ligne.
  $onStep = {
    param($i, $n, $action, $ok)
    $text = ("  Bloc $i/$n : " + $labels[$action] + ' ').PadRight(72, '.')
    Write-Host ($text + ' ' + $(if ($ok) { 'OK' } else { 'échec' }))
  }
  $config = $null
  for ($attempt = 1; $attempt -le 3 -and -not $config; $attempt++) {
    if ($InstallCode) { $code = $InstallCode; $InstallCode = $null; $attempt = 3 }
    else {
      $secure = Read-Host "Code d'installation" -AsSecureString
      $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
      try { $code = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
      finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    }
    $config = Find-CcAuditConfiguration -Blocks $blocks -Code $code -OnStep $onStep
    $code = $null
    if (-not $config) { Write-Host (Format-CcAuditStatusLine -Status WARN -Message "Code d'installation incorrect ($attempt/3)") }
  }
  if (-not $config) {
    Write-Host ''
    Write-Host (Format-CcAuditStatusLine -Status FAIL -Message 'Le code saisi ne correspond à aucun bloc chiffré de paramètres')
    Exit-CcAuditFailure -Code 6 -Step "Code d'installation" -Remedy "Demander le code d'installation à l'administrateur, puis relancer."
  }
  if (-not $Organization) { $Organization = $config.Organization }
  if (-not $MarketplaceUrl) { $MarketplaceUrl = $config.MarketplaceUrl }
  Write-Host (Format-CcAuditStatusLine -Status OK -Message "Code d'installation accepté : configuration $($config.Index)/$($config.Count)")
  Write-Host ''
}

# --- [1/5] Vérification des prérequis ---
Write-Host '[1/5] Vérification des prérequis'
$checks = @(
  { Test-CcAuditWindowsBuild -Build (Get-CcAuditWindowsBuild) }
  { Test-CcAuditWinget -Version (Get-CcAuditWingetVersion) }
  { Test-CcAuditExecutionPolicy -MachinePolicy (Get-ExecutionPolicy -Scope MachinePolicy) -UserPolicy (Get-ExecutionPolicy -Scope UserPolicy) }
  { $r = @{}; foreach ($h in $Hosts) { $r[$h] = Test-CcAuditHostReachable -HostName $h }; Test-CcAuditNetwork -Results $r }
  { Test-CcAuditEntraJoin -DsregOutput (& dsregcmd /status 2>$null) }
  { Test-CcAuditAdmin -IsAdmin (Get-CcAuditIsAdmin) }
  { Test-CcAuditDiskSpace -FreeBytes (Get-CcAuditFreeBytes) }
  { Test-CcAuditTool -Name 'Git' -Version (Get-CcAuditToolVersion -Command git) }
  { Test-CcAuditTool -Name 'Azure CLI' -Version (Get-CcAuditToolVersion -Command az) }
  { Test-CcAuditTool -Name 'Node.js' -Version (Get-CcAuditToolVersion -Command node) }
  { Test-CcAuditTool -Name 'Claude Code CLI' -Version (Get-CcAuditToolVersion -Command claude) }
)
$results = @()
$i = 0
foreach ($check in $checks) {
  $i++
  $r = & $check
  $results += $r
  Write-Host ("`r" + (' ' * 100) + "`r") -NoNewline
  Write-Host (Format-CcAuditStatusLine -Status $r.Status -Message $r.Message)
  if ($r.Remedy -and $r.Status -eq 'FAIL') { Write-Host ('          -> ' + $r.Remedy) }
  if ($i -lt $checks.Count) { Write-Host ('  ' + (Format-CcAuditProgressBar -Done $i -Total $checks.Count)) -NoNewline }
}
$s = Get-CcAuditSummary -Results $results
$plural = { param($n, $word) if ($n -gt 1) { "$n ${word}s" } else { "$n $word" } }
if ($s.Fail -gt 0) {
  $failed = $results | Where-Object Status -eq 'FAIL'
  $firstFail = [array]::IndexOf($results, ($failed | Select-Object -First 1))
  Write-Host ('  ' + (Format-CcAuditProgressBar -Done $firstFail -Total $checks.Count) + '   ARRÊT : ' + (& $plural $s.Fail 'échec') + ' bloquant' + $(if ($s.Fail -gt 1) { 's' }))
  Exit-CcAuditFailure -Code 1 -Step 'Vérification des prérequis' -Remedy ($failed | Select-Object -First 1).Remedy
}
Write-Host ('  ' + (Format-CcAuditProgressBar -Done 1 -Total 1) + '   ' + $s.Ok + ' OK, ' + (& $plural $s.Warn 'avertissement') + ', 0 échec')
if ($CheckOnly) {
  Exit-CcAudit -Code 0 -Title 'CONTRÔLES RÉUSSIS' -Details @("Mode contrôle seul : rien n'a été installé.")
}

if ($DryRun) {
  $plan = [ordered]@{
    '[2/5] Installation des outils' = @(
      'winget install Git.Git, Microsoft.AzureCLI, OpenJS.NodeJS.LTS, Anthropic.ClaudeCode (outils absents seulement)'
      'az extension add --name azure-devops'
      "az devops configure --defaults organization=https://dev.azure.com/$Organization")
    '[3/5] Configuration de Git' = @(
      'git config --global credential.msauthUseBroker true (session Windows)'
      "git credential-manager erase (identifiant enregistré pour $Organization)")
    "[4/5] Connexion et test d'accès" = @(
      'az login --allow-no-subscriptions'
      'az devops project list')
    '[5/5] Marketplace de plugins' = @(
      "claude plugin marketplace add $MarketplaceUrl"
      'claude plugin install <plugin>@<marketplace> -y (chaque plugin)')
  }
  foreach ($phase in $plan.Keys) {
    Write-Host ''
    Write-Host $phase
    foreach ($action in $plan[$phase]) { Write-Host (Format-CcAuditStatusLine -Status INFO -Message "à exécuter : $action") }
  }
  Exit-CcAudit -Code 0 -Title 'SIMULATION TERMINÉE' -Details @(
    "Organisation : https://dev.azure.com/$Organization"
    "Marketplace : $MarketplaceUrl"
    "Mode simulation : rien n'a été installé ni modifié.")
}

# --- [2/5] Installation des outils ---
Write-Host ''
Write-Host '[2/5] Installation des outils'
# Sous-scripts exécutés dans le processus courant : certains postes interdisent de lancer powershell.exe.
& "$PSScriptRoot\install-outils-azure-devops.ps1" -Organization $Organization
if ($LASTEXITCODE -ne 0) {
  Exit-CcAuditFailure -Code $LASTEXITCODE -Step 'Installation des outils' -Remedy 'Corriger la cause indiquée par la ligne [FAIL] ci-dessus, puis relancer.'
}

# --- [3/5] Configuration de Git ---
Write-Host ''
Write-Host '[3/5] Configuration de Git'
& "$PSScriptRoot\configure-git-azure-devops.ps1" -Organization $Organization

# --- [4/5] Connexion et test d'accès ---
Write-Host ''
Write-Host "[4/5] Connexion et test d'accès"
# --allow-no-subscriptions : un compte Azure DevOps n'a souvent aucun abonnement Azure ;
# sans cette option, az login échoue (« No subscriptions found ») et n'ouvre aucune session.
& az login --allow-no-subscriptions --only-show-errors | Out-Null
$projects = @(& az devops project list --query 'value[].name' -o tsv 2>$null)
if ($LASTEXITCODE -ne 0 -or $projects.Count -eq 0) {
  Write-Host (Format-CcAuditStatusLine -Status FAIL -Message "Accès à $Organization impossible")
  Exit-CcAuditFailure -Code 3 -Step "Connexion et test d'accès" -Remedy "Vérifier le compte utilisé par az login et ses droits sur $Organization."
}
Write-Host (Format-CcAuditStatusLine -Status OK -Message "Accès à $Organization : $($projects.Count) projets visibles")

# --- [5/5] Marketplace de plugins ---
Write-Host ''
Write-Host '[5/5] Marketplace de plugins'
& "$PSScriptRoot\install-marketplace.ps1" -Url $MarketplaceUrl
if ($LASTEXITCODE -ne 0) {
  Exit-CcAuditFailure -Code 5 -Step 'Marketplace de plugins' -Remedy 'Vérifier l''URL et l''accès Git au dépôt de la marketplace, puis relancer.'
}
$mkName = Get-CcAuditMarketplaceName -ListJson ((& claude plugin marketplace list --json 2>$null) -join "`n") -Url $MarketplaceUrl
$mkCount = @(Get-CcAuditMarketplacePlugins -ListJson ((& claude plugin list --available --json 2>$null) -join "`n") -Marketplace $mkName -InstalledOnly).Count

$ext = (& az extension show --name azure-devops --query version -o tsv 2>$null)
$versions = @(
  'Git ' + (Get-CcAuditToolVersion -Command git)
  'Azure CLI ' + (Get-CcAuditToolVersion -Command az)
  'Node.js ' + (Get-CcAuditToolVersion -Command node)
  'Claude Code ' + (Get-CcAuditToolVersion -Command claude)
  "azure-devops $ext"
) -join ' · '
Exit-CcAudit -Code 0 -Title 'POSTE PRÊT' -Details @(
  $versions
  "Organisation : https://dev.azure.com/$Organization"
  "Marketplace : $mkName ($mkCount plugins installés)"
  'Suite : quitter puis relancer Claude Desktop pour charger les plugins.'
)

# Script chapeau : contrôle le poste, installe les outils, configure Git et teste l'accès à Azure DevOps.
# -Organization : nom de l'organisation Azure DevOps ; demandé avant l'installation s'il est absent.
# -CheckOnly : contrôles seuls, sans rien installer.
# Codes de sortie : 0 succès, 1 prérequis bloquant, 2 échec d'installation, 3 échec d'accès.

param([string]$Organization, [switch]$CheckOnly)

Import-Module "$PSScriptRoot\lib\CcAuditUi.psm1" -Force
Import-Module "$PSScriptRoot\lib\CcAuditChecks.psm1" -Force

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

# --- [1/4] Vérification des prérequis ---
Write-Host '[1/4] Vérification des prérequis'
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

while ([string]::IsNullOrWhiteSpace($Organization)) {
  Write-Host ''
  $Organization = (Read-Host "Nom de l'organisation Azure DevOps (https://dev.azure.com/<nom>)").Trim()
}

# --- [2/4] Installation des outils ---
Write-Host ''
Write-Host '[2/4] Installation des outils'
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\install-outils-azure-devops.ps1" -Organization $Organization
if ($LASTEXITCODE -ne 0) {
  Exit-CcAuditFailure -Code $LASTEXITCODE -Step 'Installation des outils' -Remedy 'Corriger la cause indiquée par la ligne [FAIL] ci-dessus, puis relancer.'
}

# --- [3/4] Configuration de Git ---
Write-Host ''
Write-Host '[3/4] Configuration de Git'
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\configure-git-azure-devops.ps1" -Organization $Organization

# --- [4/4] Connexion et test d'accès ---
Write-Host ''
Write-Host "[4/4] Connexion et test d'accès"
& az login --only-show-errors | Out-Null
$projects = @(& az devops project list --query 'value[].name' -o tsv 2>$null)
if ($LASTEXITCODE -ne 0 -or $projects.Count -eq 0) {
  Write-Host (Format-CcAuditStatusLine -Status FAIL -Message "Accès à $Organization impossible")
  Exit-CcAuditFailure -Code 3 -Step "Connexion et test d'accès" -Remedy "Vérifier le compte utilisé par az login et ses droits sur $Organization."
}
Write-Host (Format-CcAuditStatusLine -Status OK -Message "Accès à $Organization : $($projects.Count) projets visibles")

$ext = (& az extension show --name azure-devops --query version -o tsv 2>$null)
$versions = @(
  'Git ' + (Get-CcAuditToolVersion -Command git)
  'Azure CLI ' + (Get-CcAuditToolVersion -Command az)
  'Node.js ' + (Get-CcAuditToolVersion -Command node)
  "azure-devops $ext"
) -join ' · '
Exit-CcAudit -Code 0 -Title 'POSTE PRÊT' -Details @(
  $versions
  "Organisation : https://dev.azure.com/$Organization"
  'Suite : ouvrir Claude Code et ajouter la marketplace de plugins.'
)

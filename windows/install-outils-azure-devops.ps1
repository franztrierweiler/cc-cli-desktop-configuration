# Installe Git, Azure CLI, Node.js LTS et Claude Code CLI par winget, puis l'extension azure-devops d'Azure CLI.
# Lançable seul. Code de sortie : 0 en cas de succès, 2 si une étape échoue.

param([Parameter(Mandatory)][string]$Organization)

$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot\lib\CcAuditUi.psm1" -Force
Import-Module "$PSScriptRoot\lib\CcAuditChecks.psm1" -Force

$Tools = @(
  @{ Label = 'Git';         Id = 'Git.Git';            Command = 'git' }
  @{ Label = 'Azure CLI';   Id = 'Microsoft.AzureCLI'; Command = 'az' }
  @{ Label = 'Node.js LTS'; Id = 'OpenJS.NodeJS.LTS';  Command = 'node' }
  @{ Label = 'Claude Code CLI'; Id = 'Anthropic.ClaudeCode'; Command = 'claude' }
)

function Update-CcAuditSessionPath {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Stop-CcAuditStep {
  param([string]$Label, [string]$Message)
  Write-Host ''
  Write-Host (Format-CcAuditStatusLine -Status FAIL -Message "$Label : $Message")
  exit 2
}

foreach ($tool in $Tools) {
  Write-CcAuditStepProgress -Label $tool.Label -Done 0 -Total 3 -Note 'détection'
  $version = Get-CcAuditToolVersion -Command $tool.Command
  if ($version) {
    Write-CcAuditStepProgress -Label $tool.Label -Done 3 -Total 3 -Note 'déjà présent'
    continue
  }
  Write-CcAuditStepProgress -Label $tool.Label -Done 1 -Total 3 -Note 'installation'
  & winget install --id $tool.Id --exact --silent --accept-package-agreements --accept-source-agreements | Out-Null
  $wingetCode = $LASTEXITCODE
  Update-CcAuditSessionPath
  # winget peut échouer alors que l'outil est présent (déjà installé : 0x8A15002B, installation annulée…) :
  # seul l'outil qui ne répond pas après coup arrête le script.
  if ($wingetCode -ne 0 -and -not (Get-CcAuditToolVersion -Command $tool.Command)) {
    Stop-CcAuditStep $tool.Label "winget install $($tool.Id) a échoué (code $wingetCode)"
  }
  Write-CcAuditStepProgress -Label $tool.Label -Done 2 -Total 3 -Note 'vérification'
  $version = Get-CcAuditToolVersion -Command $tool.Command
  if (-not $version) { Stop-CcAuditStep $tool.Label "$($tool.Command) introuvable après installation" }
  Write-CcAuditStepProgress -Label $tool.Label -Done 3 -Total 3 -Note $version
}

$label = 'Extension devops'
Write-CcAuditStepProgress -Label $label -Done 0 -Total 2 -Note 'ajout de l''extension'
& az extension add --name azure-devops --only-show-errors 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-CcAuditStep $label 'az extension add --name azure-devops a échoué' }
Write-CcAuditStepProgress -Label $label -Done 1 -Total 2 -Note 'configuration de l''organisation'
& az devops configure --defaults "organization=https://dev.azure.com/$Organization" 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-CcAuditStep $label 'az devops configure a échoué' }
$ext = (& az extension show --name azure-devops --query version -o tsv 2>$null)
Write-CcAuditStepProgress -Label $label -Done 2 -Total 2 -Note $ext
exit 0

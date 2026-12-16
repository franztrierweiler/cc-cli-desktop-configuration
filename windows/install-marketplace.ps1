# Ajoute une marketplace de plugins à Claude Code, puis installe chacun de ses plugins (portée utilisateur).
# Lançable seul. Code de sortie : 0 en cas de succès, 5 si une étape échoue.

param([Parameter(Mandatory)][string]$Url)

Import-Module "$PSScriptRoot\lib\CcAuditUi.psm1" -Force
Import-Module "$PSScriptRoot\lib\CcAuditMarketplace.psm1" -Force

function Stop-CcAuditStep {
  param([string]$Label, [string]$Message)
  Write-Host ''
  Write-Host (Format-CcAuditStatusLine -Status FAIL -Message "$Label : $Message")
  exit 5
}

if (-not (Test-CcAuditMarketplaceUrl -Url $Url)) { Stop-CcAuditStep 'Marketplace' "URL invalide : $Url" }
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { Stop-CcAuditStep 'Marketplace' 'commande claude introuvable' }

# Ajout de la marketplace (sans effet si elle est déjà déclarée).
$label = 'Marketplace'
Write-CcAuditStepProgress -Label $label -Done 0 -Total 2 -Note 'ajout'
$add = Get-CcAuditCliOutcome -Output @(& claude plugin marketplace add $Url --json 2>&1 | ForEach-Object { "$_" })
if ($add.Outcome -ne 'ok' -or -not $add.Marketplace) { Stop-CcAuditStep $label "ajout impossible : $($add.Message)" }
$name = $add.Marketplace

Write-CcAuditStepProgress -Label $label -Done 1 -Total 2 -Note 'lecture des plugins'
$list = (& claude plugin list --available --json 2>$null) -join "`n"
$plugins = @(Get-CcAuditMarketplacePlugins -ListJson $list -Marketplace $name)
if ($plugins.Count -eq 0) { Stop-CcAuditStep $label "aucun plugin trouvé dans $name" }
Write-CcAuditStepProgress -Label $label -Done 2 -Total 2 -Note "$name : $($plugins.Count) plugins"

# Installation de chaque plugin.
foreach ($id in $plugins) {
  $short = $id.Substring(0, $id.Length - $name.Length - 1)
  Write-CcAuditStepProgress -Label $short -Done 0 -Total 1 -Note 'installation'
  $r = Get-CcAuditCliOutcome -Output @(& claude plugin install $id --json -y 2>&1 | ForEach-Object { "$_" })
  if ($r.Outcome -ne 'ok') { Stop-CcAuditStep $short $r.Message }
  $note = if ($r.Message -match 'already installed') { 'déjà présent' } else { 'installé' }
  Write-CcAuditStepProgress -Label $short -Done 1 -Total 1 -Note $note
}
exit 0

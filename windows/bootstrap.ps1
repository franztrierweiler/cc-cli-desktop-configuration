# Amorçage sans Git : télécharge l'archive du dépôt depuis GitHub, l'extrait et lance le script chapeau.
# Usage, depuis PowerShell :
#   irm https://raw.githubusercontent.com/franztrierweiler/cc-cli-desktop-configuration/main/windows/bootstrap.ps1 | iex
# $env:CCAUDIT_CHECKONLY = '1' avant la commande : contrôles seuls, sans rien installer.
# $env:CCAUDIT_ORG = '<nom>' avant la commande : organisation Azure DevOps (sinon, elle est demandée).
# $env:CCAUDIT_MARKETPLACE = '<url>' avant la commande : marketplace de plugins (sinon, elle est demandée).

& {
  $ZipUrl  = 'https://github.com/franztrierweiler/cc-cli-desktop-configuration/archive/refs/heads/main.zip'
  $WorkDir = Join-Path $env:TEMP 'cc-audit-setup'
  $ZipFile = Join-Path $WorkDir 'depot.zip'
  $Setup   = Join-Path $WorkDir 'cc-cli-desktop-configuration-main\windows\setup-azure-devops.ps1'

  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  if (Test-Path $WorkDir) { Remove-Item $WorkDir -Recurse -Force }
  New-Item -ItemType Directory -Path $WorkDir | Out-Null

  Write-Host "Téléchargement de $ZipUrl"
  try {
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri $ZipUrl -OutFile $ZipFile -UseBasicParsing
    Expand-Archive -Path $ZipFile -DestinationPath $WorkDir -Force
  } catch {
    Write-Host "  [FAIL]  Téléchargement impossible : $($_.Exception.Message)"
    Write-Host "          -> Télécharger $ZipUrl à la main, l'extraire, puis lancer windows\setup-azure-devops.ps1 (voir le README)."
    $global:LASTEXITCODE = 4
    return
  }
  if (-not (Test-Path $Setup)) {
    Write-Host "  [FAIL]  Script chapeau absent de l'archive : $Setup"
    $global:LASTEXITCODE = 4
    return
  }
  Get-ChildItem $WorkDir -Recurse -File | Unblock-File

  # Exécution dans le processus courant : certains postes interdisent de lancer powershell.exe.
  # La politique d'exécution n'est levée que pour ce processus ; une GPO l'emporte (contrôlée ensuite).
  try { Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction Stop } catch { }
  $setupArgs = @{}
  if ($env:CCAUDIT_CHECKONLY -eq '1') { $setupArgs.CheckOnly = $true }
  if ($env:CCAUDIT_ORG) { $setupArgs.Organization = $env:CCAUDIT_ORG }
  if ($env:CCAUDIT_MARKETPLACE) { $setupArgs.MarketplaceUrl = $env:CCAUDIT_MARKETPLACE }
  & $Setup @setupArgs
  $global:LASTEXITCODE = $LASTEXITCODE
}

# Contrôles des prérequis d'un poste Windows pour Azure DevOps.
# Les fonctions Test-* reçoivent la mesure en paramètre (testables) ; les collecteurs Get-* interrogent le poste.

function New-CcAuditResult {
  param([string]$Name, [string]$Status, [string]$Message, [string]$Remedy = '')
  [pscustomobject]@{ Name = $Name; Status = $Status; Message = $Message; Remedy = $Remedy }
}

function Test-CcAuditWindowsBuild {
  param([Parameter(Mandatory)][int]$Build)
  if ($Build -ge 17763) { New-CcAuditResult 'Windows' 'OK' "Windows build $Build" }
  else { New-CcAuditResult 'Windows' 'FAIL' "Windows build $Build : 17763 (1809) minimum requis" 'Mettre à jour Windows, puis relancer.' }
}

function Test-CcAuditWinget {
  param([AllowNull()][AllowEmptyString()][string]$Version)
  if ([string]::IsNullOrWhiteSpace($Version)) {
    New-CcAuditResult 'winget' 'FAIL' 'winget introuvable' 'Installer "App Installer" depuis le Microsoft Store, puis relancer.'
  } else { New-CcAuditResult 'winget' 'OK' "winget $Version" }
}

function Test-CcAuditExecutionPolicy {
  param([Parameter(Mandatory)][string]$MachinePolicy, [Parameter(Mandatory)][string]$UserPolicy)
  $blocking = @('Restricted', 'AllSigned')
  $bad = @()
  if ($blocking -contains $MachinePolicy) { $bad += "MachinePolicy=$MachinePolicy" }
  if ($blocking -contains $UserPolicy) { $bad += "UserPolicy=$UserPolicy" }
  if ($bad.Count) {
    New-CcAuditResult 'ExecutionPolicy' 'FAIL' ("Politique d'exécution imposée par GPO : " + ($bad -join ', ')) 'Demander au support informatique d''autoriser les scripts (RemoteSigned).'
  } else { New-CcAuditResult 'ExecutionPolicy' 'OK' "Politique d'exécution : aucune GPO bloquante" }
}

function Test-CcAuditNetwork {
  param([Parameter(Mandatory)][hashtable]$Results)
  $down = @($Results.Keys | Where-Object { -not $Results[$_] } | Sort-Object)
  if ($down.Count) {
    New-CcAuditResult 'Réseau' 'FAIL' ('Réseau : injoignable(s) ' + ($down -join ', ')) 'Vérifier la connexion, le proxy ou le VPN, puis relancer.'
  } else { New-CcAuditResult 'Réseau' 'OK' ('Réseau : ' + (($Results.Keys | Sort-Object) -join ', ')) }
}

function Test-CcAuditEntraJoin {
  param([AllowNull()][string[]]$DsregOutput)
  $joined = @($DsregOutput | Where-Object { $_ -match '^\s*AzureAdJoined\s*:\s*YES\s*$' }).Count -gt 0
  $prt    = @($DsregOutput | Where-Object { $_ -match '^\s*AzureAdPrt\s*:\s*YES\s*$' }).Count -gt 0
  if ($joined -and $prt) { New-CcAuditResult 'EntraID' 'OK' 'Poste joint à Entra ID' }
  else { New-CcAuditResult 'EntraID' 'FAIL' "Poste non joint à Entra ID ou session sans jeton (AzureAdJoined=$joined, AzureAdPrt=$prt)" 'Ouvrir la session Windows avec le compte de l''entreprise, puis relancer.' }
}

function Test-CcAuditAdmin {
  param([Parameter(Mandatory)][bool]$IsAdmin)
  if ($IsAdmin) { New-CcAuditResult 'Admin' 'OK' 'Droits administrateur présents' }
  else { New-CcAuditResult 'Admin' 'WARN' "Droits administrateur absents : élévation demandée à l'installation" }
}

function Test-CcAuditDiskSpace {
  param([Parameter(Mandatory)][long]$FreeBytes)
  $go = [math]::Floor($FreeBytes / 1GB)
  if ($FreeBytes -ge 2GB) { New-CcAuditResult 'Disque' 'OK' "Espace disque : $go Go libres" }
  else { New-CcAuditResult 'Disque' 'WARN' "Espace disque : $go Go libres, 2 Go conseillés" }
}

function Test-CcAuditTool {
  param([Parameter(Mandatory)][string]$Name, [AllowNull()][AllowEmptyString()][string]$Version)
  if ([string]::IsNullOrWhiteSpace($Version)) { New-CcAuditResult $Name 'INFO' "$Name absent : sera installé" }
  else { New-CcAuditResult $Name 'INFO' "$Name $Version déjà installé : étape sautée" }
}

function Get-CcAuditSummary {
  param([Parameter(Mandatory)][object[]]$Results)
  $count = { param($s) @($Results | Where-Object { $_.Status -eq $s }).Count }
  [pscustomobject]@{ Ok = (& $count 'OK'); Warn = (& $count 'WARN'); Fail = (& $count 'FAIL'); Info = (& $count 'INFO') }
}

# --- Collecteurs ---

function Get-CcAuditWindowsBuild { [Environment]::OSVersion.Version.Build }

function Get-CcAuditWingetVersion {
  if (Get-Command winget -ErrorAction SilentlyContinue) { (& winget --version 2>$null | Select-Object -First 1) } else { $null }
}

function Test-CcAuditHostReachable {
  param([Parameter(Mandatory)][string]$HostName, [int]$TimeoutMs = 3000)
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $task = $client.ConnectAsync($HostName, 443)
    $task.Wait($TimeoutMs) -and $client.Connected
  } catch { $false } finally { $client.Dispose() }
}

function Get-CcAuditIsAdmin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-CcAuditFreeBytes {
  [long](Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free
}

function ConvertFrom-CcAuditAzVersion {
  # Version d'Azure CLI tirée de « az version -o json ». Pas de --query : Windows PowerShell 5.1
  # retire les guillemets internes de '"azure-cli"' et la requête devient invalide.
  param([AllowEmptyString()][string]$Json)
  try { ($Json | ConvertFrom-Json).'azure-cli' } catch { $null }
}

function Get-CcAuditToolVersion {
  param([Parameter(Mandatory)][ValidateSet('git', 'az', 'node', 'claude')][string]$Command)
  if (-not (Get-Command $Command -ErrorAction SilentlyContinue)) { return $null }
  try {
    switch ($Command) {
      'git'  { $v = (& git --version 2>$null) -replace '^git version\s+', '' }
      'az'   { $v = ConvertFrom-CcAuditAzVersion -Json ((& az version -o json 2>$null) -join "`n") }
      'node' { $v = (& node --version 2>$null) -replace '^v', '' }
      'claude' { $v = ((& claude --version 2>$null) -split '\s+')[0] }
    }
    if ($LASTEXITCODE -ne 0) { return $null }
    ($v | Select-Object -First 1)
  } catch { $null }
}

Export-ModuleMember -Function ConvertFrom-CcAuditAzVersion, Test-CcAuditWindowsBuild, Test-CcAuditWinget, Test-CcAuditExecutionPolicy, Test-CcAuditNetwork,
  Test-CcAuditEntraJoin, Test-CcAuditAdmin, Test-CcAuditDiskSpace, Test-CcAuditTool, Get-CcAuditSummary,
  Get-CcAuditWindowsBuild, Get-CcAuditWingetVersion, Test-CcAuditHostReachable, Get-CcAuditIsAdmin, Get-CcAuditFreeBytes, Get-CcAuditToolVersion

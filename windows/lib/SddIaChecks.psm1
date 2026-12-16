# Contrôles des prérequis d'un poste Windows pour Azure DevOps.
# Les fonctions Test-* reçoivent la mesure en paramètre (testables) ; les collecteurs Get-* interrogent le poste.

function New-SddIaResult {
  param([string]$Name, [string]$Status, [string]$Message, [string]$Remedy = '')
  [pscustomobject]@{ Name = $Name; Status = $Status; Message = $Message; Remedy = $Remedy }
}

function Test-SddIaWindowsBuild {
  param([Parameter(Mandatory)][int]$Build)
  if ($Build -ge 17763) { New-SddIaResult 'Windows' 'OK' "Windows build $Build" }
  else { New-SddIaResult 'Windows' 'FAIL' "Windows build $Build : 17763 (1809) minimum requis" 'Mettre à jour Windows, puis relancer.' }
}

function Test-SddIaWinget {
  param([AllowNull()][AllowEmptyString()][string]$Version)
  if ([string]::IsNullOrWhiteSpace($Version)) {
    New-SddIaResult 'winget' 'FAIL' 'winget introuvable' 'Installer "App Installer" depuis le Microsoft Store, puis relancer.'
  } else { New-SddIaResult 'winget' 'OK' "winget $Version" }
}

function Test-SddIaExecutionPolicy {
  param([Parameter(Mandatory)][string]$MachinePolicy, [Parameter(Mandatory)][string]$UserPolicy)
  $blocking = @('Restricted', 'AllSigned')
  $bad = @()
  if ($blocking -contains $MachinePolicy) { $bad += "MachinePolicy=$MachinePolicy" }
  if ($blocking -contains $UserPolicy) { $bad += "UserPolicy=$UserPolicy" }
  if ($bad.Count) {
    New-SddIaResult 'ExecutionPolicy' 'FAIL' ("Politique d'exécution imposée par GPO : " + ($bad -join ', ')) 'Demander au support informatique d''autoriser les scripts (RemoteSigned).'
  } else { New-SddIaResult 'ExecutionPolicy' 'OK' "Politique d'exécution : aucune GPO bloquante" }
}

function Test-SddIaNetwork {
  param([Parameter(Mandatory)][hashtable]$Results)
  $down = @($Results.Keys | Where-Object { -not $Results[$_] } | Sort-Object)
  if ($down.Count) {
    New-SddIaResult 'Réseau' 'FAIL' ('Réseau : injoignable(s) ' + ($down -join ', ')) 'Vérifier la connexion, le proxy ou le VPN, puis relancer.'
  } else { New-SddIaResult 'Réseau' 'OK' ('Réseau : ' + (($Results.Keys | Sort-Object) -join ', ')) }
}

function Test-SddIaEntraJoin {
  param([AllowNull()][string[]]$DsregOutput)
  $joined = @($DsregOutput | Where-Object { $_ -match '^\s*AzureAdJoined\s*:\s*YES\s*$' }).Count -gt 0
  $prt    = @($DsregOutput | Where-Object { $_ -match '^\s*AzureAdPrt\s*:\s*YES\s*$' }).Count -gt 0
  if ($joined -and $prt) { New-SddIaResult 'EntraID' 'OK' 'Poste joint à Entra ID' }
  else { New-SddIaResult 'EntraID' 'FAIL' "Poste non joint à Entra ID ou session sans jeton (AzureAdJoined=$joined, AzureAdPrt=$prt)" 'Ouvrir la session Windows avec le compte de l''entreprise, puis relancer.' }
}

function Test-SddIaAdmin {
  param([Parameter(Mandatory)][bool]$IsAdmin)
  if ($IsAdmin) { New-SddIaResult 'Admin' 'OK' 'Droits administrateur présents' }
  else { New-SddIaResult 'Admin' 'WARN' "Droits administrateur absents : élévation demandée à l'installation" }
}

function Test-SddIaDiskSpace {
  param([Parameter(Mandatory)][long]$FreeBytes)
  $go = [math]::Floor($FreeBytes / 1GB)
  if ($FreeBytes -ge 2GB) { New-SddIaResult 'Disque' 'OK' "Espace disque : $go Go libres" }
  else { New-SddIaResult 'Disque' 'WARN' "Espace disque : $go Go libres, 2 Go conseillés" }
}

function Test-SddIaTool {
  param([Parameter(Mandatory)][string]$Name, [AllowNull()][AllowEmptyString()][string]$Version)
  if ([string]::IsNullOrWhiteSpace($Version)) { New-SddIaResult $Name 'INFO' "$Name absent : sera installé" }
  else { New-SddIaResult $Name 'INFO' "$Name $Version déjà installé : étape sautée" }
}

function Get-SddIaSummary {
  param([Parameter(Mandatory)][object[]]$Results)
  $count = { param($s) @($Results | Where-Object { $_.Status -eq $s }).Count }
  [pscustomobject]@{ Ok = (& $count 'OK'); Warn = (& $count 'WARN'); Fail = (& $count 'FAIL'); Info = (& $count 'INFO') }
}

# --- Collecteurs ---

function Get-SddIaWindowsBuild { [Environment]::OSVersion.Version.Build }

function Get-SddIaWingetVersion {
  if (Get-Command winget -ErrorAction SilentlyContinue) { (& winget --version 2>$null | Select-Object -First 1) } else { $null }
}

function Test-SddIaHostReachable {
  param([Parameter(Mandatory)][string]$HostName, [int]$TimeoutMs = 3000)
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $task = $client.ConnectAsync($HostName, 443)
    $task.Wait($TimeoutMs) -and $client.Connected
  } catch { $false } finally { $client.Dispose() }
}

function Get-SddIaIsAdmin {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-SddIaFreeBytes {
  [long](Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free
}

function Get-SddIaToolVersion {
  param([Parameter(Mandatory)][ValidateSet('git', 'az', 'node')][string]$Command)
  if (-not (Get-Command $Command -ErrorAction SilentlyContinue)) { return $null }
  try {
    switch ($Command) {
      'git'  { $v = (& git --version 2>$null) -replace '^git version\s+', '' }
      'az'   { $v = (& az version --query '"azure-cli"' -o tsv 2>$null) }
      'node' { $v = (& node --version 2>$null) -replace '^v', '' }
    }
    if ($LASTEXITCODE -ne 0) { return $null }
    ($v | Select-Object -First 1)
  } catch { $null }
}

Export-ModuleMember -Function Test-SddIaWindowsBuild, Test-SddIaWinget, Test-SddIaExecutionPolicy, Test-SddIaNetwork,
  Test-SddIaEntraJoin, Test-SddIaAdmin, Test-SddIaDiskSpace, Test-SddIaTool, Get-SddIaSummary,
  Get-SddIaWindowsBuild, Get-SddIaWingetVersion, Test-SddIaHostReachable, Get-SddIaIsAdmin, Get-SddIaFreeBytes, Get-SddIaToolVersion

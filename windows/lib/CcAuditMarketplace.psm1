# Lecture des sorties JSON de « claude plugin » pour installer une marketplace et tous ses plugins.

function Test-CcAuditMarketplaceUrl {
  param([AllowEmptyString()][string]$Url)
  $Url -match '^https://\S+$'
}

function Get-CcAuditMarketplacePlugins {
  # Plugins de la marketplace, installés ou non, d'après « claude plugin list --available --json ».
  # -InstalledOnly : seulement les plugins déjà installés.
  param([Parameter(Mandatory)][string]$ListJson, [Parameter(Mandatory)][string]$Marketplace, [switch]$InstalledOnly)
  $d = $ListJson | ConvertFrom-Json
  $suffix = "@$Marketplace"
  $ids = @($d.installed | ForEach-Object { $_.id })
  if (-not $InstalledOnly) { $ids += @($d.available | ForEach-Object { $_.pluginId }) }
  @($ids | Where-Object { $_ -and $_.EndsWith($suffix) } | Sort-Object -Unique)
}

function Get-CcAuditMarketplaceName {
  # Nom de la marketplace déclarée avec cette URL, d'après « claude plugin marketplace list --json ».
  param([Parameter(Mandatory)][string]$ListJson, [Parameter(Mandatory)][string]$Url)
  $want = $Url.TrimEnd('/').ToLowerInvariant()
  # PowerShell 5.1 rend un tableau JSON comme un seul objet : le dérouler avant de filtrer.
  $items = foreach ($x in ($ListJson | ConvertFrom-Json)) { $x }
  $m = $items | Where-Object { $_.url -and $_.url.TrimEnd('/').ToLowerInvariant() -eq $want } | Select-Object -First 1
  if ($m) { $m.name } else { $null }
}

function Get-CcAuditCliOutcome {
  # Résultat d'une commande « claude plugin ... --json » : dernière ligne JSON de la sortie.
  param([AllowNull()][string[]]$Output)
  $line = @($Output | Where-Object { $_ -match '^\s*\{' }) | Select-Object -Last 1
  if ($line) {
    try {
      $j = $line | ConvertFrom-Json
      return [pscustomobject]@{ Outcome = [string]$j.outcome; Message = [string]$j.message; Marketplace = [string]$j.marketplace }
    } catch { }
  }
  [pscustomobject]@{ Outcome = 'error'; Message = (($Output | Select-Object -Last 1) -as [string]); Marketplace = '' }
}

Export-ModuleMember -Function Test-CcAuditMarketplaceUrl, Get-CcAuditMarketplacePlugins, Get-CcAuditMarketplaceName, Get-CcAuditCliOutcome

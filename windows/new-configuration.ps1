# Outil d'administration : ajoute un bloc chiffré de paramètres à commons/configurations.txt.
# Le code saisi ouvrira ce bloc au lancement du script chapeau (Windows et macOS).
# Le code n'est écrit nulle part : le conserver hors du dépôt.

param(
  [Parameter(Mandatory)][string]$Organization,
  [Parameter(Mandatory)][string]$MarketplaceUrl,
  [string]$Label = ''
)

Import-Module "$PSScriptRoot\lib\CcAuditSecret.psm1" -Force
$file = Join-Path $PSScriptRoot '..\commons\configurations.txt'

$secure = Read-Host "Code d'installation de cette configuration" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try { $code = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
if ($code.Length -lt 12) { Write-Host '[FAIL]  Code trop court : 12 caractères minimum.'; exit 1 }

# Un code qui ouvre déjà un bloc rendrait le second inaccessible : le premier bloc ouvert gagne.
$blocks = if (Test-Path $file) { Read-CcAuditConfigurationFile -Path $file } else { @() }
if ($blocks.Count -and (Find-CcAuditConfiguration -Blocks $blocks -Code $code)) {
  Write-Host '[FAIL]  Ce code ouvre déjà un bloc existant : choisir un autre code.'; exit 1
}

$json = [ordered]@{ organization = $Organization; marketplaceUrl = $MarketplaceUrl } | ConvertTo-Json -Compress
$block = Protect-CcAuditText -Text $json -Code $code
$code = $null
# Le libellé est un commentaire en clair : n'y mettre aucune information sensible.
$lines = @()
if ($Label) { $lines += "# $Label" }
$lines += $block
Add-Content -Path $file -Value $lines -Encoding UTF8
Write-Host "[OK]    Bloc ajouté à $file"

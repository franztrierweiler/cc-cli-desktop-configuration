Import-Module "$PSScriptRoot\..\lib\CcAuditMarketplace.psm1" -Force

$listJson = @'
{
  "installed": [
    { "id": "olq-doc@exemple-skills", "version": "1.5.0" },
    { "id": "superpowers@claude-plugins-official", "version": "7.0.2" }
  ],
  "available": [
    { "pluginId": "olq-qa@exemple-skills", "marketplaceName": "exemple-skills" },
    { "pluginId": "42crunch@claude-plugins-official", "marketplaceName": "claude-plugins-official" }
  ]
}
'@

$marketplacesJson = @'
[
  { "name": "claude-plugins-official", "source": "github", "repo": "anthropics/claude-plugins-official" },
  { "name": "exemple-skills", "source": "git", "url": "https://dev.azure.com/Org/<projet>/_git/<depot>" }
]
'@

Describe 'Get-CcAuditMarketplacePlugins' {
  It 'rend les plugins installes et disponibles de la seule marketplace demandee, tries' {
    $p = Get-CcAuditMarketplacePlugins -ListJson $listJson -Marketplace 'exemple-skills'
    ($p -join ',') | Should BeExactly 'olq-doc@exemple-skills,olq-qa@exemple-skills'
  }
  It 'avec -InstalledOnly, rend seulement les plugins installes' {
    $p = Get-CcAuditMarketplacePlugins -ListJson $listJson -Marketplace 'exemple-skills' -InstalledOnly
    ($p -join ',') | Should BeExactly 'olq-doc@exemple-skills'
  }
  It 'rend une liste vide pour une marketplace inconnue' {
    @(Get-CcAuditMarketplacePlugins -ListJson $listJson -Marketplace 'inconnue').Count | Should Be 0
  }
}

Describe 'Get-CcAuditMarketplaceName' {
  It 'retrouve le nom par l URL, sans tenir compte de la casse ni du / final' {
    Get-CcAuditMarketplaceName -ListJson $marketplacesJson -Url 'https://dev.azure.com/org/<projet>/_git/<depot>/' | Should BeExactly 'exemple-skills'
  }
  It 'rend $null pour une URL inconnue' {
    Get-CcAuditMarketplaceName -ListJson $marketplacesJson -Url 'https://exemple.com/x' | Should BeNullOrEmpty
  }
}

Describe 'Test-CcAuditMarketplaceUrl' {
  It 'accepte une URL https' { Test-CcAuditMarketplaceUrl -Url 'https://dev.azure.com/Org/<projet>/_git/<depot>' | Should Be $true }
  It 'refuse une URL http'   { Test-CcAuditMarketplaceUrl -Url 'http://dev.azure.com/Org/<projet>/_git/<depot>' | Should Be $false }
  It 'refuse une saisie vide' { Test-CcAuditMarketplaceUrl -Url '  ' | Should Be $false }
}

Describe 'Get-CcAuditCliOutcome' {
  It 'lit outcome et message de la derniere ligne JSON' {
    $r = Get-CcAuditCliOutcome -Output @('bruit', '{"command":"install","outcome":"ok","message":"done"}')
    $r.Outcome | Should BeExactly 'ok'; $r.Message | Should BeExactly 'done'
  }
  It 'rend outcome error si aucune ligne JSON' {
    (Get-CcAuditCliOutcome -Output @('Error: boom')).Outcome | Should BeExactly 'error'
  }
}

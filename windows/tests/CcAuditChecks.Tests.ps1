Import-Module "$PSScriptRoot\..\lib\CcAuditChecks.psm1" -Force

Describe 'Test-CcAuditWindowsBuild' {
  It 'OK a 17763'   { (Test-CcAuditWindowsBuild -Build 17763).Status | Should Be 'OK' }
  It 'FAIL a 17134' { (Test-CcAuditWindowsBuild -Build 17134).Status | Should Be 'FAIL' }
}

Describe 'Test-CcAuditWinget' {
  It 'FAIL si absent' { $r = Test-CcAuditWinget -Version $null; $r.Status | Should Be 'FAIL'; $r.Remedy | Should Match 'App Installer' }
  It 'OK si present'  { (Test-CcAuditWinget -Version 'v1.30.320').Status | Should Be 'OK' }
}

Describe 'Test-CcAuditExecutionPolicy' {
  It 'OK sans GPO'          { (Test-CcAuditExecutionPolicy -MachinePolicy 'Undefined' -UserPolicy 'Undefined').Status | Should Be 'OK' }
  It 'FAIL GPO AllSigned'   { (Test-CcAuditExecutionPolicy -MachinePolicy 'AllSigned' -UserPolicy 'Undefined').Status | Should Be 'FAIL' }
  It 'FAIL GPO utilisateur' { (Test-CcAuditExecutionPolicy -MachinePolicy 'Undefined' -UserPolicy 'Restricted').Status | Should Be 'FAIL' }
}

Describe 'Test-CcAuditNetwork' {
  It 'FAIL nomme l hote injoignable' {
    $r = Test-CcAuditNetwork -Results @{ 'dev.azure.com' = $true; 'github.com' = $false }
    $r.Status | Should Be 'FAIL'; $r.Message | Should Match 'github\.com'
  }
}

Describe 'Test-CcAuditEntraJoin' {
  It 'OK malgre indentation et espaces' {
    (Test-CcAuditEntraJoin -DsregOutput @('         AzureAdJoined : YES', '            AzureAdPrt :  YES')).Status | Should Be 'OK'
  }
  It 'FAIL si PRT absent' {
    (Test-CcAuditEntraJoin -DsregOutput @('AzureAdJoined : YES', 'AzureAdPrt : NO')).Status | Should Be 'FAIL'
  }
}

Describe 'Avertissements' {
  It 'Admin absent'   { (Test-CcAuditAdmin -IsAdmin $false).Status | Should Be 'WARN' }
  It 'Disque < 2 Go'  { (Test-CcAuditDiskSpace -FreeBytes 1GB).Status | Should Be 'WARN' }
  It 'Disque >= 2 Go' { (Test-CcAuditDiskSpace -FreeBytes 2GB).Status | Should Be 'OK' }
}

Describe 'Get-CcAuditSummary' {
  It 'compte par statut' {
    $s = Get-CcAuditSummary -Results @([pscustomobject]@{Status='OK'}, [pscustomobject]@{Status='OK'}, [pscustomobject]@{Status='FAIL'})
    $s.Ok | Should Be 2; $s.Fail | Should Be 1; $s.Warn | Should Be 0
  }
}

Describe 'ConvertFrom-CcAuditAzVersion' {
  It 'lit la version azure-cli de « az version -o json »' {
    ConvertFrom-CcAuditAzVersion -Json '{ "azure-cli": "2.90.0", "azure-cli-core": "2.90.0", "extensions": { "azure-devops": "1.0.8" } }' | Should BeExactly '2.90.0'
  }
  It 'rend $null pour une sortie non JSON' {
    ConvertFrom-CcAuditAzVersion -Json 'ERROR: boom' | Should BeNullOrEmpty
  }
}

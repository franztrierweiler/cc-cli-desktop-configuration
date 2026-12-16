Import-Module "$PSScriptRoot\..\lib\SddIaChecks.psm1" -Force

Describe 'Test-SddIaWindowsBuild' {
  It 'OK a 17763'   { (Test-SddIaWindowsBuild -Build 17763).Status | Should Be 'OK' }
  It 'FAIL a 17134' { (Test-SddIaWindowsBuild -Build 17134).Status | Should Be 'FAIL' }
}

Describe 'Test-SddIaWinget' {
  It 'FAIL si absent' { $r = Test-SddIaWinget -Version $null; $r.Status | Should Be 'FAIL'; $r.Remedy | Should Match 'App Installer' }
  It 'OK si present'  { (Test-SddIaWinget -Version 'v1.30.320').Status | Should Be 'OK' }
}

Describe 'Test-SddIaExecutionPolicy' {
  It 'OK sans GPO'          { (Test-SddIaExecutionPolicy -MachinePolicy 'Undefined' -UserPolicy 'Undefined').Status | Should Be 'OK' }
  It 'FAIL GPO AllSigned'   { (Test-SddIaExecutionPolicy -MachinePolicy 'AllSigned' -UserPolicy 'Undefined').Status | Should Be 'FAIL' }
  It 'FAIL GPO utilisateur' { (Test-SddIaExecutionPolicy -MachinePolicy 'Undefined' -UserPolicy 'Restricted').Status | Should Be 'FAIL' }
}

Describe 'Test-SddIaNetwork' {
  It 'FAIL nomme l hote injoignable' {
    $r = Test-SddIaNetwork -Results @{ 'dev.azure.com' = $true; 'github.com' = $false }
    $r.Status | Should Be 'FAIL'; $r.Message | Should Match 'github\.com'
  }
}

Describe 'Test-SddIaEntraJoin' {
  It 'OK malgre indentation et espaces' {
    (Test-SddIaEntraJoin -DsregOutput @('         AzureAdJoined : YES', '            AzureAdPrt :  YES')).Status | Should Be 'OK'
  }
  It 'FAIL si PRT absent' {
    (Test-SddIaEntraJoin -DsregOutput @('AzureAdJoined : YES', 'AzureAdPrt : NO')).Status | Should Be 'FAIL'
  }
}

Describe 'Avertissements' {
  It 'Admin absent'   { (Test-SddIaAdmin -IsAdmin $false).Status | Should Be 'WARN' }
  It 'Disque < 2 Go'  { (Test-SddIaDiskSpace -FreeBytes 1GB).Status | Should Be 'WARN' }
  It 'Disque >= 2 Go' { (Test-SddIaDiskSpace -FreeBytes 2GB).Status | Should Be 'OK' }
}

Describe 'Get-SddIaSummary' {
  It 'compte par statut' {
    $s = Get-SddIaSummary -Results @([pscustomobject]@{Status='OK'}, [pscustomobject]@{Status='OK'}, [pscustomobject]@{Status='FAIL'})
    $s.Ok | Should Be 2; $s.Fail | Should Be 1; $s.Warn | Should Be 0
  }
}

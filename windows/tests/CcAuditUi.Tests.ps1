Import-Module "$PSScriptRoot\..\lib\CcAuditUi.psm1" -Force

Describe 'Format-CcAuditProgressBar' {
  It '50 %'   { Format-CcAuditProgressBar -Done 1 -Total 2 | Should BeExactly ('[' + ('▒'*15) + ('·'*15) + ']  50%') }
  It '0 %'    { Format-CcAuditProgressBar -Done 0 -Total 3 | Should BeExactly ('[' + ('·'*30) + ']   0%') }
  It '100 %'  { Format-CcAuditProgressBar -Done 3 -Total 3 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'Total 0 donne 100 %' { Format-CcAuditProgressBar -Done 0 -Total 0 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'Done > Total plafonne a 100 %' { Format-CcAuditProgressBar -Done 5 -Total 3 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'arrondit vers le bas : 1/3 donne 10 cases et 33 %' { Format-CcAuditProgressBar -Done 1 -Total 3 | Should BeExactly ('[' + ('▒'*10) + ('·'*20) + ']  33%') }
}

Describe 'Format-CcAuditStatusLine' {
  It 'OK'   { Format-CcAuditStatusLine -Status OK -Message 'x'   | Should BeExactly '  [OK]    x' }
  It 'WARN' { Format-CcAuditStatusLine -Status WARN -Message 'x' | Should BeExactly '  [WARN]  x' }
  It 'FAIL' { Format-CcAuditStatusLine -Status FAIL -Message 'x' | Should BeExactly '  [FAIL]  x' }
}

Describe 'Format-CcAuditStepLine' {
  It 'aligne le libelle sur 22 caracteres' {
    Format-CcAuditStepLine -Label 'Git' -Done 1 -Total 1 -Note 'déjà présent' |
      Should BeExactly ('  Git ' + ('.'*18) + ' [' + ('▒'*30) + '] 100%   déjà présent')
  }
}

Describe 'Get-CcAuditBanner' {
  It 'contient la version et 8 lignes' {
    $b = Get-CcAuditBanner -Version '1.0.0'
    $b.Count | Should Be 8
    ($b -join "`n") | Should Match 'v1\.0\.0'
    $b[1] | Should BeExactly '  ___   ___'
    $b[4] | Should BeExactly ' \___| \___|   cli desktop configuration'
  }
}

Describe 'Format-CcAuditDuration' {
  It 'moins d une minute' { Format-CcAuditDuration -Duration ([timespan]::FromSeconds(12))  | Should BeExactly '12 s' }
  It 'minutes et secondes' { Format-CcAuditDuration -Duration ([timespan]::FromSeconds(252)) | Should BeExactly '4 min 12 s' }
}

Describe 'Format-CcAuditConclusion' {
  $c = Format-CcAuditConclusion -Title 'POSTE PRÊT' -Duration ([timespan]::FromSeconds(252)) -Details @('Ligne A', 'Ligne B')
  It 'encadre par deux regles de 78 =' { $c[0] | Should BeExactly ('=' * 78); $c[-1] | Should BeExactly ('=' * 78) }
  It 'titre a gauche, duree alignee a droite sur 78 colonnes' {
    $c[1] | Should BeExactly ('  POSTE PRÊT' + (' ' * (78 - 12 - 18)) + 'Durée : 4 min 12 s')
  }
  It 'details indentes de 2 espaces' { $c[2] | Should BeExactly '  Ligne A'; $c[3] | Should BeExactly '  Ligne B' }
  It 'compte 3 + details lignes' { $c.Count | Should Be 5 }
}

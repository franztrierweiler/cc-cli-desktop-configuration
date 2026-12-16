Import-Module "$PSScriptRoot\..\lib\SddIaUi.psm1" -Force

Describe 'Format-SddIaProgressBar' {
  It '50 %'   { Format-SddIaProgressBar -Done 1 -Total 2 | Should BeExactly ('[' + ('▒'*15) + ('·'*15) + ']  50%') }
  It '0 %'    { Format-SddIaProgressBar -Done 0 -Total 3 | Should BeExactly ('[' + ('·'*30) + ']   0%') }
  It '100 %'  { Format-SddIaProgressBar -Done 3 -Total 3 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'Total 0 donne 100 %' { Format-SddIaProgressBar -Done 0 -Total 0 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'Done > Total plafonne a 100 %' { Format-SddIaProgressBar -Done 5 -Total 3 | Should BeExactly ('[' + ('▒'*30) + '] 100%') }
  It 'arrondit vers le bas : 1/3 donne 10 cases et 33 %' { Format-SddIaProgressBar -Done 1 -Total 3 | Should BeExactly ('[' + ('▒'*10) + ('·'*20) + ']  33%') }
}

Describe 'Format-SddIaStatusLine' {
  It 'OK'   { Format-SddIaStatusLine -Status OK -Message 'x'   | Should BeExactly '  [OK]    x' }
  It 'WARN' { Format-SddIaStatusLine -Status WARN -Message 'x' | Should BeExactly '  [WARN]  x' }
  It 'FAIL' { Format-SddIaStatusLine -Status FAIL -Message 'x' | Should BeExactly '  [FAIL]  x' }
}

Describe 'Format-SddIaStepLine' {
  It 'aligne le libelle sur 22 caracteres' {
    Format-SddIaStepLine -Label 'Git' -Done 1 -Total 1 -Note 'déjà présent' |
      Should BeExactly ('  Git ' + ('.'*18) + ' [' + ('▒'*30) + '] 100%   déjà présent')
  }
}

Describe 'Get-SddIaBanner' {
  It 'contient la version et 8 lignes' {
    $b = Get-SddIaBanner -Version '1.0.0'
    $b.Count | Should Be 8
    ($b -join "`n") | Should Match 'v1\.0\.0'
    $b[1] | Should BeExactly ' ___  ___   ___        ___    _               _    _   _  ___   ___  _____'
  }
}

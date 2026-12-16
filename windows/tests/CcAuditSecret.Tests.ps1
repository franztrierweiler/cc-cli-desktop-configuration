Import-Module "$PSScriptRoot\..\lib\CcAuditSecret.psm1" -Force

Describe 'Protect-CcAuditText / Unprotect-CcAuditText' {
  $payload = Protect-CcAuditText -Text 'Organisation-Exemple' -Code 'code-de-test'

  It 'retrouve le texte avec le bon code' {
    Unprotect-CcAuditText -Payload $payload -Code 'code-de-test' | Should BeExactly 'Organisation-Exemple'
  }
  It 'rend $null avec un mauvais code' {
    Unprotect-CcAuditText -Payload $payload -Code 'mauvais-code' | Should BeNullOrEmpty
  }
  It 'rend $null si le texte chiffre est altere' {
    $parts = $payload.Split(':')
    $bytes = [Convert]::FromBase64String($parts[3]); $bytes[0] = $bytes[0] -bxor 1
    $parts[3] = [Convert]::ToBase64String($bytes)
    Unprotect-CcAuditText -Payload ($parts -join ':') -Code 'code-de-test' | Should BeNullOrEmpty
  }
  It 'rend $null pour une charge mal formee' {
    Unprotect-CcAuditText -Payload 'pas-une-charge' -Code 'code-de-test' | Should BeNullOrEmpty
  }
  It 'produit une charge differente a chaque chiffrement (sel et IV aleatoires)' {
    Protect-CcAuditText -Text 'x' -Code 'c' | Should Not Be (Protect-CcAuditText -Text 'x' -Code 'c')
  }
  It 'prefixe la charge par sa version de format' {
    $payload | Should Match '^v1:'
  }
  It 'conserve les accents' {
    $p = Protect-CcAuditText -Text 'dépôt' -Code 'c'
    Unprotect-CcAuditText -Payload $p -Code 'c' | Should BeExactly 'dépôt'
  }
}

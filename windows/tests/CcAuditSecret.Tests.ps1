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

Describe 'Find-CcAuditConfiguration' {
  $b1 = Protect-CcAuditText -Text '{"organization":"OrgA","marketplaceUrl":"https://dev.azure.com/OrgA/P/_git/M"}' -Code 'code-a'
  $b2 = Protect-CcAuditText -Text '{"organization":"OrgB","marketplaceUrl":"https://dev.azure.com/OrgB/P/_git/M"}' -Code 'code-b'

  It 'ouvre le bloc correspondant au code, meme s il n est pas le premier' {
    $c = Find-CcAuditConfiguration -Blocks @($b1, $b2) -Code 'code-b'
    $c.Organization | Should BeExactly 'OrgB'
    $c.MarketplaceUrl | Should BeExactly 'https://dev.azure.com/OrgB/P/_git/M'
    $c.Index | Should Be 2
    $c.Count | Should Be 2
  }
  It 'rend $null si aucun bloc ne s ouvre' {
    Find-CcAuditConfiguration -Blocks @($b1, $b2) -Code 'aucun' | Should BeNullOrEmpty
  }
  It 'signale chaque action crypto dans l ordre' {
    $script:steps = @()
    $null = Find-CcAuditConfiguration -Blocks @($b1, $b2) -Code 'code-b' -OnStep { param($i, $n, $action, $ok) $script:steps += "$i/$n $action $ok" }
    ($script:steps -join ';') | Should BeExactly '1/2 derive True;1/2 verify False;2/2 derive True;2/2 verify True;2/2 decrypt True'
  }
}

Describe 'Read-CcAuditConfigurationFile' {
  It 'ignore les commentaires et les lignes vides' {
    $f = Join-Path $env:TEMP 'cc-audit-test-config.txt'
    Set-Content -Path $f -Value @('# commentaire', '', 'v1:a:b:c:d', '  v1:e:f:g:h  ') -Encoding UTF8
    (Read-CcAuditConfigurationFile -Path $f) -join ',' | Should BeExactly 'v1:a:b:c:d,v1:e:f:g:h'
    Remove-Item $f
  }
}

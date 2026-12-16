# Chiffrement des paramètres sensibles par un code d'installation.
# Clé dérivée par PBKDF2-SHA256 (sel aléatoire), AES-256-CBC puis HMAC-SHA256 (chiffrer puis authentifier).
# Format de la charge : v1:<sel>:<iv>:<chiffré>:<hmac>, chaque partie en Base64.

$script:Iterations = 200000

function Get-CcAuditKeys {
  param([string]$Code, [byte[]]$Salt)
  $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes(
    $Code, $Salt, $script:Iterations, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
  try {
    $bytes = $kdf.GetBytes(64)
    @{ Enc = [byte[]]$bytes[0..31]; Mac = [byte[]]$bytes[32..63] }
  } finally { $kdf.Dispose() }
}

function Get-CcAuditMac {
  param([byte[]]$Key, [byte[]]$Data)
  $h = New-Object System.Security.Cryptography.HMACSHA256 (, $Key)
  try { $h.ComputeHash($Data) } finally { $h.Dispose() }
}

function Protect-CcAuditText {
  param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][string]$Code)
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  $salt = New-Object byte[] 16; $rng.GetBytes($salt); $rng.Dispose()
  $keys = Get-CcAuditKeys -Code $Code -Salt $salt
  $aes = [System.Security.Cryptography.Aes]::Create()
  try {
    $aes.Key = $keys.Enc; $aes.GenerateIV()
    $plain = [Text.Encoding]::UTF8.GetBytes($Text)
    $enc = $aes.CreateEncryptor()
    $cipher = $enc.TransformFinalBlock($plain, 0, $plain.Length)
    $iv = $aes.IV
  } finally { $aes.Dispose() }
  $mac = Get-CcAuditMac -Key $keys.Mac -Data ([byte[]]($salt + $iv + $cipher))
  'v1:' + ((@($salt, $iv, $cipher, $mac) | ForEach-Object { [Convert]::ToBase64String($_) }) -join ':')
}

function Unprotect-CcAuditText {
  # Rend le texte, ou $null si le code est faux ou la charge altérée ou mal formée.
  param([Parameter(Mandatory)][string]$Payload, [Parameter(Mandatory)][AllowEmptyString()][string]$Code)
  try {
    $parts = $Payload.Split(':')
    if ($parts.Count -ne 5 -or $parts[0] -ne 'v1') { return $null }
    $salt, $iv, $cipher, $mac = $parts[1..4] | ForEach-Object { , [Convert]::FromBase64String($_) }
    $keys = Get-CcAuditKeys -Code $Code -Salt $salt
    $expected = Get-CcAuditMac -Key $keys.Mac -Data ([byte[]]($salt + $iv + $cipher))
    # Comparaison en temps constant.
    $diff = $expected.Length -bxor $mac.Length
    for ($i = 0; $i -lt [math]::Min($expected.Length, $mac.Length); $i++) { $diff = $diff -bor ($expected[$i] -bxor $mac[$i]) }
    if ($diff -ne 0) { return $null }
    $aes = [System.Security.Cryptography.Aes]::Create()
    try {
      $aes.Key = $keys.Enc; $aes.IV = $iv
      $plain = $aes.CreateDecryptor().TransformFinalBlock($cipher, 0, $cipher.Length)
    } finally { $aes.Dispose() }
    [Text.Encoding]::UTF8.GetString($plain)
  } catch { $null }
}

Export-ModuleMember -Function Protect-CcAuditText, Unprotect-CcAuditText

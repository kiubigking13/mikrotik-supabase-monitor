# Generates a cryptographically random 64-character hexadecimal device token.
$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try {
    $rng.GetBytes($bytes)
    $token = ([BitConverter]::ToString($bytes) -replace '-', '').ToLowerInvariant()
    Write-Output $token
}
finally {
    $rng.Dispose()
}

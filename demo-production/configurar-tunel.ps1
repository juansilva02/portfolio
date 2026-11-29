$ErrorActionPreference = 'Stop'
$uri = 'https://api.cloudflare.com/client/v4/accounts/93b35f34d70e99ee00fbd61df696b2be/cfd_tunnel/56cc4242-f586-4c41-af08-8062ba52d31b/configurations'
$secret = Read-Host 'Pega el token temporal de Cloudflare y pulsa Enter' -AsSecureString
try {
    $headers = @{ Authorization = 'Bearer ' + ([PSCredential]::new('token', $secret)).GetNetworkCredential().Password }
    $current = Invoke-RestMethod -Uri $uri -Headers $headers
    if (!$current.success) { throw 'No se pudo leer el tunel.' }
    $cfg = $current.result.config
    $rules = @($cfg.ingress)
    # Public .com hosts retain the existing private TLS identity and CA.
    $reference = @($rules | Where-Object { $_.hostname -eq 'demo.zuzudev.pro' -and !$_.path })
    if ($reference.Count -ne 1 -or $reference[0].service -ne 'https://127.0.0.1:9444' -or !$reference[0].originRequest.caPool -or $reference[0].originRequest.noTLSVerify -or $reference[0].originRequest.originServerName -ne 'demo.zuzudev.pro' -or $reference[0].originRequest.httpHostHeader) { throw 'Revisar la ruta TLS de referencia.' }
    if ($rules[-1].hostname -or $rules[-1].service -ne 'http_status:404') { throw 'Revisar la regla final.' }
    $names = @('auth-demos.zuzudev.com', 'api-demos.zuzudev.com')
    $newRules = @($rules[0..($rules.Count-2)])
    foreach ($name in $names) {
        $existing = @($rules | Where-Object { $_.hostname -eq $name })
        if ($existing.Count) {
            if ($existing.Count -ne 1 -or $existing[0].path -or $existing[0].service -ne $reference[0].service -or $existing[0].originRequest.caPool -ne $reference[0].originRequest.caPool -or $existing[0].originRequest.originServerName -ne 'demo.zuzudev.pro' -or $existing[0].originRequest.noTLSVerify -or $existing[0].originRequest.httpHostHeader) { throw "Revisar ruta existente: $name" }
            continue
        }
        $copy = $reference[0] | ConvertTo-Json -Depth 64 | ConvertFrom-Json
        $copy.hostname = $name
        $newRules += $copy
    }
    if ($newRules.Count -ne $rules.Count-1) {
        $cfg.ingress = $newRules + @($rules[-1])
        $saved = Invoke-RestMethod -Method Put -Uri $uri -Headers $headers -ContentType 'application/json' -Body (@{config=$cfg} | ConvertTo-Json -Depth 64)
        if (!$saved.success) { throw 'Cloudflare no confirmo el cambio.' }
    }
    for ($i=0; $i -lt 15; $i++) {
        $local = Invoke-RestMethod 'http://127.0.0.1:20241/config'
        $ok = @($local.config.ingress | Where-Object { $_.hostname -in $names -and !$_.path -and $_.service -eq $reference[0].service -and $_.originRequest.caPool -eq $reference[0].originRequest.caPool -and $_.originRequest.originServerName -eq 'demo.zuzudev.pro' -and !$_.originRequest.noTLSVerify -and !$_.originRequest.httpHostHeader })
        if ($ok.Count -eq 2) { Write-Host 'OK: API y altas .com recibidas con TLS verificado.'; return }
        Start-Sleep -Seconds 2
    }
    throw 'No se pudieron verificar las rutas en el conector local.'
} finally {
    Remove-Variable headers -ErrorAction SilentlyContinue
    $secret.Dispose()
}

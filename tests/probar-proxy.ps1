param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^https://')]
    [string] $VercelBaseUrl,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^https://')]
    [string] $PagesOrigin
)

$ErrorActionPreference = 'Stop'
$base = $VercelBaseUrl.TrimEnd('/')

function Assert-Contains([string] $Value, [string] $Expected, [string] $Name) {
    if (-not $Value -or $Value -notlike "*$Expected*") {
        throw "Falló ${Name}: esperado '$Expected', recibido '$Value'."
    }
}

function Assert-NoStore($Response, [string] $Name) {
    $cacheControl = [string] $Response.Headers['Cache-Control']
    Assert-Contains $cacheControl 'no-store' "$Name Cache-Control"
    $vercelCache = [string] $Response.Headers['x-vercel-cache']
    if ($vercelCache -eq 'HIT') {
        throw "$Name llegó desde caché Vercel (x-vercel-cache: HIT)."
    }
}

Write-Host '1/3 OPTIONS /api/intentos'
$preflightHeaders = @{
    Origin = $PagesOrigin
    'Access-Control-Request-Method' = 'POST'
    'Access-Control-Request-Headers' = 'authorization,content-type'
}
$options = Invoke-WebRequest -Uri "$base/api/intentos" -Method Options -Headers $preflightHeaders
if ($options.StatusCode -lt 200 -or $options.StatusCode -ge 300) {
    throw "OPTIONS devolvió HTTP $($options.StatusCode), se esperaba 2xx."
}
Assert-Contains ([string] $options.Headers['Access-Control-Allow-Origin']) $PagesOrigin 'Access-Control-Allow-Origin'
Assert-Contains ([string] $options.Headers['Access-Control-Allow-Methods']) 'POST' 'Access-Control-Allow-Methods'
Assert-Contains ([string] $options.Headers['Access-Control-Allow-Headers']) 'authorization' 'Access-Control-Allow-Headers'
Assert-NoStore $options 'OPTIONS'

Write-Host '2/3 GET /api/health'
$corsHeaders = @{ Origin = $PagesOrigin }
$health = Invoke-WebRequest -Uri "$base/api/health" -Method Get -Headers $corsHeaders
if ($health.StatusCode -ne 200) { throw "Health devolvió HTTP $($health.StatusCode)." }
$healthJson = $health.Content | ConvertFrom-Json
if ($healthJson.status -ne 'ok') { throw 'La respuesta de /api/health no indica status=ok.' }
Assert-Contains ([string] $health.Headers['Access-Control-Allow-Origin']) $PagesOrigin 'Health Access-Control-Allow-Origin'
Assert-NoStore $health 'Health'

Write-Host '3/3 GET /api/intentos/ultimos?limite=10'
$history = Invoke-WebRequest -Uri "$base/api/intentos/ultimos?limite=10" -Method Get -Headers $corsHeaders
if ($history.StatusCode -ne 200) { throw "Histórico devolvió HTTP $($history.StatusCode)." }
Assert-Contains ([string] $history.Headers['Access-Control-Allow-Origin']) $PagesOrigin 'Histórico Access-Control-Allow-Origin'
Assert-NoStore $history 'Histórico'

Write-Host 'OK: preflight CORS, health e histórico respondieron a través de Vercel.'
Write-Warning 'Esta prueba es de solo lectura; no verifica forwarding Bearer/cuerpo para escrituras. Sigue el caso manual documentado en README.md.'

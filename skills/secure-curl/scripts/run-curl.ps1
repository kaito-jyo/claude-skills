<#
.SYNOPSIS
  Runs curl.exe with HTTP Basic credentials taken from the local secrets file,
  without the caller (an AI agent) ever seeing them.

.DESCRIPTION
  - Credentials come from <Auth>_USER / <Auth>_PASS in the secrets file (dotenv).
  - The request may only go to hosts listed in <SYSTEM>_<ENV>_HOSTS in the same file.
  - Credentials are passed to curl on stdin (-K -), never on the command line.
  - Every secret value (and the Base64 / URL-encoded forms of the credentials) is
    replaced with <secret>NAME</secret> in the output. Authorization, Cookie and
    Set-Cookie headers and token-like JSON fields are masked too.
  - Prints the status code, the response headers and the response body.

.EXAMPLE
  run-curl.ps1 -Auth SYSA_IT_API -Url https://it.example.jp/api/orders
  run-curl.ps1 -Auth SYSA_IT_API -Url https://it.example.jp/api/orders -Method POST -Header 'Content-Type: application/json' -DataFile .\body.json
#>
param(
  [Parameter(Mandatory = $true)][string]$Auth,
  [Parameter(Mandatory = $true)][string]$Url,
  [ValidateSet('GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS')][string]$Method = 'GET',
  [string[]]$Header = @(),
  [string]$Data,
  [string]$DataFile,
  [int]$MaxTime = 60,
  [int]$MaxBodyChars = 20000,
  [switch]$FollowRedirects,
  [switch]$Insecure,
  [switch]$AllowHttp,
  [string]$SecretsFile = (Join-Path $env:USERPROFILE '.secrets\web-login.env')
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

function Fail([string]$msg) { Write-Output "ERROR: $msg"; exit 2 }

# powershell -File passes one string per parameter, so several headers come as 'A: 1||B: 2'
$Header = @($Header | ForEach-Object { $_ -split '\|\|' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })

# --- input checks (no secrets involved yet) ---------------------------------
if ($Auth -notmatch '^[A-Z0-9]+_(DEV|IT|ST)_[A-Z0-9_]+$') {
  Fail "-Auth must look like <SYSTEM>_<DEV|IT|ST>_<USER>, e.g. SYSA_IT_API (got '$Auth')."
}
$parts = $Auth.Split('_')
$hostsKey = "$($parts[0])_$($parts[1])_HOSTS"

try { $uri = [Uri]$Url } catch { Fail "Not a valid URL: $Url" }
if (-not $uri.IsAbsoluteUri) { Fail "URL must be absolute: $Url" }
if ($uri.Scheme -ne 'https' -and -not ($uri.Scheme -eq 'http' -and $AllowHttp)) {
  Fail "Only https is allowed (Basic credentials travel in clear text over http). Use -AllowHttp only for a test server where that is acceptable."
}
if ($uri.UserInfo) { Fail "Do not put credentials in the URL." }

foreach ($h in $Header) {
  if ($h -match '^\s*(Proxy-)?Authorization\s*:' -or $h -match '^\s*Cookie\s*:') {
    Fail "Do not pass Authorization or Cookie headers; -Auth supplies the credentials."
  }
}
if ($Data -and $DataFile) { Fail "Use -Data or -DataFile, not both." }

$curl = (Get-Command curl.exe -ErrorAction SilentlyContinue).Source
if (-not $curl) { Fail "curl.exe not found." }

# --- secrets -----------------------------------------------------------------
if (-not (Test-Path -LiteralPath $SecretsFile)) { Fail "Secrets file not found." }
$secretsDir = (Resolve-Path -LiteralPath (Split-Path -Parent $SecretsFile)).Path.TrimEnd('\') + '\'
if ($DataFile) {
  $df = (Resolve-Path -LiteralPath $DataFile -ErrorAction SilentlyContinue)
  if (-not $df) { Fail "Data file not found: $DataFile" }
  if ($df.Path.StartsWith($secretsDir, [StringComparison]::OrdinalIgnoreCase)) { Fail "Data file must not come from the secrets folder." }
}

$secrets = @{}
foreach ($line in [IO.File]::ReadAllLines($SecretsFile, [Text.Encoding]::UTF8)) {
  $l = $line.Trim().TrimStart([char]0xFEFF)
  if (-not $l -or $l.StartsWith('#')) { continue }
  $i = $l.IndexOf('=')
  if ($i -lt 1) { continue }
  $k = $l.Substring(0, $i).Trim()
  $v = $l.Substring($i + 1).Trim()
  if ($v.Length -ge 2 -and (($v[0] -eq '"' -and $v[-1] -eq '"') -or ($v[0] -eq "'" -and $v[-1] -eq "'"))) { $v = $v.Substring(1, $v.Length - 2) }
  $secrets[$k] = $v
}

$userKey = "${Auth}_USER"; $passKey = "${Auth}_PASS"
$missing = @($userKey, $passKey, $hostsKey | Where-Object { -not $secrets.ContainsKey($_) -or -not $secrets[$_] })
if ($missing.Count) { Fail ("Missing in the secrets file: " + ($missing -join ', ') + ". Ask the user to add them.") }

$allowed = $secrets[$hostsKey].Split(',') | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ }
$hostName = $uri.Host.ToLowerInvariant()
$ok = $false
foreach ($a in $allowed) {
  if ($a.StartsWith('*.')) { if ($hostName.EndsWith($a.Substring(1))) { $ok = $true } }
  elseif ($hostName -eq $a) { $ok = $true }
}
if (-not $ok) { Fail "Host '$hostName' is not in $hostsKey. Allowed: $($allowed -join ', ')" }

$user = $secrets[$userKey]; $pass = $secrets[$passKey]

# --- redaction table -----------------------------------------------------------
$redact = New-Object System.Collections.Generic.List[object]
function Add-Redact([string]$value, [string]$name) {
  if (-not $value) { return }
  # the value as typed, plus the forms a server may echo it in: URL-encoded, JSON-escaped, HTML-escaped
  $json = $value.Replace('\', '\\').Replace('"', '\"').Replace('/', '\/')
  $forms = @(
    $value,
    [Uri]::EscapeDataString($value),
    $value.Replace('\', '\\').Replace('"', '\"'),
    $json,
    [Net.WebUtility]::HtmlEncode($value),
    $value.Replace('"', '&#34;').Replace("'", '&#39;')
  ) | Select-Object -Unique
  foreach ($f in $forms) { if ($f) { $redact.Add([pscustomobject]@{ V = $f; N = $name }) } }
}
foreach ($k in $secrets.Keys) {
  if ($k -like '*_HOSTS') { continue }
  Add-Redact $secrets[$k] $k
}
$pair = "${user}:${pass}"
Add-Redact $pair "${Auth}_USER:${Auth}_PASS"
Add-Redact ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($pair))) "${Auth}_BASIC"
# longest first, so a value inside another is not half-replaced
$redactSorted = @($redact | Sort-Object { $_.V.Length } -Descending)

function Protect-Text([string]$t) {
  if ($null -eq $t) { return $t }
  foreach ($r in $redactSorted) { $t = $t.Replace($r.V, "<secret>$($r.N)</secret>") }
  return $t
}
function Protect-Headers([string]$t) {
  $t = [regex]::Replace($t, '(?im)^((?:Proxy-)?Authorization|Cookie)\s*:.*$', '$1: <masked>')
  $t = [regex]::Replace($t, '(?im)^(Set-Cookie\s*:\s*)([^=;\s]+)=([^;\r\n]*)', '$1$2=<masked>')
  return Protect-Text $t
}
function Protect-Body([string]$t) {
  $t = [regex]::Replace($t, '(?i)("(?:access_token|refresh_token|id_token|token|password|passwd|secret|client_secret|session_?id|api_?key)"\s*:\s*")([^"]*)(")', '$1<masked>$3')
  return Protect-Text $t
}

# --- run curl -------------------------------------------------------------------
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("secure-curl-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
$hdrFile = Join-Path $tmp 'headers.txt'
$bodyFile = Join-Path $tmp 'body.bin'
try {
  $esc = { param($s) $s.Replace('\', '\\').Replace('"', '\"') }
  $config = 'user = "' + (& $esc $pair) + '"' + "`n"

  $cargs = @('-sS', '-K', '-', '-X', $Method, '--max-time', "$MaxTime", '-D', $hdrFile, '-o', $bodyFile, '-w', '%{http_code}')
  if ($Method -eq 'HEAD') { $cargs = @('-sS', '-K', '-', '-I', '--max-time', "$MaxTime", '-D', $hdrFile, '-o', $bodyFile, '-w', '%{http_code}') }
  foreach ($h in $Header) { $cargs += @('-H', $h) }
  if ($Data) { $cargs += @('--data-binary', $Data) }
  if ($DataFile) { $cargs += @('--data-binary', "@$((Resolve-Path -LiteralPath $DataFile).Path)") }
  if ($FollowRedirects) { $cargs += '-L' }   # curl drops credentials when a redirect changes host
  if ($Insecure) { $cargs += '-k' }
  $cargs += $uri.AbsoluteUri

  $psi = New-Object Diagnostics.ProcessStartInfo
  $psi.FileName = $curl
  $psi.Arguments = (($cargs | ForEach-Object {
        if ($_ -match '[\s"]') { '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"' } else { $_ }
      }) -join ' ')
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  [Console]::InputEncoding = New-Object Text.UTF8Encoding $false   # stdin of the child: UTF-8 without BOM
  $p = [Diagnostics.Process]::Start($psi)
  $cfgBytes = (New-Object Text.UTF8Encoding $false).GetBytes($config)   # no BOM: curl reads the BOM as part of the option name
  $p.StandardInput.BaseStream.Write($cfgBytes, 0, $cfgBytes.Length)
  $p.StandardInput.BaseStream.Flush()
  $p.StandardInput.Close()
  $cfgBytes = $null
  $stdout = $p.StandardOutput.ReadToEnd()
  $stderr = $p.StandardError.ReadToEnd()
  $p.WaitForExit()
  $config = $null

  Write-Output "REQUEST: $Method $(Protect-Text $uri.AbsoluteUri) (auth: $Auth)"
  Write-Output "CURL_EXIT: $($p.ExitCode)"
  Write-Output "STATUS: $(Protect-Text $stdout.Trim())"
  if ($stderr.Trim()) { Write-Output "CURL_ERROR: $(Protect-Text $stderr.Trim())" }
  if (Test-Path $hdrFile) {
    Write-Output "--- response headers ---"
    Write-Output (Protect-Headers ([IO.File]::ReadAllText($hdrFile, [Text.Encoding]::UTF8)).TrimEnd())
  }
  if ((Test-Path $bodyFile) -and (Get-Item $bodyFile).Length -gt 0) {
    $body = [IO.File]::ReadAllText($bodyFile, [Text.Encoding]::UTF8)
    $len = $body.Length
    if ($len -gt $MaxBodyChars) { $body = $body.Substring(0, $MaxBodyChars) }
    Write-Output "--- response body ($len chars$(if ($len -gt $MaxBodyChars) { ", first $MaxBodyChars shown" })) ---"
    Write-Output (Protect-Body $body)
  }
  exit $p.ExitCode
}
finally {
  Remove-Item -Recurse -Force -LiteralPath $tmp -ErrorAction SilentlyContinue
}

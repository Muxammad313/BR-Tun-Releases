param([string]$Version = 'v1.14.4')
$ErrorActionPreference = 'Stop'
$runtimeRoot = Join-Path $PSScriptRoot 'core'
New-Item -ItemType Directory -Force -Path $runtimeRoot | Out-Null
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/SagerNet/sing-box/releases/tags/$([Uri]::EscapeDataString($Version))"
$asset = $release.assets | Where-Object { $_.name -match 'windows-amd64.zip$' } | Select-Object -First 1
if (-not $asset) { throw 'Official Windows x64 release not found' }
$archive = Join-Path $runtimeRoot 'singbox-release.zip'
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $archive
if ($asset.digest -and $asset.digest.StartsWith('sha256:')) {
  $actual = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLower()
  if ($actual -ne $asset.digest.Substring(7)) { throw 'Release SHA256 mismatch' }
} else { throw 'Missing GitHub SHA256 digest' }
Expand-Archive -LiteralPath $archive -DestinationPath (Join-Path $runtimeRoot 'singbox-package') -Force
$exe = Get-ChildItem -LiteralPath (Join-Path $runtimeRoot 'singbox-package') -Recurse -Filter sing-box.exe | Select-Object -First 1
Copy-Item -LiteralPath $exe.FullName -Destination (Join-Path $runtimeRoot 'sing-box.exe') -Force
$release.tag_name | Set-Content (Join-Path $runtimeRoot 'SINGBOX_VERSION.txt')
& (Join-Path $runtimeRoot 'sing-box.exe') version

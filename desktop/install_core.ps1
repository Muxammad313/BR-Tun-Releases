param([string]$Version = 'v26.11.9')
$ErrorActionPreference = 'Stop'
$runtimeRoot = Join-Path $PSScriptRoot 'core'
New-Item -ItemType Directory -Force -Path $runtimeRoot | Out-Null
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/XTLS/Xray-core/releases/tags/$([Uri]::EscapeDataString($Version))"
$asset = $release.assets | Where-Object { $_.name -eq 'Xray-windows-64.zip' } | Select-Object -First 1
if (-not $asset) { throw 'Official Windows x64 release not found' }
$archive = Join-Path $runtimeRoot 'Xray-windows-64.zip'
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $archive
if ($asset.digest -and $asset.digest.StartsWith('sha256:')) {
  $actual = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLower()
  if ($actual -ne $asset.digest.Substring(7)) { throw 'Release SHA256 mismatch' }
} else { throw 'No GitHub SHA256 digest: refusing unverified archive' }
Expand-Archive -LiteralPath $archive -DestinationPath $runtimeRoot -Force
$release.tag_name | Set-Content (Join-Path $runtimeRoot 'VERSION.txt')
& (Join-Path $runtimeRoot 'xray.exe') version

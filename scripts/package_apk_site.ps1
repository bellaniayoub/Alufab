<#
.SYNOPSIS
  Builds the AluFab Pro Android APK, copies it into distribution/downloads/,
  and updates distribution/release.json for GitHub Pages deployment.

.EXAMPLE
  .\scripts\package_apk_site.ps1
  .\scripts\package_apk_site.ps1 -WhatsAppNumber "212600000000"
#>
param(
  [switch]$DebugApk,
  [switch]$SkipBuild,
  [string]$WhatsAppNumber = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Read version from pubspec.yaml
$verLine = Select-String -Path "pubspec.yaml" -Pattern "^version:\s*(.+)$" | Select-Object -First 1
$version = if ($verLine) { ($verLine.Matches[0].Groups[1].Value.Trim() -split "\+")[0] } else { "1.0.0" }

$apkSource = if ($DebugApk) {
  "build\app\outputs\flutter-apk\app-debug.apk"
} else {
  "build\app\outputs\flutter-apk\app-release.apk"
}

if (-not $SkipBuild) {
  $mode = if ($DebugApk) { "--debug" } else { "--release" }
  Write-Host "Building Android APK ($mode)..." -ForegroundColor Cyan
  flutter build apk $mode
  if ($LASTEXITCODE -ne 0) {
    throw "flutter build apk failed (exit code $LASTEXITCODE)."
  }
}

if (-not (Test-Path $apkSource)) {
  throw "APK not found at $apkSource. Run without -SkipBuild first."
}

$destDir = Join-Path $root "distribution\downloads"
New-Item -ItemType Directory -Force -Path $destDir | Out-Null
$destApk = Join-Path $destDir "alufab-pro.apk"
Copy-Item -Force $apkSource $destApk

$fileInfo = Get-Item $destApk
$sizeMb = [Math]::Round($fileInfo.Length / 1MB, 1).ToString("0.0", [System.Globalization.CultureInfo]::InvariantCulture)
$sha256 = (Get-FileHash -Algorithm SHA256 $destApk).Hash.ToLower()
$buildDate = (Get-Date).ToString("dd/MM/yyyy HH:mm")

$meta = [ordered]@{
  appName        = "AluFab Pro"
  version        = $version
  buildDate      = $buildDate
  sizeMb         = $sizeMb
  sha256         = $sha256
  apkPath        = "./downloads/alufab-pro.apk"
  whatsappNumber = $WhatsAppNumber
  ready          = $true
}

$metaPath = Join-Path $root "distribution\release.json"
$meta | ConvertTo-Json -Depth 3 | Set-Content -Path $metaPath -Encoding UTF8

Write-Host ""
Write-Host "GitHub Pages package ready in: $(Join-Path $root 'distribution')" -ForegroundColor Green
Write-Host "  APK     : $destApk ($sizeMb MB)"
Write-Host "  Version : $version"
Write-Host "  SHA-256 : $sha256"
Write-Host ""
Write-Host "Next step — push to GitHub:" -ForegroundColor Yellow
Write-Host "  git add distribution .github"
Write-Host '  git commit -m "Publish AluFab Pro APK v' + $version + '"'
Write-Host "  git push origin main"

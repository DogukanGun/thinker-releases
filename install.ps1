# Thinker installer for Windows.
#
#   irm https://raw.githubusercontent.com/DogukanGun/thinker-releases/main/install.ps1 | iex
#
# Installs the compiled release to %USERPROFILE%\.thinker and puts a
# `thinker` shim on your user PATH.
$ErrorActionPreference = "Stop"

$RELEASES_REPO = "DogukanGun/thinker-releases"
$ThinkerHome = if ($env:THINKER_HOME) { $env:THINKER_HOME } else { Join-Path $env:USERPROFILE ".thinker" }
$BinShimDir = Join-Path $env:USERPROFILE ".thinker\shim"

if ($env:PROCESSOR_ARCHITECTURE -ne "AMD64") {
  throw "Only x64 Windows is supported (got $env:PROCESSOR_ARCHITECTURE)."
}

Write-Host "[thinker] Resolving latest release..."
$release = Invoke-RestMethod "https://api.github.com/repos/$RELEASES_REPO/releases/latest"
$asset = $release.assets | Where-Object { $_.name -like "*windows-x64.zip" } | Select-Object -First 1
if (-not $asset) { throw "No windows-x64 artifact in release $($release.tag_name)." }
Write-Host "[thinker] Installing Thinker $($release.tag_name)"

$tmp = Join-Path $env:TEMP "thinker-install"
Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $tmp | Out-Null
$zip = Join-Path $tmp "artifact.zip"
Invoke-WebRequest $asset.browser_download_url -OutFile $zip
Expand-Archive $zip -DestinationPath (Join-Path $tmp "extract")

# Binary (atomic-ish swap)
New-Item -ItemType Directory -Force $ThinkerHome | Out-Null
$binNew = Join-Path $ThinkerHome "bin.new"
Remove-Item -Recurse -Force $binNew -ErrorAction SilentlyContinue
Move-Item (Join-Path $tmp "extract\bin") $binNew
Remove-Item -Recurse -Force (Join-Path $ThinkerHome "bin") -ErrorAction SilentlyContinue
Move-Item $binNew (Join-Path $ThinkerHome "bin")

# Workdir seed: refresh blog_web but keep the user's generated config
$blogSrc = Join-Path $tmp "extract\blog_web"
if (Test-Path $blogSrc) {
  $userCfg = Join-Path $ThinkerHome "blog_web\src\config.json"
  $savedCfg = $null
  if (Test-Path $userCfg) { $savedCfg = Get-Content $userCfg -Raw }
  Remove-Item -Recurse -Force (Join-Path $ThinkerHome "blog_web") -ErrorAction SilentlyContinue
  Move-Item $blogSrc (Join-Path $ThinkerHome "blog_web")
  if ($savedCfg) { Set-Content (Join-Path $ThinkerHome "blog_web\src\config.json") $savedCfg }
}
$compose = Join-Path $tmp "extract\docker-compose.yml"
if (Test-Path $compose) { Copy-Item $compose $ThinkerHome }
New-Item -ItemType Directory -Force (Join-Path $ThinkerHome "outputs"), (Join-Path $ThinkerHome "logs") | Out-Null
Remove-Item -Recurse -Force $tmp

# Shim on user PATH
New-Item -ItemType Directory -Force $BinShimDir | Out-Null
$shim = Join-Path $BinShimDir "thinker.cmd"
@"
@echo off
cd /d "$ThinkerHome"
"$ThinkerHome\bin\thinker.exe" %*
"@ | Set-Content $shim -Encoding ASCII

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$BinShimDir*") {
  [Environment]::SetEnvironmentVariable("Path", "$BinShimDir;$userPath", "User")
  Write-Host "[thinker] Added $BinShimDir to your user PATH (open a new terminal)."
}

if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
  Write-Host "[thinker] NOTE: 'claude' CLI not found. Install Claude Code first:"
  Write-Host "          https://claude.com/claude-code  (then run 'claude login')"
}
Write-Host ""
Write-Host "[thinker] Installed to $ThinkerHome"
Write-Host "[thinker] Get started (new terminal):  thinker"
Write-Host "[thinker] Trading mode needs Docker Desktop (Kafka): docker compose up -d kafka"

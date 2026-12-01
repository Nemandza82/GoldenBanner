# Builds build/windows/GoldenBanner.exe (Godot export, PCK embedded) and
# build/installer/GoldenBanner-Setup-<version>.exe (Inno Setup).
# Usage (from anywhere):  powershell -ExecutionPolicy Bypass -File tools\build_installer.ps1 [-Version 0.1.0] [-SkipInstaller]
# Needs: Godot 4.7.2 export templates in %APPDATA%\Godot\export_templates\<version>\, Inno Setup 6.
param(
	[string]$Version = "",
	[switch]$SkipInstaller
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

function Find-Godot {
	if ($env:GODOT_CONSOLE -and (Test-Path $env:GODOT_CONSOLE)) { return $env:GODOT_CONSOLE }
	$c = Get-Command godot_console.exe -ErrorAction SilentlyContinue
	if ($c) { return $c.Source }
	$found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Directory -Filter "GodotEngine.GodotEngine_*" -ErrorAction SilentlyContinue |
		ForEach-Object { Join-Path $_.FullName "godot_console.exe" } | Where-Object { Test-Path $_ } | Select-Object -First 1
	if ($found) { return $found }
	throw "godot_console.exe not found (set GODOT_CONSOLE)."
}

function Find-Iscc {
	if ($env:ISCC -and (Test-Path $env:ISCC)) { return $env:ISCC }
	$c = Get-Command ISCC.exe -ErrorAction SilentlyContinue
	if ($c) { return $c.Source }
	$candidates = @(
		"$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe",
		"${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
		"$env:ProgramFiles\Inno Setup 6\ISCC.exe"
	)
	foreach ($p in $candidates) { if (Test-Path $p) { return $p } }
	throw "ISCC.exe not found (winget install JRSoftware.InnoSetup, or set ISCC)."
}

if (-not $Version) {
	$m = Select-String -Path "project.godot" -Pattern '^config/version="([^"]+)"' | Select-Object -First 1
	$Version = if ($m) { $m.Matches[0].Groups[1].Value } else { "0.1.0" }
}

$godot = Find-Godot
Write-Host "Godot: $godot ($(& $godot --version))"
Write-Host "Version: $Version"

New-Item -ItemType Directory -Force "build\windows" | Out-Null
$exe = "build\windows\GoldenBanner.exe"
if (Test-Path $exe) { Remove-Item $exe -Force }

# --export-release imports new/changed assets first.
# (PS 5.1 turns native stderr into error records; do not let them stop the script.)
$ErrorActionPreference = "Continue"
$log = & $godot --headless --path . --export-release "Windows Desktop" $exe 2>&1 | Out-String
$ErrorActionPreference = "Stop"
if ($log -match "ERROR") { Write-Host $log }
if (-not (Test-Path $exe)) { throw "Export failed, no $exe." }
Write-Host ("EXE: {0} ({1:N1} MB)" -f (Resolve-Path $exe), ((Get-Item $exe).Length / 1MB))

if ($SkipInstaller) { return }

$iscc = Find-Iscc
& $iscc /Q "/DAppVersion=$Version" "installer\golden_banner.iss"
if ($LASTEXITCODE -ne 0) { throw "ISCC failed ($LASTEXITCODE)." }
$setup = "build\installer\GoldenBanner-Setup-$Version.exe"
Write-Host ("Installer: {0} ({1:N1} MB)" -f (Resolve-Path $setup), ((Get-Item $setup).Length / 1MB))

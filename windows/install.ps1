# Gessy for Windows — one command:   powershell -ExecutionPolicy Bypass -File .\install.ps1
# Builds Gessy, installs it to %LOCALAPPDATA%\Gessy, starts it now and at every login.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

function Have-Sdk { try { (& dotnet --list-sdks 2>$null) -match '^8\.' } catch { $false } }
if (-not (Have-Sdk)) {
    Write-Host '> Installing the .NET 8 SDK (one time)...'
    winget install -e --id Microsoft.DotNet.SDK.8 --accept-source-agreements --accept-package-agreements
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not (Have-Sdk)) { throw 'Installed the .NET SDK, but this window cannot see it yet. Open a new terminal and run install.ps1 again.' }
}

$rid  = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'win-arm64' } else { 'win-x64' }
$dest = Join-Path $env:LOCALAPPDATA 'Gessy'
Write-Host "> Building ($rid)..."
Get-Process Gessy -ErrorAction SilentlyContinue | Stop-Process -Force
dotnet publish .\Gessy.csproj -c Release -r $rid --self-contained false -p:PublishSingleFile=true -o $dest | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }

Write-Host '> Enabling start at login...'
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'Gessy' -Value "`"$dest\Gessy.exe`""

Start-Process "$dest\Gessy.exe"
Write-Host 'Done. Gessy is in the system tray (click ^ near the clock). Double-click its icon to open Settings.'

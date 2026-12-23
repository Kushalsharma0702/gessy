# Removes Gessy and its start-at-login entry (keeps your config in %APPDATA%\Gessy).
Get-Process Gessy -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'Gessy' -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force (Join-Path $env:LOCALAPPDATA 'Gessy') -ErrorAction SilentlyContinue
Write-Host 'Gessy removed.'

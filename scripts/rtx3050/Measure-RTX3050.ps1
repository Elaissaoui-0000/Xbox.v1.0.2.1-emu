# Measure a VIctory run: launch a preset, sample the log, report FPS / VRAM / crash.
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File .\Measure-RTX3050.ps1 -Preset Play-RTX3050-Optimal.cmd -Minutes 5
param(
    [string]$Preset = "Play-RTX3050-Optimal.cmd",
    [int]$Minutes = 5,
    [int]$StartupSeconds = 90
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$logs = Join-Path $env:LOCALAPPDATA "victory\logs"

$before = @(Get-ChildItem $logs -File | Select-Object -ExpandProperty Name)
Start-Process -FilePath "cmd.exe" -ArgumentList '/c', ('"' + (Join-Path $root $Preset) + '"') -WorkingDirectory $root | Out-Null
Write-Host "Launched $Preset; waiting $StartupSeconds s for the world to load..."

Start-Sleep -Seconds $StartupSeconds

$log = Get-ChildItem $logs -File | Where-Object { $_.Name -notin $before } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $log) { Write-Host "No new log found."; exit 1 }
Write-Host "Log: $($log.FullName)"

$deadline = (Get-Date).AddMinutes($Minutes)
while ((Get-Date) -lt $deadline) {
    $alive = [bool](Get-Process victory -ErrorAction SilentlyContinue)
    $fps = Select-String -Path $log.FullName -Pattern 'fps,' | Select-Object -Last 1
    $room = Select-String -Path $log.FullName -Pattern "texture queue's room" | Select-Object -Last 1
    $err = Select-String -Path $log.FullName -Pattern '0x8007000E|device removed|host GPU failure' | Select-Object -Last 1

    $fpsText = if ($fps) { ($fps.Line -split 'host: ')[-1].Substring(0, [Math]::Min(120, ($fps.Line -split 'host: ')[-1].Length)) } else { "-" }
    $roomText = if ($room) { ($room.Line -split 'room: ')[-1].Substring(0, [Math]::Min(150, ($room.Line -split 'room: ')[-1].Length)) } else { "-" }

    Write-Host ("[{0}] alive={1}  {2}" -f (Get-Date -Format "HH:mm:ss"), $alive, $fpsText)
    Write-Host ("           room: {0}" -f $roomText)

    if (-not $alive) {
        Write-Host "Process exited."
        if ($err) { Write-Host ("  reason: " + $err.Line.Substring(0, [Math]::Min(200, $err.Line.Length))) }
        break
    }
    Start-Sleep -Seconds 30
}

if (Get-Process victory -ErrorAction SilentlyContinue) {
    Write-Host "Still running; leaving it up (close the game window to stop)."
}

@echo off
setlocal
cd /d "%~dp0"

echo ============================================================================
echo  RTX 3050 4GB + 16GB RAM Pre-Launch Setup (GTA6 / VIctory-NVIDIA)
echo ============================================================================
echo.

echo [1/6] Setting Windows High-Performance GPU preference (RTX 3050)...
reg add "HKCU\Software\Microsoft\DirectX\UserGpuPreferences" /v "%~dp0victory.exe" /t REG_SZ /d "GpuPreference=2;" /f >nul
if errorlevel 1 (
    echo   WARNING: Failed to set UserGpuPreferences for victory.exe
) else (
    echo   OK: victory.exe -^> GpuPreference=2 ^(High Performance^)
)
reg add "HKCU\Software\Microsoft\DirectX\UserGpuPreferences" /v "%~dp0game_scarlett_master.exe" /t REG_SZ /d "GpuPreference=2;" /f >nul
if errorlevel 1 (
    echo   WARNING: Failed to set UserGpuPreferences for game_scarlett_master.exe
) else (
    echo   OK: game_scarlett_master.exe -^> GpuPreference=2 ^(High Performance^)
)
echo.

echo [2/6] Checking NVIDIA Streamline SDK v2.14.16 (DLSS)...
set "HAS_SL=0"
if exist "%~dp0nvidia-sdk\Streamline\bin\x64\sl.interposer.dll" set "HAS_SL=1"
if exist "%LOCALAPPDATA%\victory\nvidia-sdk\Streamline\bin\x64\sl.interposer.dll" set "HAS_SL=1"
if "%HAS_SL%"=="0" (
    echo   Streamline DLLs not found. Fetching via victory.exe get-dlss...
    "%~dp0victory.exe" get-dlss
    if errorlevel 1 (
        echo   WARNING: get-dlss failed. Launchers will fall back to VICTORY_FSR_PATH=1 upscaling.
    )
) else (
    echo   OK: sl.interposer.dll found.
)
echo.

echo [3/6] Checking DLSS / Upscaler device support...
"%~dp0victory.exe" upscaler-check --device
if errorlevel 1 (
    echo   WARNING: upscaler-check returned non-zero status.
)
echo.

echo [4/6] Checking for stale F1 settings file...
if exist "%LOCALAPPDATA%\victory\victory-settings.txt" (
    echo   WARNING: Found "%LOCALAPPDATA%\victory\victory-settings.txt".
    echo   Saved F1 menu settings override .cmd launcher flags and can cause conflicts.
    choice /C YN /N /M "  Delete victory-settings.txt now so .cmd presets take full effect? [Y/N]: "
    if errorlevel 2 (
        echo   Kept existing victory-settings.txt.
    ) else (
        del /f /q "%LOCALAPPDATA%\victory\victory-settings.txt"
        echo   Deleted victory-settings.txt.
    )
) else (
    echo   OK: No conflicting victory-settings.txt present.
)
echo.

echo [5/6] Checking available System RAM (need ^>= 6144 MB free before playing)...
powershell -NoProfile -Command "Add-Type -AssemblyName Microsoft.VisualBasic; $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo; $free = [math]::Floor($ci.AvailablePhysicalMemory / 1MB); $tot = [math]::Floor($ci.TotalPhysicalMemory / 1MB); Write-Host ('  Free RAM: ' + $free + ' MB / ' + $tot + ' MB'); if ($free -lt 6144) { Write-Host '  WARNING: Free RAM is below 6 GB (6144 MB)! Close browsers/IDEs/overlays before launching the game.' -ForegroundColor Yellow } else { Write-Host '  OK: Free RAM is above 6 GB.' }"
echo.

echo [6/6] Preloading and warming shader cache for "%~dp0."...
setlocal
set "VICTORY_EARLY_DEPTH=1"
"%~dp0victory.exe" preload "%~dp0."
if errorlevel 1 (
    endlocal
    echo   WARNING: Preload did not complete cleanly. Partial progress is saved.
) else (
    endlocal
    echo   OK: Shader preload finished.
)
echo.
echo NOTE: After your first 2-minute gameplay session, run Prepare-RTX3050.cmd
echo       one more time so newly discovered pipelines in known-pipelines.bin
echo       are precompiled into your NVIDIA shader cache.
echo.
pause

@echo off
REM Experimental: Series S + DLSS Ultra Performance + 2X AMD FSR 3 Frame Generation
REM
REM NOT VIABLE ON 4 GB. Frame generation needs extra colour/depth/motion-vector
REM history buffers in VRAM, and this card has only a 3,367 MB DXGI budget that
REM the base scene already fills to ~3.1 GB. Even with the caps tightened below
REM the process spills into shared memory and the world load fails with
REM 0x8007000E. Kept only for experimenting on a larger card.
REM
REM Requires AMD signed amd_fidelityfx_loader_dx12.dll and
REM amd_fidelityfx_framegeneration_dx12.dll in .\fidelityfx\
cd /d "%~dp0"
if not exist "%~dp0fidelityfx\amd_fidelityfx_framegeneration_dx12.dll" (
    echo Missing "%~dp0fidelityfx\amd_fidelityfx_framegeneration_dx12.dll"
    echo Place AMD FidelityFX SDK 2.x signed DLLs into .\fidelityfx\ first, or use Play-RTX3050-Optimal.cmd.
    pause
    exit /b 1
)
if not exist "%~dp0fidelityfx\amd_fidelityfx_loader_dx12.dll" (
    echo Missing "%~dp0fidelityfx\amd_fidelityfx_loader_dx12.dll"
    echo Place AMD FidelityFX SDK 2.x signed DLLs into .\fidelityfx\ first, or use Play-RTX3050-Optimal.cmd.
    pause
    exit /b 1
)
"%~dp0victory.exe" play --dlss ultraperformance --framegen 2 --fg-type fsr --fps 60 ^
  --set VICTORY_DLSS_MODE=ultraperformance ^
  --set VICTORY_FSR_PATH=1 ^
  --set VICTORY_TEXTURE_POOL=1 ^
  --set VICTORY_LEVELS_ON_DEMAND=1 ^
  --set VICTORY_POOL_SMALL=0 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=95 ^
  --set VICTORY_TEXTURE_BUDGET_MB=600 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=64 ^
  --set VICTORY_CARD_BUFFERS_MIN_KB=64 ^
  --set VICTORY_CARD_BUFFERS_MB=384 ^
  --set VICTORY_CARD_WINDOWS_MB=64 ^
  --set VICTORY_MEMORY_CARD_MB=32 ^
  --set VICTORY_AMBIENT=0.5 ^
  --set VICTORY_AMBIENT_SPECULAR=0 ^
  --set VICTORY_AMBIENT_AIR=0 ^
  --set VICTORY_SKIP_BINK=1 ^
  --set VICTORY_THIN_THREADS=6 ^
  --set VICTORY_UNDER_THREADS=4 ^
  --set VICTORY_LAND_THREADS=3
if errorlevel 1 pause

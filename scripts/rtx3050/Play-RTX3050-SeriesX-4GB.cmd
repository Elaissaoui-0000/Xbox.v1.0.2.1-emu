@echo off
REM RTX 3050 4GB (3367 MB DXGI budget as measured) + 16GB RAM — Series X fallback
REM
REM NOT RECOMMENDED on 4 GB. The Series X profile asks the title for larger
REM render targets than Series S, and those targets are the part of the budget
REM that cannot be capped by a switch. On a 3.367 GB budget the extra targets
REM are what push the process over and cause the world-load 0x8007000E crash.
REM Kept for completeness; Play-RTX3050-Optimal.cmd is the measured-stable one.
REM
REM If you do try it, the buffer/window/directory caps below are the fitted
REM values, so the only variable left is the title's own target size.
cd /d "%~dp0"
"%~dp0victory.exe" play --series-x --res 1080to1440 --dlss ultraperformance --no-framegen-ready --fps 60 ^
  --set VICTORY_DLSS_MODE=ultraperformance ^
  --set VICTORY_FSR_PATH=1 ^
  --set VICTORY_TEXTURE_POOL=1 ^
  --set VICTORY_LEVELS_ON_DEMAND=1 ^
  --set VICTORY_POOL_SMALL=0 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=95 ^
  --set VICTORY_TEXTURE_BUDGET_MB=700 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=96 ^
  --set VICTORY_CARD_BUFFERS_MIN_KB=64 ^
  --set VICTORY_CARD_BUFFERS_MB=448 ^
  --set VICTORY_CARD_WINDOWS_MB=64 ^
  --set VICTORY_MEMORY_CARD_MB=48 ^
  --set VICTORY_AMBIENT=0.5 ^
  --set VICTORY_AMBIENT_SPECULAR=0 ^
  --set VICTORY_AMBIENT_AIR=0 ^
  --set VICTORY_SKIP_BINK=1 ^
  --set VICTORY_THIN_THREADS=6 ^
  --set VICTORY_UNDER_THREADS=4 ^
  --set VICTORY_LAND_THREADS=3
if errorlevel 1 pause

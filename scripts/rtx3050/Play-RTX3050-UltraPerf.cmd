@echo off
REM RTX 3050 4GB (3367 MB DXGI budget as measured) + 16GB RAM — VRAM-FIT v5
REM
REM HONEST NOTE: on this title the DLSS flag does nothing. The log shows
REM "DLSS per frame: 0.00 upscalings" and the title's own FSR4 upscaler
REM always makes 1280x720 -> 1920x1080, even with --dlss ultraperformance.
REM So this preset renders exactly the same scene as Play-RTX3050-Optimal.cmd;
REM it is kept as an alternative entry point, not as a faster one.
REM
REM The VRAM partition is identical to the v5 Optimal preset because that is
REM the measured fit: 3.1 GB used of 3.367 GB, no spill to shared memory.
REM
REM Expect 6-8 FPS in the world on this CPU (preparing ~110 ms + copy-back
REM ~60 ms per frame; GPU only 0-10 ms). The bottleneck is host CPU and RAM,
REM not VRAM and not the upscaler.
cd /d "%~dp0"
"%~dp0victory.exe" play --dlss ultraperformance --no-framegen-ready --fps 60 ^
  --set VICTORY_DLSS_MODE=ultraperformance ^
  --set VICTORY_FSR_PATH=1 ^
  --set VICTORY_TEXTURE_POOL=1 ^
  --set VICTORY_LEVELS_ON_DEMAND=1 ^
  --set VICTORY_POOL_SMALL=0 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=95 ^
  --set VICTORY_TEXTURE_BUDGET_MB=850 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=96 ^
  --set VICTORY_CARD_BUFFERS_MIN_KB=64 ^
  --set VICTORY_CARD_BUFFERS_MB=448 ^
  --set VICTORY_CARD_WINDOWS_MB=64 ^
  --set VICTORY_MEMORY_CARD_MB=48 ^
  --set VICTORY_AMBIENT=0.8 ^
  --set VICTORY_AMBIENT_SPECULAR=1 ^
  --set VICTORY_AMBIENT_AIR=1.5 ^
  --set VICTORY_SKIP_BINK=1 ^
  --set VICTORY_THIN_THREADS=6 ^
  --set VICTORY_UNDER_THREADS=4 ^
  --set VICTORY_LAND_THREADS=3
if errorlevel 1 pause

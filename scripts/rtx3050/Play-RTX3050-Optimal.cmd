@echo off
REM RTX 3050 4GB (3367 MB DXGI budget as measured) + 16GB RAM — VRAM-FIT v5
REM Series S (title renders 1280x720, FSR4 upscales to 1920x1080) + FrameGen OFF
REM
REM Measured on this machine (2026-11-28 12:10 run, PID 20576):
REM   local VRAM in use 4.25 GB against a 3.367 GB budget -> ~0.9 GB spilled
REM   to shared memory (F3 showed VRAM 4.3/3.3 GB, SHARED 5.5 GB).
REM   The spill evicted the card copies and starved the texture queue
REM   ("no room, new textures wait" at 55% room line), and the machine
REM   (17.6 GB process commit on 16 GB RAM) paged heavily: 6-8 FPS.
REM
REM This preset keeps the total under the budget so nothing spills:
REM   card buffers:   448 MB  (VICTORY_CARD_BUFFERS_MB, was 512)
REM   card windows:    64 MB  (VICTORY_CARD_WINDOWS_MB, was 128)
REM   memory card:     48 MB  (VICTORY_MEMORY_CARD_MB, was 128)
REM   targets room:    96 MB  (VICTORY_CARD_ROOM_FOR_TARGETS_MB, was 256)
REM   textures cap:   850 MB  (VICTORY_TEXTURE_BUDGET_MB, was 1300)
REM   ------------------------------------------------
REM   Budget for the rest of the process: ~1.9 GB
REM
REM The texture room line is raised from 55% to 95%: at 55% the line
REM (1852 MB) sat below the render targets alone, so no texture could load.
REM
REM NOTE: the frame cost is CPU-bound (preparing ~110 ms + copy-back ~60 ms
REM per frame, GPU only 0-10 ms). Lowering VRAM stops the crash and the
REM PCIe spill; it does not raise the frame rate much on this CPU.
cd /d "%~dp0"
"%~dp0victory.exe" play --dlss performance --no-framegen-ready --fps 60 ^
  --set VICTORY_DLSS_MODE=performance ^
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

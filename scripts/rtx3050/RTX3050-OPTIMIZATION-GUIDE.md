# GTA6 (VIctory-NVIDIA) Optimization Guide — RTX 3050 4 GB Laptop + 16 GB RAM

## 0. Measured Status — 2026-11-28 (this machine)

Hardware: i5-11400H (6C/12T), RTX 3050 Laptop 4 GB (3,367 MB DXGI budget), 16 GB RAM, 24 GB pagefile.

| Measurement | Result |
|---|---|
| In-world frame rate | **6–8 FPS** (134–170 ms/frame); 2.6 FPS before this work |
| Frame split | preparing ~110 ms + copy-back ~60 ms on the CPU; GPU only 0–10 ms |
| Local VRAM (v5 preset) | 3.1 GB used against the 3.367 GB budget (no spill) |
| Local VRAM (earlier preset) | 4.3 GB used → ~0.9 GB spilled, SHARED 5.5 GB |
| Process commit | **17.5 GB private on 16 GB RAM**; only ~4.1 GB stays resident → constant paging |
| DLSS | Streamline 2.14.16 loads, but **0 DLSS upscalings**: the title's own FSR4 renders 1280×720 → 1920×1080 |
| Crash | `0x8007000E` on host command-list close during world load (host RAM exhausted) |

**Conclusion:** the VRAM spill is fixed, but this laptop cannot reach 20 FPS and cannot hold the emulator in 16 GB of RAM. The emulator's own `docs/README-fxceless.md` reports **2–5 FPS on an i7-14700KF + RTX 4070 12 GB + 32 GB RAM** and about **24 GB of memory in play**. The 3050/16 GB result is already better than that baseline. The ceiling here is CPU + host RAM, not VRAM — no `.cmd` switch can close that gap.

---

## 1. Root-Cause Diagnosis of the ~2.6 FPS Bottleneck

Static inspection of `c:\Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK`, `%LOCALAPPDATA%\victory`, live hardware telemetry, and the matching `VIctory-NVIDIA` Rust source (`c:\Games\VIctory-NVIDIA-3050`, branch `rtx3050-4gb-16gb-opt`) identified five compounding causes behind ~2.6 FPS:

1. **Broken Flags in the Previous `Play-RTX3050-Optimal.cmd`:**
   - `VICTORY_TEXTURE_POOL=0`: Disabled the 64 MiB block sub-allocator, making texture allocations ~50x slower and fragmenting D3D12 heaps.
   - `VICTORY_LEVELS_ON_DEMAND=0`: Disabled tiled reserved resources (`tiles.rs`), forcing full mip-chain allocations (~2+ GB wasted on unmapped high mips).
   - `VICTORY_TEXTURE_BUDGET_MB=1536`: Triggered an early return in `resource::room()` (`return filled < limit;` at `crates/victory-gpu/src/resource.rs:1814-1816`), completely skipping DXGI `CurrentUsage`, `targets_room_kept()`, `card_room_kept()`, and `VICTORY_TEXTURE_ROOM_PERCENT=78` checks.
   - `VICTORY_SLOT_EVICT=1`: Nonexistent switch (no-op).
   - `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1280`: Over-reserved render-target headroom on a 3,962 MiB card.
2. **Missing Streamline / DLSS SDK DLLs (fixed 2026-11-28):**
   - Both `.\nvidia-sdk\Streamline\bin\x64` and `%LOCALAPPDATA%\victory\nvidia-sdk\Streamline\bin\x64` were empty (`sl.interposer.dll` and `nvngx_dlss.dll` absent). Without Streamline `v2.14.16`, `--dlss performance` silently forced `VICTORY_MENU_DLSS=off`, disabling resolution scaling and running full native rendering.
   - **After installing them, DLSS still does no work.** The log shows `Streamline loaded ... dlss=true` but `DLSS per frame: 0.00 upscalings`. The title calls AMD FidelityFX directly and its FSR4 upscaler makes `1280×720 → 1920×1080` regardless of `--dlss performance` or `ultraperformance`. Treat the DLSS flag as inert for frame rate on this title; the 720p scene is already the lowest the title will render.
3. **4 GB VRAM Buffer & Window PCIe Starvation (`shadow.rs`):**
   - `crates/victory-gpu/src/shadow.rs:180-187, 509-512` documents that keeping shader buffers and title allocator windows in host RAM over PCIe drops gameplay to **~3 FPS** (`97% GPU busy` in compute passes) vs **21–25 FPS** once moved to card VRAM.
   - Previously, `shadow.rs` capped `<= 6 GiB` cards at `320 MiB` card buffers (`VICTORY_CARD_BUFFERS_MIN_KB=256`) and `0 MiB` card windows (`default_window_card_mb`), even though `card_make_before` (`host.rs:4564-4568`) uses `card_hash_bytes` (`0.024%`, `< 1 MiB`) rather than 2x twin copies.
4. **Cold Shader / Pipeline Cache (`%LOCALAPPDATA%\victory\cache` empty):**
   - No pre-translated shaders or warmed D3D12 PSOs existed, causing continuous compile hitches during gameplay.
5. **Severe Host RAM Pressure + Unpinned Optimus dGPU:**
   - Pre-launch free RAM measured `0.80–3.22 GB` of `15.74 GB` (`79–94%` load), immediately triggering `residency::constrained_host_ram()` (`<= 4 GiB` enter, `>= 6 GiB` exit), throttling staging/prefetch (`pool.rs:89-90`, `residency.rs:111-112`) and paging working sets to disk.
   - `HKCU\Software\Microsoft\DirectX\UserGpuPreferences` had no high-performance entry (`GpuPreference=2;`) for `victory.exe` or `game_scarlett_master.exe` on this Intel + NVIDIA Optimus laptop.

---

## 2. Summary of Applied Code & Workspace Changes

### A. Patched & Rebuilt `victory.exe` (`c:\Games\VIctory-NVIDIA-3050` -> `c:\Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK\victory.exe`)
*(Original `victory.exe.bak` was left untouched.)*
- **`crates/victory-gpu/src/shadow.rs`**:
  - `default_card_limits_mb` (`<= 6 GiB`): raised from `(16, 10% [192..320])` to `(16, 19% [512..768])` -> **`752 MiB`** default on `3962 MiB` RTX 3050.
  - `default_window_card_mb`: added `3–8 GiB` tier (`6% [192..256]`) -> **`237 MiB`** default on `3962 MiB` (still hard-gated at `<= 80%` DXGI usage by `window_room_for()`).
  - `default_memory_card_mb` (`<= 6 GiB`): lowered from `512 MiB` to **`128 MiB`** since Ray Tracing (`VICTORY_BVH_BUILDER`) is off.
- **`crates/victory-gpu/src/resource.rs`**:
  - `room()`: changed `VICTORY_TEXTURE_BUDGET_MB` to an upper-bound check (`if filled >= limit { return false; }`) so DXGI `used` + `targets_room_kept` + `card_room_kept` checks are never bypassed (`room_terms` updated to match).
  - `let_go_idle()`: updated tiled texture eviction accounting to add `tiled.given_bytes()` (previously `host.bytes == 0`) to `KINDS[3]` and `bytes` so eviction caps work accurately with `VICTORY_LEVELS_ON_DEMAND=1`.
- **`apps/victory/src/play.rs` & `crates/victory-gpu/src/host/menu.rs`**:
  - Default `VICTORY_CARD_BUFFERS_MIN_KB` changed from `256` to **`64`** so small hot shader buffers stay in GDDR6 VRAM instead of crossing PCIe.
  - Added **`ultraperformance`** (`0.333x` render scale) to `--dlss` CLI modes and F1 `DLSS` menu (`ULTRA PERFORMANCE`).

### B. Measured 3,367 MiB DXGI Local VRAM Partition (`Play-RTX3050-Optimal.cmd`, v5)
The card reports a **3,367 MiB DXGI budget**, not 3,962 MiB (3,962 is the card's total). The earlier preset reserved 1,300 MB of textures plus 512/128/128/256 MB of buffers/windows/directory/targets, and measured **4.25 GB in use** — about 0.9 GB spilled into shared memory (F3: `VRAM 4.3/3.3 GB  SHARED 5.5`).

| Consumer | Configuration (v5) | Measured / target |
|---|---|---|
| Render targets + depth + swapchain (720p scene) | `--dlss performance` (inert; title FSR4 renders 720p) | ~1.2–1.5 GB, not directly capped |
| Streamline (frame gen off) | `--no-framegen-ready` | ~120–180 MiB |
| Card buffers + hash overhead | `VICTORY_CARD_BUFFERS_MB=448`, `MIN_KB=64` | ≤448 MiB |
| Card allocator windows | `VICTORY_CARD_WINDOWS_MB=64` | ≤64 MiB |
| Memory-by-address directory | `VICTORY_MEMORY_CARD_MB=48` | ≤48 MiB |
| Texture pool + on-demand mip tiles | `TEXTURE_POOL=1`, `LEVELS_ON_DEMAND=1`, `TEXTURE_BUDGET_MB=850`, `TEXTURE_ROOM_PERCENT=95`, `TARGETS_MB=96` | 850 MiB cap |
| **Total local VRAM** | measured `texture queue's room` line | **3.1 GB used / 3.367 GB budget — no spill** |

`TEXTURE_ROOM_PERCENT` matters: at the old `55`, the admission line was 1,852 MB, which is **below the render targets alone** — the log then repeated `no room, new textures wait` and the world stayed untextured. At `95` (3,199 MB) textures load while the total still fits.

### C. Prepared `.cmd` Scripts in `c:\Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK\`
- **`Prepare-RTX3050.cmd`**: Configures Windows `UserGpuPreferences` (`GpuPreference=2;`) for `victory.exe` and `game_scarlett_master.exe`, downloads Streamline `v2.14.16` (`victory.exe get-dlss`) if missing, checks `upscaler-check --device`, warns/cleans stale `victory-settings.txt`, checks free host RAM (`>= 6144 MB`), and runs `victory.exe preload "%~dp0."` with `VICTORY_EARLY_DEPTH=1` (matching `play::SETTINGS` so preloaded shader/PSO cache keys align with gameplay).
- **`Play-RTX3050-Optimal.cmd`** (v5): the main preset. Series S (title renders 1280×720, FSR4 upscales to 1920×1080), frame gen off, and the fitted 3.1 GB partition above. Measured **6–8 FPS** in the world, with the GPU idle most of the frame — this is the CPU/host-RAM ceiling, not a VRAM one.
- **`Play-RTX3050-UltraPerf.cmd`**: identical fitted partition to `Optimal` with `--dlss ultraperformance`. Because DLSS is inert on this title, it renders the same 720p scene — kept as an alternative entry point, not a faster one.
- **`Play-RTX3050-SeriesX-4GB.cmd`**: Series X profile (`--series-x --res 1080to1440`). **Not recommended on 4 GB**: the larger title render targets are the one part of the budget no switch can cap, and they are what pushes the process into the world-load `0x8007000E`.
- **`Play-RTX3050-FSR3-FrameGen.cmd`**: 2x AMD FSR 3 Frame Generation (requires AMD-signed `amd_fidelityfx_loader_dx12.dll` + `amd_fidelityfx_framegeneration_dx12.dll` in `.\fidelityfx\`). **Not viable on 4 GB** — frame generation adds history buffers to a budget the base scene already fills.

---

## 3. Manual Settings Checklist (OS, Driver 621.40, Laptop, RAM, F1)

Apply these once before launching (only `UserGpuPreferences` is automated by `Prepare-RTX3050.cmd`):

### 1. Windows Graphics & Power
- **Windows Settings -> System -> Display -> Graphics**:
  - Confirm both `c:\Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK\victory.exe` and `c:\Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK\game_scarlett_master.exe` are set to **High performance (NVIDIA GeForce RTX 3050 Laptop GPU)** (`Prepare-RTX3050.cmd` writes `GpuPreference=2;` automatically).
  - **Change default graphics settings -> Hardware-accelerated GPU scheduling (HAGS)**: **On** (Windows 11 default).
- **Power & Thermal Profile**:
  - Plug in the **AC power adapter**.
  - Open **ASUS Armoury Crate** and select **Performance** or **Turbo** mode so the RTX 3050 runs at its full **75 W** power limit rather than 60 W / Silent throttling.

### 2. NVIDIA Control Panel (Driver `621.40` -> Manage 3D Settings)
- **Global Settings**:
  - `Shader Cache Size`: **10 GB** (or **Unlimited**) — critical so preloaded/warmed PSOs are not evicted.
- **Program Settings** (add both `victory.exe` and `game_scarlett_master.exe`):
  - `Power management mode`: **Prefer maximum performance**
  - `Texture filtering - Quality`: **High performance**
  - `Low Latency Mode`: **On** (not Ultra)
  - `Threaded optimization`: **On**
  - `Vertical sync`: **Off** (or *Use the 3D application setting*)
  - `OpenGL rendering GPU` / `CUDA - GPUs`: **NVIDIA GeForce RTX 3050 Laptop GPU**

### 3. Free Host System RAM (Mandatory: >= 6–8 GB Free Before Launch)
`residency.rs` enters `PRESSURED` throttling whenever available physical RAM drops to `<= 4 GiB` and does not exit until `>= 6 GiB` is free.
1. Close Chrome/Edge/Firefox, Discord/Electron apps, VS Code/IDEs, Android emulators (e.g., LDPlayer `dnplayer.exe` / `Ld9BoxHeadless.exe`), and recording overlays.
2. Check top RAM consumers in PowerShell before launching:
   ```powershell
   Get-Process | Group-Object ProcessName | ForEach-Object {
     [PSCustomObject]@{Name=$_.Name; MB=[math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB, 1)}
   } | Sort-Object MB -Descending | Select-Object -First 15
   ```
3. Verify **>= 6,144 MB (ideally 7,500+ MB) Free RAM** (`Prepare-RTX3050.cmd` checks this in Step 5).

### 4. In-Game F1 Menu Settings
> **Important:** Do **NOT** click `SAVE AND RESTART NOW` inside F1 when using `.cmd` launchers — F1 restarts drop `--set` overrides from `.cmd` files, and saving writes `%LOCALAPPDATA%\victory\victory-settings.txt`, which overrides `.cmd` flags on future launches. If you ever save in F1 and want to switch `.cmd` presets cleanly, delete `%LOCALAPPDATA%\victory\victory-settings.txt` (or use `RESET ALL TO PLAY DEFAULTS` in F1).

Verify F1 shows these values when launched via `Play-RTX3050-Optimal.cmd`:
- `DLSS`: `< PERFORMANCE >` (or `< ULTRA PERFORMANCE >` in `Play-RTX3050-UltraPerf.cmd`)
- `FRAME GENERATION`: `< OFF >`
- `FPS AT THE TOP`: `< ON >`
- `CONSOLE`: `< SERIES S (FASTER) >`
- `SERIES X PICTURE`: `< 1080P TO 1440P >` (when using `Play-RTX3050-SeriesX-4GB.cmd` fallback; ignored under Series S)
- `LIGHT ESTIMATE`: `< 0.5 >`
- `REFLECTION ESTIMATE`: `< 0 >` (disabled)
- `FOG CAP`: `< 1 >` (or `< 0 >` in `UltraPerf` / `SeriesX-4GB` / `FSR3-FrameGen`, which disables fog identically to `< NONE >`)
- `RAY TRACING (SLOW, BROKEN)`: `< OFF >`
- `WATER LIGHT`: `< OFF (NO DARK BLOCKS) >`
- `HEAT HAZE AND DECAL DEFRAG`: `< LEFT OUT >`
- `EARLY DEPTH TEST`: `< ON >`
- `SKIP BIG COPY-BACKS`: `< ON >`
- `SOFT VIEWS (NO CUT FREEZES)`: `< ON >`
- `TEXTURE NO WAIT`: `< ON >`
- `CARD COMPARES FROM (KB)`: `< 64 >`
- `LEVELS ON DEMAND`: `< ON >`
- `CONSTANTS HEAP IN PLACE`: `< OFF >`

---

## 4. Step-by-Step Launch & What to Expect

1. **Free System RAM (the single biggest lever):** close every background app you can. This machine only had ~2–4 GB free at launch, and the emulator then commits ~17.5 GB, so Windows pages most of it out. Check with:
   ```powershell
   Get-CimInstance Win32_OperatingSystem | Select-Object @{n='FreeMB';e={[math]::Round($_.FreePhysicalMemory/1KB)}}
   ```
2. **Run Pre-Launch Setup:** Double-click **`Prepare-RTX3050.cmd`** inside `c:\Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK\`.
   - `[1/6]` sets `GpuPreference=2;` for both `.exe` files.
   - `[2/6]` finds the Streamline `v2.14.16` DLLs (already installed) and `[3/6]` `upscaler-check --device` reports DLSS available.
   - If `[4/6]` finds `%LOCALAPPDATA%\victory\victory-settings.txt`, press **Y** to delete it (F1 saves override `.cmd` flags).
   - `[5/6]` prints free RAM; `[6/6]` warms shader/pipeline caches.
3. **Launch the Game:** Double-click **`Play-RTX3050-Optimal.cmd`**.
4. **Measure what you actually get (do not expect 20 FPS):**
   - Let the load settle into gameplay (~2–3 minutes). Expect **6–8 FPS** with `FRAME ~130–170 MS`.
   - In the F3 panel, `GPU BUSY` is usually **0–10 ms**: the frame is spent in `SUBMIT BUSY`/`COPY BACK` on the CPU. A faster GPU will not help; a faster CPU and more RAM would.
5. **Inspect VRAM / Spillover via F3 Stats Panel:**
   - Press **F1** → **`STATS PANEL (F3)`** → Right Arrow to **`ON`** → Esc.
   - With the v5 preset, `VRAM` should read about **`3.1/3.3 GB`**. `SHARED` will still be several GB (host mirrors of title memory) — that is normal for this emulator and is not the old 0.9 GB VRAM spill.
   - If `VRAM` reads **above** the budget (e.g. `4.3/3.3`), the preset is spilling again and a world-load `0x8007000E` crash is likely.
6. **Warm newly discovered pipelines:** after a couple of minutes of gameplay, close the game and run **`Prepare-RTX3050.cmd`** once more. This reduces the pipeline-compile burst that happens on the first menu→world load.
7. **If it still crashes on a scene load (`0x8007000E`):** that is host RAM, not VRAM. Close more apps, enlarge the pagefile, or add RAM. On 16 GB the emulator cannot keep its ~17.5 GB working set resident.
8. **Other presets:** `Play-RTX3050-UltraPerf.cmd` only changes the DLSS label (inert on this title) — it will not lower the 720p render size. `Play-RTX3050-SeriesX-4GB.cmd` uses the heavier Series X profile and is not recommended on 4 GB. `Play-RTX3050-FSR3-FrameGen.cmd` needs AMD's FidelityFX DLLs in `.\fidelityfx\` and reserves extra VRAM for frame generation; on a 4 GB card it is not viable.

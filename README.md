# Lights Out — CSSD 315 Computer Graphics (Brief 12)

A top-down 2D stealth and escape game set in the dark, built in **Godot 4**. It supports **1-player** and local **2-player co-op** on a single screen. Players move through dark corridors, toggle cone torches, collect keys, hack terminals, and open doors, while guards with vision cones and dynamic torch lights detect them faster the brighter they are lit.

---

## Run
Open `project.godot` in the **Standard** build of **Godot 4** and press **F5**. The game starts at the start screen (`scenes/ui/start_screen.tscn`).
To test lighting and ray-cast shadows on their own, open `scenes/lighting/lighting_test.tscn` and press **F6**.

## Controls

### Single-player
- **WASD / Arrow keys:** move
- **Shift / Ctrl:** sprint (faster, louder footsteps)
- **F:** toggle the player torch (starts **off**)
- **R:** restart the current level
- **ESC:** pause, open Settings and Stress Test

### Local 2-player co-op
- **Player 1:** `WASD` to move, `Shift` to sprint, `F` for torch
- **Player 2:** `Arrow keys` to move, `Ctrl` to sprint
- **Co-op switches:** hold a switch to open the co-op gate while the other player advances. Both players must reach the green exit once the objectives are complete.

---

## Status against the brief

| # | Brief requirement | Status |
|---|---|---|
| 1 | Own lighting shader: ambient + $\sum$ diffuse $\times$ attenuation, normal-mapped sprites | **Implemented** in `shaders/custom_lighting.gdshader` (formula documented in shader comments). Combines ambient tint with per-light radial attenuation (`250.0` radius, `1.4` falloff), diffuse normal shading ($\max(\text{dot}(\text{normalize}(\text{NORMAL}), \text{to\_light\_3d}), 0.0)$ with a minimum floor and elevated `light_height`), optional cone shaping, and sprite albedo multiplied by `LIGHT_COLOR` and `LIGHT_ENERGY` |
| 2 | Light types: player torch (cone), flickering lamps, pulsing alarm light | **Implemented.** Player torch toggled with `F` (procedural cone `ImageTexture`), flickering lamps, and a pulsing red alarm light in `scripts/level_light.gd`. Guards also carry active cone `PointLight2D` torches synced to `view_distance` and `fov_degrees` and registered in the `"lights"` group alongside lamps and stress lights |
| 3 | 2D shadows from visibility polygons (ray casting) | **Implemented** in `scripts/visibility_raycaster.gd` (ray–segment intersection, rays at wall corners) and `scripts/visibility_polygon_2d.gd` (wall segments). In-game guard and torch cones use physics ray queries for wall clipping, and `scripts/level_manager.gd` generates `LightOccluder2D` nodes for static walls and dynamically toggles `LightOccluder2D` occluders for locked/exit doors and co-op gates as they open and close |
| 4 | Guards with vision cones; detection depends on the light level at the player | **Implemented** in `scripts/guard_ai.gd`: patrol / suspicious / chase states, a detection meter scaled by `_get_target_light_level()` (mirroring the shader's `250.0` radius and `1.4` falloff from the material/exports, checking wall raycast occlusion per light, and applying torch cone alignment across player and all guards' torches), chase to the last-seen position, and wall/exit steering |
| 5 | At least 5 levels with keys, doors, objectives; 2-player co-op | **Implemented:** 5 levels (`scenes/levels/level_1.tscn` to `level_5.tscn`) with keys, locked doors, terminals, co-op switches and gates, and 2-player co-op |
| 6 | Ambient slider and light-count stress test with FPS | **Implemented** in the pause menu: ambient slider (0.05–1.00), stress-light toggle, light count (1–200), master volume control, and live FPS counter |
| 7 | Art (sprites and normal maps) and sound | **Implemented:** Town Guards character sprites (CC0, see Credits) with normal maps, `SoundManager` autoload for procedural sound effects, footsteps, torch clicks, one-shot level-win audio (`assets/audio/level_win.wav`) on individual level clears, persistent looping final-win audio (`assets/audio/win.mp3`) paired with `BalloonOverlay.gd` on clearing Level 5, and master volume control |

### Known limitations
- The free character sheets only include the "down" facing, so characters do not turn to face left, right, or up. Facing direction is indicated by the torch and vision cones.

---

## Levels
1. **Level 1:** patrols, a key, a terminal, and a locked exit.
2. **Level 2:** more corridors, more guard coverage, and lighting hazards.
3. **Level 3:** multi-lamp lighting, tighter sightlines, faster pursuit.
4. **Level 4:** multi-key and multi-terminal layout with overlapping guard cones.
5. **Level 5:** final high-security escape, with a celebration overlay (`BalloonOverlay.gd`) and looping victory audio (`win.mp3`) on completion.

Collect all keys and complete all terminals to unlock the exit, then reach the green **EXIT**. Level progress, ambient light, and master volume are saved locally in `user://lights_out_progress.cfg`.

---

## Tools & tech stack
* **Game engine:** Godot 4 (Standard build, GDScript and the Godot Shading Language)
* **Character art:** Town Guards Vol.1 free sample (CC0), animated from sprite sheets (see Credits)
* **Normal maps:** Generated per character sheet in `assets/normals/`
* **Lighting & occlusion:** Custom `canvas_item` shader (`shaders/custom_lighting.gdshader`) with diffuse normal shading, procedural cone `ImageTexture` torches, runtime `LightOccluder2D` generation for walls, and dynamic `LightOccluder2D` toggling for doors and co-op gates
* **Level and UI visuals:** Drawn in Godot (`_draw()` shapes and Control nodes, including `BalloonOverlay.gd`)
* **Audio:** Procedural `AudioStreamWAV` synthesis through the `SoundManager` autoload plus custom audio tracks in `assets/audio/` (`level_win.wav` for level clears, `win.mp3` looping on final victory)
* **Version control:** Git + GitHub

---

## Project folder structure

```text
lights_out/
├── project.godot
├── README.md
├── .editorconfig
├── .gitattributes
├── .gitignore
├── assets/
│   ├── sprites/
│   │   ├── south-west.png
│   │   └── town_guards/   # guard_01.png … guard_06.png sheets + CREDITS.txt
│   ├── normals/
│   │   ├── south-west_n.png
│   │   └── town_guards/   # guard_01_n.png … guard_06_n.png normal-map sheets
│   └── audio/             # level_win.wav, win.mp3, optional custom effects
├── scenes/
│   ├── levels/            # game.tscn, level_1.tscn … level_5.tscn
│   ├── lighting/          # lighting and visibility-polygon test scene
│   ├── player/            # player.tscn (PointLight2D torch, animated sprite sheet)
│   ├── guards/            # guard.tscn (PointLight2D torch, animated sprite sheet)
│   └── ui/                # start screen, end screen, celebration overlay
├── scripts/               # guard_ai, stealth_player, sheet_animator, level_manager,
│                          # level_light, sound_manager, game_flow, BalloonOverlay,
│                          # coop_level_preview, end_screen, start_screen,
│                          # visibility_raycaster, visibility_polygon_2d
└── shaders/               # custom_lighting.gdshader
```

Character sheets are $8 \times 2$ grids of $96 \times 96$ frames: row 1 is idle (4 frames), row 2 is walk (8 frames). `scripts/sheet_animator.gd` plays them. Each character sheet is paired with its matching normal-map sheet via `CanvasTexture`.

---

## Getting started (for team members)

1. **Install the tools:** use the agreed stable **Standard** build of **Godot 4** on every machine.
2. **Clone the repository:**
   ```bash
   git clone <your-repo-url>
   cd lights_out
   ```
3. **Create a feature branch.** Never commit directly to `main`:
   ```bash
   git checkout main
   git pull origin main
   git checkout -b feat/your-feature-name
   ```
4. **Open in Godot 4:** click **Import** and select `project.godot`. Confirm `GameFlow` and `SoundManager` are enabled under **Project → Project Settings → Globals → Autoload**.
5. **Commit and open a Pull Request** into `main` when your change is tested. Do not commit temporary files (`*.tmp`).

---

## Credits
- **Character sprites:** *Town Guards Vol.1* free sample, licensed **CC0** (public domain). Source, license, and the files used are listed in `assets/sprites/town_guards/CREDITS.txt`. Sprite pixels are unchanged; normal maps were generated for the character sheets.
- **Sound effects:** generated in code by `SoundManager`, paired with `assets/audio/level_win.wav` and `assets/audio/win.mp3`.

---

## Academic integrity and AI declaration
The lighting shader and the ray-casting visibility code are the group's own work. AI tools were used to explain concepts, review the code, and troubleshoot bugs, as declared in the final report and the weekly build diary. In particular, AI assistance was used for:
- reviewing `custom_lighting.gdshader` and the raycaster, adding diffuse normal shading with the formula comment, and aligning detection light calculations (`guard_ai.gd`) with shader radius/falloff (`250.0` / `1.4`), wall raycasts, and torch cone facing across all guards;
- guard AI refinements (chasing the last-seen position instead of the live position, wall steering, fitting the guard cone `PointLight2D` to `view_distance` and `fov_degrees`, and running physics queries in the physics step);
- restructuring level loading to instance `player.tscn` and `guard.tscn`, auto-generating wall `LightOccluder2D` nodes, dynamically toggling door/co-op gate `LightOccluder2D` nodes, registering level/stress lights in the `"lights"` group, and restoring the input map in `project.godot`;
- procedural cone torch `ImageTexture` generation in `stealth_player.gd` and `guard_ai.gd`, plus sprite-sheet animation (`sheet_animator.gd`);
- final-level victory celebration (`BalloonOverlay.gd`, `end_screen.gd`), persistent/level-win audio in `sound_manager.gd`, UI layout cleanup, and documentation.

Any member can explain and modify the lighting, shadow, and detection code live.
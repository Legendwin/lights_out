# Lights Out — CSSD 315 Computer Graphics (Brief 12)

A top-down 2D stealth and escape game set in the dark, built in **Godot 4**. It supports **1-player** and local **2-player co-op** on a single screen. Players move through dark corridors, toggle cone torches, collect keys, hack terminals and open doors, while guards with vision cones detect them faster the brighter they are lit.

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
| 1 | Own lighting shader: ambient + Σ diffuse × attenuation, normal-mapped sprites | **Implemented** in `shaders/custom_lighting.gdshader` (formula in the shader comments). Ambient is controlled by the shader and the level's ambient slider. Sprite colour and ambient levels are still being tuned |
| 2 | Light types: player torch (cone), flickering lamps, pulsing alarm light | **Implemented.** Player torch toggled with `F` (cone light `assets/lights/torch_cone.png`), flickering lamps and a pulsing red alarm light in `scripts/level_light.gd`. Guards also carry a cone torch (visual only) |
| 3 | 2D shadows from visibility polygons (ray casting) | **Implemented in our own code** in `scripts/visibility_raycaster.gd` (ray–segment intersection, rays at wall corners) and `scripts/visibility_polygon_2d.gd` (wall segments). The in-game guard and torch cones use Godot's physics ray queries for wall clipping |
| 4 | Guards with vision cones; detection depends on the light level at the player | **Implemented** in `scripts/guard_ai.gd`: patrol / suspicious / chase states, a detection meter scaled by the light level at the player, chase to the last place the player was seen, wall steering |
| 5 | At least 5 levels with keys, doors, objectives; 2-player co-op | **Implemented:** 5 levels (`scenes/levels/level_1.tscn` to `level_5.tscn`) with keys, locked doors, terminals, co-op switches and gates, and 2-player co-op |
| 6 | Ambient slider and light-count stress test with FPS | **Implemented** in the pause menu: ambient slider (0.05–1.00), stress-light toggle, light count (1–200), live FPS counter |
| 7 | Art (sprites and normal maps) and sound | **Implemented:** Town Guards character sprites (CC0, see Credits) with Laigter normal maps, `SoundManager` autoload for procedural sound effects, footsteps, torch clicks and volume control |

### Known limitations
- The free character sheets only include the "down" facing, so characters do not turn to face left, right or up. Facing is shown by the torch and vision cones.
- Godot lights are not occluded by our wall geometry, so a torch's light can pass through thin walls even though the drawn cones are clipped.
- A guard's torch is visual only; it does not add to the light level used for detection.

---

## Levels
1. **Level 1:** patrols, a key, a terminal and a locked exit.
2. **Level 2:** more corridors, more guard coverage and lighting hazards.
3. **Level 3:** multi-lamp lighting, tighter sightlines, faster pursuit.
4. **Level 4:** multi-key and multi-terminal layout with overlapping guard cones.
5. **Level 5:** final high-security escape, with a celebration screen on completion.

Collect all keys and complete all terminals to unlock the exit, then reach the green **EXIT**. Level progress, ambient light and master volume are saved locally in `user://lights_out_progress.cfg`.

---

## Tools & tech stack
* **Game engine:** Godot 4 (Standard build, GDScript and the Godot Shading Language)
* **Character art:** Town Guards Vol.1 free sample (CC0), animated from sprite sheets (see Credits)
* **Normal maps:** Laigter, generated per character sheet
* **Level and UI visuals:** drawn in Godot (`_draw()` shapes and Control nodes)
* **Audio:** procedural `AudioStreamWAV` synthesis through the `SoundManager` autoload (optional `.wav`/`.ogg` overrides)
* **Version control:** Git + GitHub

---

## Project folder structure

```text
lights_out/
├── project.godot
├── README.md
├── .gitignore
├── .gitattributes
├── assets/
│   ├── sprites/
│   │   └── town_guards/   # guard_01.png … guard_06.png sheets + CREDITS.txt
│   ├── normals/
│   │   └── town_guards/   # guard_0N_n.png normal-map sheets (Laigter)
│   ├── lights/            # torch_cone.png cone light texture
│   └── audio/             # optional custom .wav / .ogg effects
├── scenes/
│   ├── levels/            # game.tscn, level_1.tscn … level_5.tscn
│   ├── lighting/          # lighting and visibility-polygon test scene
│   ├── player/            # player.tscn (torch, animated sprite sheet)
│   ├── guards/            # guard.tscn
│   └── ui/                # start screen, end screen, celebration overlay
├── scripts/               # guard_ai, stealth_player, sheet_animator, level_manager,
│                          # level_light, sound_manager, game_flow,
│                          # visibility_raycaster, visibility_polygon_2d
└── shaders/               # custom_lighting.gdshader
```

Character sheets are 8 columns × 2 rows of 96×96 frames: row 1 is idle (4 frames), row 2 is walk (8 frames). `scripts/sheet_animator.gd` plays them. The same normal-map sheet is used for every frame.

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
- **Character sprites:** *Town Guards Vol.1* free sample, licensed **CC0** (public domain). Source, licence and the files used are listed in `assets/sprites/town_guards/CREDITS.txt`. Sprite pixels are unchanged; the normal maps were generated by the group in Laigter.
- **Sound effects:** generated in code by `SoundManager`.

---

## Academic integrity and AI declaration
The lighting shader and the ray-casting visibility code are the group's own work. AI tools (Claude) were used to explain concepts, review the code and find bugs, as declared in the final report and the weekly build diary. In particular, AI assistance was used for:
- reviewing the shader and raycaster and pointing out bugs (the group made the fixes to its own lighting code);
- guard AI fixes (chasing the last-seen position instead of the live position, wall steering, running physics queries in the physics step);
- restructuring level loading to instance `player.tscn` and `guard.tscn`, and restoring the input map in `project.godot`;
- the sprite-sheet animation script (`sheet_animator.gd`), the placeholder normal maps, and the cone-light texture `assets/lights/torch_cone.png`;
- guard perimeter clamping, procedural audio synthesis, UI layout cleanup and documentation.

Any member can explain and modify the lighting, shadow and detection code live.

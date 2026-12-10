# Lights Out — CSSD 315 Computer Graphics (Brief 12)

A top-down 2D stealth and escape game set in the dark, built in **Godot 4**. It supports **1-player solo**, **local 2-player co-op** on a single screen, and **online 2-player co-op** over ENet (`IP` + `Port`). Players move through dark corridors, toggle cone torches, collect keys, hack terminals, operate co-op switches and open doors, while guards with vision cones and their own torch lights detect them faster the brighter they are lit.

---

## Run
Open `project.godot` in the **Standard** build of **Godot 4** and press **F5**. The game starts at the start screen (`scenes/ui/start_screen.tscn`), where you choose between:
- **1P Solo**
- **Local 2P Co-op** (same screen)
- **Online Co-op** (enter Host IP and Port, click **HOST** or **JOIN**; if the chosen host port is busy, hosting automatically scans for the next free port)

Pressing **Play** starts a new game at Level 1.
To test lighting and ray-cast shadows on their own, open `scenes/lighting/lighting_test.tscn` and press **F6**.

## Controls

### Single-player
- **WASD / Arrow keys:** move
- **Shift or Ctrl:** sprint (faster, louder footsteps)
- **F:** toggle the player torch (starts **off**)
- **R:** restart the current level
- **ESC:** pause, open Settings and Stress Test

### Local 2-player co-op
- **Player 1:** `WASD` to move, `Shift` to sprint, `F` for the torch
- **Player 2:** `Arrow keys` to move, `Ctrl` to sprint, `/` (Slash) for the torch
- **Co-op switches:** hold a switch to open the co-op gate while the other player advances. Both living players must reach the green exit once the objectives are complete.

### Online 2-player co-op
- **Host (Player 1):** `WASD` to move, `Shift` to sprint, `F` for the torch
- **Client (Player 2):** `WASD` or `Arrow keys` to move, `Shift` or `Ctrl` to sprint, `F` or `/` for the torch
- **Session lifecycle:** returning to the main screen disconnects the active online session immediately and alerts the peer.

---

## Status against the brief

| # | Brief requirement | Status |
|---|---|---|
| 1 | Own lighting shader: ambient + sum of diffuse × attenuation, normal-mapped sprites | **Implemented** in `shaders/custom_lighting.gdshader` (formula in the shader comments). It combines an ambient tint with, for every light, radial attenuation (in-game materials: radius 250, falloff power 1.4), a diffuse term $\max(\mathbf{n} \cdot \mathbf{l}, 0)$ from the normal map (with a light height and a small floor), optional cone shaping, and the sprite colour multiplied by the light colour and energy |
| 2 | Light types: player torch (cone), flickering lamps, pulsing alarm light | **Implemented.** The player torch (toggled with `F`, or `/` for player 2) and a torch on every guard use cone-shaped light textures generated in code and fitted to the guard's view distance and field of view. Flickering lamps and a pulsing red alarm light are in `scripts/level_light.gd`. Lamp positions are set per level in each level scene's `lamps` metadata |
| 3 | 2D shadows from visibility polygons (ray casting) | **Implemented in our own code** in `scripts/visibility_raycaster.gd` (ray–segment intersection, rays at wall corners) and `scripts/visibility_polygon_2d.gd` (wall segments). In the game, `level_manager.gd` builds a `LightOccluder2D` for every wall when a level loads, so torches, lamps and the alarm light cast wall shadows. The guard and torch cones use Godot's physics ray queries for wall clipping |
| 4 | Guards with vision cones; detection depends on the light level at the player | **Implemented** in `scripts/guard_ai.gd`: patrol / suspicious / chase states, a detection meter scaled by `_get_target_light_level()`, chase to the last place the player was seen, and wall and exit steering. The light level uses the same radius and falloff as the shader (read from the sprite material), skips lights blocked by a wall, and scales torches by cone alignment across active players and every guard |
| 5 | At least 5 levels with keys, doors, objectives; 2-player co-op | **Implemented:** 5 levels (`scenes/levels/level_1.tscn` to `level_5.tscn`) with keys, locked doors, terminals, co-op switches and gates, local 2-player co-op, and ENet online 2-player co-op |
| 6 | Ambient slider and light-count stress test with FPS | **Implemented** in the pause menu (`SETTINGS / STRESS`): Time of Day toggle (**Night / Day**), **Baked Light Map** toggle, ambient slider (`0.05`–`1.00`), stress-light toggle, light count (`1`–`200`), master volume control, and a live FPS counter. Settings are saved between sessions and synced from host to client in online co-op |
| 7 | Art (sprites and normal maps) and sound | **Implemented:** Town Guards character sprites (CC0, see Credits) with normal maps generated in Laigter, a `SoundManager` autoload for procedural sound effects, footsteps and torch clicks, a one-shot level-win sound (`assets/audio/level_win.wav`) on each level clear, and a looping victory track (`assets/audio/win.mp3`) with `BalloonOverlay.gd` on clearing Level 5 |

### Known limitations
- The free character sheets only include the "down" facing, so characters do not turn to face left, right or up. Facing is shown by the torch and vision cones.

---

## Levels
1. **Level 1:** patrols, a key, a terminal and a locked exit.
2. **Level 2:** more corridors, more guard coverage and lighting hazards.
3. **Level 3:** multi-lamp lighting, tighter sightlines, faster pursuit.
4. **Level 4:** multi-key and multi-terminal layout with overlapping guard cones.
5. **Level 5:** final high-security escape, with a celebration overlay (`BalloonOverlay.gd`) and looping victory audio on completion.

Collect all keys and complete all terminals to unlock the exit, then reach the green **EXIT**. Settings (ambient light, day/night mode, baked light map toggle, and master volume) and the unlocked-level count are saved locally in `user://lights_out_progress.cfg`; starting a new game from the start screen resets the unlocked level while preserving settings.

**Characters:** the players use `guard_03` (player 1) and `guard_05` (player 2). Guards use four different characters, set per guard with `guard_type` in the level scenes: level 1 uses 1; level 2 uses 1 and 2; level 3 uses 1, 2 and 4; level 4 uses 2, 4 and 6; level 5 uses 1, 2, 4 and 6.

---

## Tools & tech stack
* **Game engine:** Godot 4 (Standard build, GDScript and the Godot Shading Language)
* **Networking:** Godot `ENetMultiplayerPeer` + RPC state synchronization (`scripts/coop_network.gd`, `scripts/level_manager.gd`, `scripts/stealth_player.gd`)
* **Character art:** Town Guards Vol.1 free sample (CC0), animated from sprite sheets (see Credits)
* **Normal maps:** Laigter, generated per character sheet
* **Lighting and occlusion:** a custom `canvas_item` shader (`shaders/custom_lighting.gdshader`) with diffuse normal shading, cone-shaped torch lights generated in code, optional CPU-baked static light map (`Sprite2D`), and `LightOccluder2D` nodes generated for walls at level load
* **Level and UI visuals:** drawn in Godot (`_draw()` shapes and Control nodes, including `BalloonOverlay.gd`)
* **Audio:** procedural `AudioStreamWAV` synthesis through the `SoundManager` autoload, plus `level_win.wav` (level clears) and `win.mp3` (looping on final victory) in `assets/audio/`
* **Version control:** Git + GitHub

---

## Project folder structure

```text
lights_out/
├── project.godot
├── README.md
├── .gitattributes
├── .gitignore
├── assets/
│   ├── sprites/
│   │   └── town_guards/   # guard_01.png … guard_06.png sheets + CREDITS.txt
│   ├── normals/
│   │   └── town_guards/   # guard_01_n.png … guard_06_n.png normal-map sheets
│   └── audio/             # level_win.wav, win.mp3, CREDITS.txt
├── scenes/
│   ├── levels/            # game.tscn, level_1.tscn … level_5.tscn
│   ├── lighting/          # lighting and visibility-polygon test scene
│   ├── player/            # player.tscn (torch light, animated sprite sheet)
│   ├── guards/            # guard.tscn (torch light, animated sprite sheet)
│   └── ui/                # start screen, end screen
├── scripts/               # guard_ai, stealth_player, sheet_animator, level_manager,
│                          # level_light, sound_manager, game_flow, coop_network,
│                          # BalloonOverlay, coop_level_preview, end_screen,
│                          # start_screen, visibility_raycaster, visibility_polygon_2d
└── shaders/               # custom_lighting.gdshader
```

Character sheets are 8 columns × 2 rows of 96×96 frames: row 1 is idle (4 frames), row 2 is walk (8 frames). `scripts/sheet_animator.gd` plays them. Each character sheet is paired with its normal-map sheet through a `CanvasTexture`.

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
5. **Commit and open a Pull Request** into `main` when your change is tested. Temporary `*.tmp` files are git-ignored.

---

## Credits
- **Character sprites:** *Town Guards Vol.1* free sample, licensed **CC0** (public domain). Source, licence and the files used are listed in `assets/sprites/town_guards/CREDITS.txt`. Sprite pixels are unchanged; the normal maps were generated by the group in Laigter.
- **Sound effects:** generated in code by `SoundManager`.
- **Win sounds** (from [Pixabay](https://pixabay.com/), full details in `assets/audio/CREDITS.txt`):
  - `assets/audio/win.mp3`: Sound Effect by [Advik Singh](https://pixabay.com/users/scratchonix-50592769/?utm_source=link-attribution&utm_medium=referral&utm_campaign=music&utm_content=366449) from [Pixabay](https://pixabay.com//?utm_source=link-attribution&utm_medium=referral&utm_campaign=music&utm_content=366449)
  - `assets/audio/level_win.wav`: Sound Effect by [Universfield](https://pixabay.com/users/universfield-28281460/?utm_source=link-attribution&utm_medium=referral&utm_campaign=music&utm_content=142971) from [Pixabay](https://pixabay.com/sound-effects//?utm_source=link-attribution&utm_medium=referral&utm_campaign=music&utm_content=142971)

---

## Academic integrity and AI declaration
The lighting shader and the ray-casting visibility code are the group's own work. AI tools were used to explain concepts, review the code and troubleshoot bugs, as declared in the final report and the weekly build diary. In particular, AI assistance was used for:
- reviewing `custom_lighting.gdshader` and the raycaster, and aligning the detection light calculation in `guard_ai.gd` with the shader's radius and falloff, wall raycasts and torch cone facing across all guards;
- guard AI refinements (chasing the last-seen position instead of the live position, wall steering, and running physics queries in the physics step);
- restructuring level loading to instance `player.tscn` and `guard.tscn`, generating wall `LightOccluder2D` nodes, registering level and stress lights in the `lights` group, and restoring the input map in `project.godot`;
- per-level lamp positions (`lamps` metadata in each level scene), the alarm light placement fix, and assigning a `guard_type` to each guard;
- procedural cone torch texture generation and sprite-sheet animation (`sheet_animator.gd`);
- online 2-player co-op networking (`coop_network.gd`), automatic port scanning on busy ports, disconnect cleanup when returning to the main screen, exit clearance and state synchronization;
- Time of Day (Day/Night) and Baked Light Map options in the settings menu;
- the final-level celebration (`BalloonOverlay.gd`, `end_screen.gd`), level-win and persistent win audio in `sound_manager.gd`, UI layout cleanup and documentation.

Any member can explain and modify the lighting, shadow and detection code live.
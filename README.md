# Lights Out — CSSD 315 Computer Graphics (Brief 12)

A top-down 2D stealth and escape game set in the dark, built in **Godot 4**. The target design is local **2-player co-op** on a single screen, where players use cone torches to avoid guards whose detection depends on how brightly the players are lit.

> This README separates what is **built** from what is **planned**. Update the tables as work lands.

---

## Run
Open `project.godot` in the **Standard** build of Godot 4.7.x (the same version on every machine) and press **F5**. The main scene is `scenes/levels/guard_ai_demo.tscn`.
To test lighting on its own, open `scenes/lighting/lighting_test.tscn` and press **F6**.

## Controls
- WASD / Arrow keys: move
- Shift: sprint (guards detect sprinting more quickly)
- R: retry the current level
- Enter: continue after completing a level

---

## Status against the brief

| Brief requirement | Status |
|---|---|
| 1. Own lighting shader (ambient + Σ diffuse × attenuation, normal maps) | In progress: `shaders/custom_lighting.gdshader` exists and is being debugged |
| 2. Light types: player torch (spot), flickering lamps, pulsing alarm light | Not started |
| 3. 2D shadows from visibility polygons (ray casting) | In progress: `scripts/visibility_raycaster.gd` works in `lighting_test.tscn`; not yet used in the game |
| 4. Guards with vision cones; detection depends on light level at the player | Guard cones, patrol, chase and detection meter built; light-level input is a placeholder (`_get_target_light_level`) |
| 5. At least 5 levels with keys, doors, objectives; 2-player co-op | 3 levels with exits built (single player); keys, doors, levels 4–5 and co-op not started |
| 6. Ambient slider and light-count stress test with FPS | Not started |
| 7. Art (sprites + normal maps) and sound | Sprites and normal maps for 3 characters exist; in-game art is placeholder shapes; audio not started |

## Levels (current)
1. The Training Grounds — 1 guard, simple patrol, fewer obstacles.
2. The Shadow Fortress — 2 guards, more walls, faster detection and chasing.
3. The Forbidden Castle — 3 guards, complex corridors, longer vision and faster pursuit.

Reach the green exit to complete a level. Completing a level unlocks the next one. Progress is saved locally in `user://lights_out_progress.cfg`.

---

## Tools & Tech Stack
* **Game Engine:** Godot 4 (Standard build — GDScript & Godot Shading Language)
* **2D Art & Sprites:** Krita
* **Normal Maps:** Laigter
* **Audio Editing:** Audacity
* **Version Control:** Git + GitHub

---

## Project Folder Structure

```text
lights_out/
├── project.godot
├── README.md
├── .gitignore
├── .gitattributes
├── assets/
│   ├── sprites/        # Diffuse sprites painted in Krita
│   ├── normals/        # Normal maps generated in Laigter (matching sprite names & dimensions)
│   └── audio/          # Sound effects (planned)
├── scenes/
│   ├── levels/         # Playable level scene(s)
│   └── lighting/       # Lighting and visibility-polygon test scene
├── scripts/            # GDScript: guard AI, player, level manager, ray-casting
└── shaders/            # Custom .gdshader files
```

---

## Getting Started (For Team Members)

1. **Install Required Tools:** Use the agreed stable **Standard** build of **Godot 4** on all machines.
2. **Clone the Repository:**
   ```bash
   git clone <your-repo-url>
   cd lights_out
   ```
3. **Create a Feature Branch:** Never commit directly to `main`. Branch off an updated `main`:
   ```bash
   git checkout main
   git pull origin main
   git checkout -b feat/your-feature-name
   ```
4. **Open in Godot 4:** Launch Godot 4, click **Import**, and select `project.godot`.
5. **Commit & Pull Request:** Commit small, tested changes frequently and open a Pull/Merge Request into `main` when ready.

---

## Academic Integrity & AI Declaration
The lighting shader, ray-casting visibility logic and other course algorithms are the group's own work. AI tools were used to explain concepts and to find and discuss bugs. Where AI wrote code (for example, guard behaviour fixes and level-manager cleanup), this is declared in the final report and the weekly build diary.

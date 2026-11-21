# Lights Out — CSSD 315 Computer Graphics (Brief 12)

A top-down 2D stealth and escape game set in the dark, built in **Godot 4** with local **2-player co-op** on a single screen. Players navigate dark environments using cone torches while avoiding guards whose detection depends on how brightly the players are illuminated.

---

## Course Concepts Implemented
* **Illumination & Shading:** Custom lighting shader combining ambient light + sum of Lambert diffuse lighting with distance attenuation using normal-mapped sprites.
* **Light Sources:** Player cone spotlights (torches), flickering point lamps, and pulsing coloured alarm lights.
* **2D Shadows & Visibility:** 2D shadows generated via visibility polygons using ray casting against walls.
* **Light-Based Stealth Detection:** Guard vision cones paired with dynamic light-level computation at each player's position.

---

## Core Features
* **Custom Lighting Shader:** Explicit `ambient + sum(diffuse * attenuation)` formula implemented with normal maps and documented in code[cite: 14].
* **2D Ray-Casted Shadows:** Real-time visibility polygons cast against walls and occluders[cite: 14].
* **Smart Guard AI:** Patrols with vision cones that detect players based on calculated surface illumination[cite: 14].
* **5+ Cooperative Levels:** Multi-level progression featuring keys, doors, and objectives for 2-player local co-op on one screen[cite: 14].
* **Diagnostics & Settings:** Live ambient light slider and a light-count stress test displaying real-time FPS[cite: 14].
* **Custom Art & Audio:** Original top-down sprites (Krita), normal maps (Laigter), and sound effects (Audacity).

---

## Tools & Tech Stack
* **Game Engine:** Godot 4 (Standard build — GDScript & Godot Shading Language)[cite: 2, 14]
* **2D Art & Sprites:** Krita
* **Normal Maps:** Laigter[cite: 14]
* **Audio Editing:** Audacity
* **Version Control:** Git + GitHub

---

## Project Folder Structure

```text
lights_out_godot/
├── project.godot
├── README.md
├── .gitignore
├── .gitattributes
├── assets/
│   ├── sprites/        # Diffuse sprites painted in Krita (players, guards, walls, props)
│   ├── normals/        # Normal maps generated in Laigter (matching sprite names & dimensions)
│   └── audio/          # Sound effects edited in Audacity (footsteps, alarms, doors, alerts)
├── scenes/
│   ├── player/         # Co-op player scenes and spotlight torch setup
│   ├── guards/         # Guard patrol and vision-cone scenes
│   ├── lighting/       # Flickering lamps, pulsing alarm lights, visibility polygon nodes
│   ├── levels/         # 5+ playable levels with keys, doors, and objectives
│   └── ui/             # Ambient light slider, light-count FPS stress test, HUD & menus
├── scripts/            # GDScript controllers, light-level calculation, ray-casting helpers
└── shaders/            # Custom .gdshader files (ambient + diffuse + attenuation)
```

---

## Getting Started (For Team Members)

1. **Install Required Tools:** Ensure you are running the agreed stable build of **Godot 4** across all machines[cite: 1, 2].
2. **Clone the Repository:**
   ```bash
   git clone <your-repo-url>
   cd lights_out
   ```
3. **Create a Feature Branch:** Never commit directly to `main`. Branch off an updated `main`[cite: 1]:
   ```bash
   git checkout main
   git pull origin main
   git checkout -b feat/your-feature-name
   ```
4. **Open in Godot 4:** Launch Godot 4, click **Import**, and select `project.godot`.
5. **Commit & Pull Request:** Commit small, tested changes frequently and open a Pull/Merge Request into `main` when ready[cite: 1].

---

## Academic Integrity & AI Declaration
All core graphics algorithms, custom shaders, ray-casting visibility logic, and game artwork are original work created by the group[cite: 2]. Any use of AI tools for concept explanation or debugging is documented in the project's **AI-Use Declaration** inside the final report and weekly build diary[cite: 2].
# Pixel Survival Mini — Project Rules & Swarm Guardrails

1. **Project Directory**: All code and assets for this project live under `/home/antigravity/pixel-survival-mini` (`res://` in Godot 4.3).
2. **Contract First**: Always read `docs/CONTRACTS.md` before creating or editing any file. Every item ID, monster ID, map ID, sprite filename, audio filename, `EventBus` signal, and Autoload method signature MUST match `docs/CONTRACTS.md` verbatim.
3. **Strict Directory Ownership (Swarm Anti-Collision Rule)**:
   - Never edit `project.godot`, `docs/CONTRACTS.md`, `data/*.json`, or `scripts/autoload/*.gd` during Wave 1 implementation unless explicitly instructed by the Coordinator.
   - `@art-audio` ONLY edits `tools/*` and `assets/{sprites,audio}/*`.
   - `@combat-entities` ONLY edits `scripts/entities/*` and `scenes/entities/*`.
   - `@craft-save` ONLY edits `scripts/systems/*`.
   - `@worlds-ui` ONLY edits `scripts/worlds/*`, `scenes/worlds/*`, `scripts/ui/*`, `scenes/ui/*`, and `scenes/Main.tscn`.
   - `@verifier` ONLY edits `tests/*`.
4. **Pixel Art & Retro Audio Standards**:
   - Base resolution `480x270` with integer scaling and `Nearest` texture filtering.
   - Tiles & item icons: `16x16`; characters & standard mobs: `32x32` (4-frame `128x32` horizontal strip); boss: `64x64` (4-frame `256x64` horizontal strip); Endesga-32 color palette, crisp 1px pixel edges, no anti-aliased blur.
   - Audio: SFXR / NES 8-bit chiptune synthesis (`25%/50%` pulse, triangle, stepped LFSR noise, pitch sweeps, fast arpeggios) — never dull pure sine waves.
5. **GDScript Coding Standards**:
   - Target **Godot 4.3** (`@export`, `@onready`, `CharacterBody2D`, typed GDScript `var x: int = 0`, `func foo() -> void:`). Do NOT use Godot 3 syntax (`KinematicBody2D`, `yield`, `connect("sig", self, "fn")`).
   - Gracefully guard missing textures/sounds (`ResourceLoader.exists(path)`) so headless tests never crash even if run before or during asset generation.
6. **Headless Verification**:
   - `godot` (Godot 4.3) is installed on `PATH`.
   - Verify syntax and startup with: `godot --headless --path /home/antigravity/pixel-survival-mini --quit`
   - Note: During parallel Swarm work, let `@verifier` run `godot --headless` checks after workers finish writing files so multiple Godot processes do not contend on `.godot/` import cache simultaneously.

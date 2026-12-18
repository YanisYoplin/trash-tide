# Trash Tide

A cel-shaded ocean-cleanup game in **Godot 4.8 (Forward+), typed GDScript only**.
The full design spec is `docs/GAME_SPEC.md`. Follow it exactly.

## Working rules (from the spec)
- Build **one phase at a time** (spec section 22). After each phase: stop, report in plain
  English (summary, how to test, F1 numbers, known issues) and wait for the user's go-ahead.
- The user is **not a programmer**: explain simply and comment code for beginners.
- Every phase leaves the game runnable. Never break earlier features.
- **Tunables live in `.tres` resources under `data/`** (classes in `scripts/resources/`).
  No magic numbers in gameplay scripts. Shader art constants are OK inside shaders.
- Original art only (procedural meshes, synthesized audio). Fonts are the only external
  assets (OFL, in `fonts/`). Ask before adding any other asset, plugin or dependency.
- Wind Waker-*inspired* look only; no Nintendo names/characters/assets, no real brands.
- 144 fps target: MultiMesh, pools, no per-frame allocations, fixed 60 Hz sim with
  physics interpolation, uncapped rendering.
- Zero errors AND zero warnings (scripts and shaders) before reporting.
- Commit at the end of each phase as `phase-N: ...`. Repo-local author:
  `Trash Tide Dev <dev@trashtide.local>`.

## Commands (run from the project folder)
Godot: `C:\Users\Wmcag\Godot\Godot_v4.8-stable_win64_console.exe` (call it `godot` below).

| What | Command |
|---|---|
| Import / refresh caches | `godot --headless --path . --import` |
| Create missing data files | `godot --headless --path . --script res://tools/make_default_data.gd` (add `-- --force` to overwrite) |
| Quick headless run | `godot --headless --path . --quit-after 300` |
| Tests | `godot --headless --path . --script res://tests/run_tests.gd` (exit code 1 on failure) |
| Strict warnings check | copy `tools/strict_warnings.cfg` to `override.cfg`, run `godot --headless --path . --script res://tools/check_scripts.gd`, then DELETE `override.cfg` |
| Shader warnings check | `override.cfg` with `[debug]` `shader_language/warnings/treat_warnings_as_errors=true`, run a real-renderer capture, then delete it |
| Screenshots | `godot --path . -- --capture=<dir> --shots=yaw:pitch:dist,...` (`--overlay`, `--menu`, `--preset=id`) |
| Benchmark | `godot --path . -- --shots=0:50:12 --bench=10` (prints avg FPS, 1% low, GPU ms) |
| Scripted play-through | `godot --path . -- --capture=<dir> --autoplay` (hover, grab, hold-full, deposit, coins; saves `auto_NN_*.png`) |
| Try a preset tweak | add `--tweak=FIELD:VALUE` (e.g. `msaa:0`, `trash_instance_budget:30000`) to a capture/bench run |

Notes: in `--script` mode the autoloads join the tree *after* `_initialize()`, so tests run
on the first frame. Godot reads GDScript warning levels only at startup (hence `override.cfg`).
Godot's console exe prints ANSI color codes; strip them when reading logs.
Dev runs (`--capture` etc.) set `Settings.persist = false`, so they never overwrite the
user's `user://settings.cfg`.

## Architecture
- Autoloads (no `class_name`): `EventBus` (all cross-system signals), `Settings`
  (`user://settings.cfg`, display/graphics/audio/gameplay, quality presets), `GameState`,
  `SaveSystem` (shell until Phase 9: saves/backups/offline earnings), `AudioBus`
  (bus setup only until Phase 7: audio).
- `scenes/Main.tscn` = World + Vignette + SettingsMenu (Esc) + DebugOverlay (F1).
- `scenes/World.tscn` = WorldEnvironment, Sun, Sky (`SkyDome`), Ocean, Boat, CameraRig.
- **Shared wave clock**: `scripts/world/WaveMath.gd` (64-bit CPU Gerstner) mirrors
  `shaders/include/waves.gdshaderinc`. Phases are computed on the CPU and pushed as global
  shader uniforms (declared in `project.godot [shader_globals]`), so buoyancy and visuals
  never drift apart.
- **Trash** (Phase 1): `TrashField` is the source of truth: a 384x384 grid, up to 32
  pieces per cell as a bit mask, layout from seeded noise; positions/looks are hashed
  from (cell, slot), never stored. `TrashRenderer` draws the near field as one MultiMesh
  per type per *band* (detail band within `TrashLookDef.detail_radius` has outlines on
  every piece; the outer band drops small-piece outlines). Wave motion runs in the
  shader (`trash_motion.gdshaderinc`); grabbing zeroes one instance. Far away, the ocean
  shader paints a "crust" from a 1-pixel-per-cell density texture.
- **Core loop**: `PlayerControl` (mouse ray -> `TrashField.pick`, hover, grab, deposit)
  -> `GameState` hold -> `Recycler` crunches -> `Economy.coins_for_piece` -> EventBus.
  `Juice` owns pooled effects (flights, splashes, popups, coins, hitstop); `HUD` shows
  % cleaned / pieces left / coins / hold. All feel numbers live in `data/feel.tres`.
- Rendering is vertex-bound (millions of trash triangles), so the **depth prepass is
  off** (`project.godot`): it doubled the vertex work for no visible gain.
- Toon look: environment ambient is zeroed; every material's custom `light()`
  (`toon_light.gdshaderinc`) does lit = albedo x sun, shadow = albedo x sun x
  `toon_shadow_tint`. Outlines = inverted hull (`outline.gdshader`) using smoothed normals
  stored in CUSTOM0. Procedural meshes come from `MeshKit` / `BoatModels`.
- Godot pitfalls hit so far: never shadow globals (`seed`, `wrap`, `hash`, `range`...);
  the engine already has a `Sky` class (ours is `SkyDome`); hashed per-instance values in
  shaders must be `varying flat`; transparent pass for billboard clouds avoids
  depth-prepass mismatch; vertex shaders can't `return`; inner classes can't reuse a
  native class name (`Popup`); `const` arrays of dictionaries holding `Color()` aren't
  constant (use `var`); tests must reach autoloads with `get_root().get_node(^"Name")` and
  `load()` scripts that use them (autoload names don't exist when the test compiles);
  `@warning_ignore_start` must come after the class doc comment.

## Phase status
- [x] Phase 0: Project & Toon Foundation
- [x] Phase 1: Trash Field & Core Loop
- [ ] Phase 2: Sailing
- [ ] Phase 3: Economy, Shop & Tools
- [ ] Phase 4: Skill Tree & Milestones
- [ ] Phase 5: Late-Game Power Fantasy
- [ ] Phase 6: Full Art & Juice Pass
- [ ] Phase 7: Audio
- [ ] Phase 8: Streamer Integration
- [ ] Phase 9: Ship It

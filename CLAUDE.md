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
- Original art only (procedural meshes). The external assets are the fonts (OFL, in `fonts/`)
  and CC0 sound recordings (user request, 2026-12-24; CC0 only, list each one in
  `audio/SOUND_CREDITS.txt`). Ask before adding any other asset, plugin or dependency.
- Wind Waker-*inspired* look only; no Nintendo names/characters/assets, no real brands.
- 144 fps target: MultiMesh, pools, no per-frame allocations, fixed 60 Hz sim with
  physics interpolation, uncapped rendering.
- Zero errors AND zero warnings (scripts and shaders) before reporting.
- Commit at the end of each phase as `phase-N: ...`. Repo-local author:
  `Trash Tide Dev <dev@trashtide.local>`.

## The team
Three people work on this game, each with their own Claude. YanisYoplin: sound effects, music, final decisions, live
stream testing, merging. Bread: technical testing, gameplay flow, New Ocean+, performance, graphics presets. Jaishun:
quality of life, visual presentation, UI and wording, chat events, new ideas. If it isn't clear who you're working
with, ask. Then read `docs/team/README.md` (who owns which files, branches, pull requests) and that person's list in
`docs/team/`: `YANIS.md`, `BREAD.md` or `JAISHUN.md`. Tick finished work off in `docs/team/CHECKLIST.md`. Playtest answers
go in `docs/team/reviews/`.

## Spec changes the user approved
- **First-person play (Phase 1.5, approved 2026-12-17).** The player stands on the
  dinghy deck in first person (mouse-look, head sways with the boat), visible cartoon
  hands reach out, grab the hovered piece, carry it, and drop it into the Recycler's
  funnel by hand. This replaces the spec's third-person orbit camera as the main view,
  E-to-deposit-from-anywhere and auto-flying trash. The reach circle and hover outline
  stay. Bare Hands get a short, arm's-length reach (spec: "tiny reach"). A third-person
  toggle for sailing is planned for Phase 2.
- **Steer from the tiller (Phase 2, approved 2026-12-17).** W A S D sail the boat while
  you stay in first person at the tiller; the mouse still looks and grabs. The reach
  is no longer a circle around your feet: stretchy cartoon arms grab anything within
  `ToolDef.reach` (1.5 m) of the boat's edge, shown as a dashed line hugging the hull
  (a capsule). V switches to a camera behind the boat (mouse pointer aims there).
- **Phase 5.5 revisions (approved 2026-12-20).** The user's 14 notes after playing Phase 5:
  walk the deck in first person (W A S D, Space jumps, F takes/leaves the tiller; hand
  tools reach ~1.5 m **from where you stand**, a circle that follows you; jump the rail =
  "Man overboard!", back at the deck centre); a two-level **Autopilot** upgrade (Cruise
  Control, Trash Seeker); every hull **ploughs** through trash (bigger = thicker, faster);
  automatic **Depth Charge Racks** firing port and starboard; **Extra Cranes** (up to 4);
  the Eco Galleon is now the modern **Eco Clipper**; tiers 4-6 remodelled as big modern ships
  with walkable decks plus new tier 7 **Tidebreaker** and tier 8 **Ocean Ark** (7/8 hotbar
  slots); most upgrades go to level 25 (later levels add less); calmer late-game text (coin
  tally, popup cap, one announcement at a time, hints retire, popups All/Big only/Off);
  whirlpool really sucks trash in; no water through decks; drones search ~45 m (+ Drone
  Range) and all take off; at 100% every animal dances in sync around the boat.
- **Real recorded sounds (requested 2026-12-24).** "Much more satisfying" audio, above all
  picking up, the grinder and upgrades, from free sound libraries instead of code. The spec's
  "all audio synthesized" rule no longer applies to sound effects (music and sea are still live).
- **Phase 6.5 revisions (approved 2026-12-21).** The user's notes after Phase 6: remodel
  the dolphins, orcas and whale (real tails, clean markings); mid-to-late tools much
  stronger so lots of trash comes in at once (the vacuum most of all); the crane arm must
  not come apart; calmer late-game text, Recycler coins must not fly across the screen.
  Blender isn't installed: the animals stay procedural (`CreatureModels`).

## Commands (run from the project folder)
Godot: `C:\Users\Wmcag\Godot\Godot_v4.8-stable_win64_console.exe` (call it `godot` below).

| What | Command |
|---|---|
| Import / refresh caches | `godot --headless --path . --import` |
| Create missing data files | `godot --headless --path . --script res://tools/make_default_data.gd` (add `-- --force` to overwrite) |
| Quick headless run | `godot --headless --path . --quit-after 300` |
| Tests | `godot --headless --path . --script res://tests/run_tests.gd` (exit code 1 on failure). It takes a minute: run `-- --part=1/3`, `2/3` and `3/3` at the same time, or `-- --only=audio`. The other suites are `tests/test_*.gd` |
| Strict warnings check | copy `tools/strict_warnings.cfg` to `override.cfg`, run `godot --headless --path . --script res://tools/check_scripts.gd`, then DELETE `override.cfg` |
| Shader warnings check | `override.cfg` with `[debug]` `shader_language/warnings/treat_warnings_as_errors=true`, run a real-renderer capture, then delete it |
| Screenshots | `godot --path . -- --capture=<dir> --shots=20:-17,0:50:12` (`Y:P` = first person yaw:pitch, `Y:P:D` = camera behind the boat: degrees around it (0 = behind) : pitch : distance; `--overlay`, `--menu`, `--menu-tab=N`, `--look-prompt`, `--cheats`, `--preset=id`; Phase 3: `--coins=N`, `--buy=ID[:LV],...` (free, e.g. `--buy=fishing_skiff,claw_crane`), `--shop`, `--shop-tab=N`, `--showcase` (NEW BOAT! show, saves `show_NN.png`)) |
| Benchmark | `godot --path . -- --shots=20:-17 --bench=10` (benches the first view; prints avg FPS, 1% low, GPU ms) |
| Benchmark while sailing | add `--bench-sailing` (clears an 18 m bay, sails in circles: wake, spray, trash rocking all on) |
| Phase 4 captures | `--eco=N` (Eco Points), `--skills=all\|ID,...` (free stops), `--clean=PCT` (cleans closest-first, hands out milestones), `--skill-tree` (opens the Sea Chart), `--milestone=N` (plays show N, 0-based), `--wildlife` (every animal, `life_*.png`), `--deckhand` (every move, `hand_*.png`), `--perks` (whirlpool, nitro, ram, crane autopilot, `perk_*.png`; needs `--skills=all --buy=fishing_skiff,claw_crane,scoop_net`) |
| Scripted play-through | `godot --path . -- --capture=<dir> --autoplay` (first person, real button presses: hover, reach, carry, hands full, arrow, drop, coins, big-item hug, too far, 14 cycles; saves `auto_NN_*.png`). `--third-person` runs it with the camera behind the boat |
| Scripted sailing | `godot --path . -- --capture=<dir> --sail` (clears a lane, sails it in first person, V-glide to the camera behind, turn, bump the lane end, flapping sail into the wind; saves `sail_NN_*.png`, prints speed and bump) |
| Phase 5 captures | `godot --path . -- --capture=<dir> --late` (boats 4-6, every Recycler close up, Black Hole spaghetti, drones, whirlpool + laser fired through the hotbar, booms while sailing, Sonar Ping at 98.5%, big map, light pillars; saves `late_*.png`, prints what each took) |
| Late-game benchmark | `godot --path . -- --shots=20:-17 --bench=10 --bench-sailing --buy=cleaner_drones,drone_count:7,sweeper_booms,mothership,black_hole_recycler` |
| Full-kit benchmark (5.5) | `... --bench=10 --bench-sailing --buy=claw_crane,cleaner_drones,drone_count:7,sweeper_booms,ocean_ark,black_hole_recycler,depth_charges,charge_racks:3,extra_crane:3` |
| Phase 5.5 captures | `--walk` (tiller, walk, rail reach, overboard, stairs on ships, Cruise Control, Trash Seeker; `walk_*.png`; don't also `--buy=autopilot`, it grants the levels itself), `--plough` (full sail into the trash, `plough_*.png`), `--bench-plough` (benchmark while shoving), `--charges` (watch the racks; buy `depth_charges` + a Trawler or bigger), `--win-dance` (the 100% show, `dance_*.png`), `--rough=0.35` (rough seas, for deck-water checks) |
| Phase 6 captures | `--fx` (effects kit: puffs, booms, flashes, streaks, then a big clear rolling to blue; `fx_*.png`), `--time=X` (hold the time of day: 0 = sunrise, 0.31 noon, ~0.6 sunset, 0.8 night, 0.97 dawn), `--splash` (photographs the boot splash, prints the shader warm-up time; `splash_*.png`), `--list-draws` (prints every visible 3D object, for hunting extra draw calls). F3 has Time: sunset / Night / Dawn / Day buttons |
| Scripted tool use | `godot --path . -- --capture=<dir> --buy=... --tools` (uses every owned tool for real in first person, then lets the conveyor work; saves `tool_NN_*.png`, prints what each tool took) |
| Phase 6.5 captures | `--busy` (full late kit from the deck: booms, drones, charges, cranes, vacuum; `busy_*.png` every 2 s, prints pieces/s and coins/s), `--crane-reach` (a deck crane near / middle / full reach, `crane_*.png`; buy a Trawler + `claw_crane`) |
| Cook the sounds | `godot --headless --path . --script res://tools/cook_sounds.gd -- --from=sound_sources [--only=id,...] [--list]` (mixes the raw recordings into `audio/sfx/<id>_<take>.wav`, prints loudness / squash / peak per sound, "TOO HOT" = clips). `sound_sources/` is gitignored (84 MB); on another PC fetch the numbers in `audio/SOUND_CREDITS.txt` first |
| Sound lab | `godot --headless --path . --script res://tools/sound_lab.gd -- --out=<dir> [--only=id,...]` (every finished sound as the game plays it: WAV + spectrogram PNG, prints secs / peak / rms / brightness) |
| Music lab (Phase 7) | `godot --headless --path . --script res://tools/music_lab.gd -- --out=<dir> [--seconds=20]` (records the band at 0/25/50/75%, the dance tune and every tune in the song book to WAV + spectrogram; prints their notes and ms of CPU per second of sound; `--only=stages` or `tunes`, `--songs=1,2`: run a few side by side) |
| Change a sound | Easiest: replace the `.wav` in `audio/sfx/` (same name) and reopen the project. Or edit its recipe in `tools/sound_recipes.gd` (recordings) / `tools/sound_designs.gd` (synth ones, the band in `music()`), cook it with `--only=`, run `--import`, delete `data/audio/sound_bank.tres`, rerun the data maker. F3 has a sound test and the band at each %. |
| Record the real mix | add `--record=FILE.wav` to any capture run, or `--sound-show=<dir>` (grab combo, net, every Recycler eating, buying, jackpot: one WAV each; `--show-only=1,3_eating_4` = just those). The speakers stay silent; don't use `--audio-driver Dummy`, it blurs quick runs together |
| Animal close-ups | `godot --path . --script res://tools/creature_studio.gd -- --out=<dir> [--only=dolphin,orca,whale]` (each animal alone, side/front/back/top/below/leap views, prints vertex counts; needs a window) |
| Pace simulation | `godot --headless --path . --script res://tools/pace_sim.gd` (a bot plays the whole game to 100% and prints when it reached each spec section 12 target, plus how the late-game tools did; `-- --verbose --minutes=N`) |
| Change a price | edit `base_cost` in `data/upgrades/<id>.tres` AND the matching line in `tools/make_default_data.gd`, then rerun the pace simulation |
| Phase 8 captures | `--stream-events` (sends all 10 chat events, a chase camera follows each: `chat_NN_<id>_K.png`, prints pieces and trap checks; `--only-events=id,...`), `--chaos=SECONDS` (Chaos Mode while the boat wanders; `--chaos-rate=N` per minute; 30 s no-chat baseline first, then a line + `chaos_NN.png` every minute: events, merges, blocks, least room / squeezed seconds, drawn instances, chunks tidied, script / physics / GPU ms, fps / 1% low / worst frame (the screenshot frame is left out), objects / draw calls / triangles), `--streamer-mode`, `--webcam=0..4` (none, TL, TR, BL, BR), `--chat-panel` (opens F2), `--sim-platform=ID\|mixed` (what platform simulator viewers pretend to be on), `--fake-chats` (3 fake local bridges: TikTok, Social Stream, Streamer.bot; 8 messages from 5 platforms, then the TikTok bridge goes away and comes back: `fake_*.png`, prints events, pieces by platform, pills), `--chats-on` (every chat switch on, nothing reaches outside this PC) with `--menu --menu-tab=5 --menu-scroll=PX` |
| Phase 9 captures | `--title`, `--ending` (dance, fireworks, stats, credits, New Ocean+ box, skipping), `--credits`, `--settings` (every page, key change, pretend controller, speed test), `--save-test --buy=trawler,claw_crane,scoop_net,bigger_pockets:5,shredder --skills=all --clean=2` (save, reload, damaged file, New Ocean+; own test file) |
| Does every tool pay? | `godot --path . -- --capture=<dir> --earn-test` (~100 s: uses all 11 tools for real on the slowest Recycler; prints pieces taken / paid, coins, how soon) |
| Robot player (Phase 9) | `APPDATA=<scratch folder whose path contains flow_test> godot --path . -- --flow-test=<dir>` (the real game from its first start: speed test, title, play, save, Continue, New Game, quit; also works on a packed or exported game; refuses to run on a real player folder) |
| Pack test without export templates | `godot --headless --path . --export-pack "Windows" <file.pck>`, then `godot --main-pack <file.pck>` |
| Release builds | `powershell -ExecutionPolicy Bypass -File tools\build_release.ps1` (needs the export templates; `-Only Windows`) |
| Try a preset tweak | add `--tweak=FIELD:VALUE` (e.g. `msaa:0`, `trash_instance_budget:30000`) to a capture/bench run |

Notes: in `--script` mode the autoloads join the tree *after* `_initialize()`, so tests run
on the first frame. Godot reads GDScript warning levels only at startup (hence `override.cfg`).
Godot's console exe prints ANSI color codes; strip them when reading logs.
Dev runs (`--capture` etc.) set `Settings.persist = false`, so they never overwrite the
user's `user://settings.cfg`. They also never capture the mouse (`capture_allowed = false`).
Another running game window shares the GPU and roughly halves benchmark numbers:
compare builds side by side (a `git worktree` of HEAD) instead of against old numbers.

## Architecture
- Autoloads (no `class_name`): `EventBus` (all cross-system signals), `Settings`
  (`user://settings.cfg`, display/graphics/audio/gameplay, quality presets), `GameState`,
  `SaveSystem` (saves, backups, offline earnings; see Phase 9), `AudioBus`
  (Phase 7: buses, sound bank, players; see Audio below).
- `scenes/Main.tscn` = World + Vignette + SettingsMenu (Esc) + DebugOverlay (F1); Main.gd adds the title, credits, toasts,
  controller and speed test.
  World adds `CheatPanel` (F3) only in debug builds or with `-- --debug`.
- `scenes/World.tscn` = WorldEnvironment, Sun, Sky (`SkyDome`), Ocean, Boat, CameraRig
  (the camera behind the boat). World builds the rest in code and owns
  `set_first_person(on, glide)` and the V toggle (`toggle_view`, `EventBus.view_toggled`).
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
- **First person** (Phase 1.5): `FirstPersonCamera` (`data/first_person.tres`) stands
  at `stand_position` on the boat; yaw/pitch are relative to a "leveled" boat frame
  (heading + part of the tilt, `Settings.camera_sway`). Mouse is captured only by a click.
  `DeckhandHands` (`data/hands.tres`, meshes from `HandModels`) is a child of its Camera3D
  and works in camera space: a state machine IDLE -> REACH -> CLOSE -> PULL -> CARRY ->
  DROP -> RELEASE -> RETURN (+ FALL_OUT/FALL_BACK for "too far"). The left arm is the
  right arm mirrored. Rules stay instant in `PlayerControl` (center-screen ray, aim kinds
  none/grab/full/drop/recycler via `EventBus.aim_changed`); the hands' `touched` and
  `released` signals trigger the splash and `Juice.launch_drop`. Hands + held trash use
  "view model" materials (`view_model_depth` uniform in toon_base/outline/trash_instance/
  trash_outline squeezes depth toward the camera) so they never clip into the boat.
  The reach zone is a capsule around the hull (see Sailing). HUD adds the
  `Crosshair`, the "click to look around" pill and an `EdgeArrow` toward the Recycler.
  `DeckhandHands` and `LookMath` must not reference autoloads (tests compile them).
- **Sailing** (Phase 2): `Boat` is a custom kinematic boat (no physics engine). Each
  60 Hz tick (`_sail`, substepped to `Boat.MAX_STEP`): throttle/steer -> speed along the
  bow (wind factor from `Wind.speed_factor`), keel grip, turn rate; then the hull
  `HullShape.footprint` (waterline outline + centerline points) is tested against
  `TrashField.is_navigable`; blocked -> slide along the contact normal, or stop and
  `EventBus.boat_bumped`. A move that doesn't add blocked points is always allowed, so it
  can't soft-lock. Speed/turning in `BoatDef`; look/feel in `data/sailing.tres`
  (`SailingDef`). `BoatModels.build()` returns `Parts` (hull + boom/pennant/rudder built
  around pivots); `Boat._update_rig` swings them from the apparent wind (boom spring with
  side hysteresis, `sail_state.x` = luff -> sail flap in `toon_flex`). `Wind`
  (`data/wind.tres`) is a pure function of time and pushes the `wind` global.
  `SailingFx`: wake = one fixed strip mesh whose shape comes from a 48-point `trail`
  uniform array (`wake.gdshader`), bow spray pool, bump feedback (splash, `Boat.jolt`,
  view kick / `CameraRig.shake`, `trash_push` ring in `trash_motion`), clean-water star
  bursts (`clean_sparkle.gdshader`). Boat-pass rocking reads `boat_pose`/`boat_motion`
  in `trash_motion`. Reach = `HullShape.reach_segment` + `reach_radius` (half width +
  `ToolDef.reach`), pushed as `reach_segment`/`reach_ring` globals; `TrashField.pick`
  takes the segment. `CameraRig` follows the boat heading, recenters after a right-drag
  once moving, looks ahead, `glide_from()` eases out of the first-person head.
- **Clean water**: when a cell empties, `TrashField` sets `clean_age = 0` and lists it in
  `newly_cleaned`; `TrashRenderer` emits `water_cleaned` (sparkles, capped per frame) and
  ages fresh cells to 255 over `clean_fade_time` at `clean_fade_updates` Hz (per-cell
  pixel writes). Density texture A = "trash here" (255 trash, fading to 0); the ocean
  shader smooths it (4 taps) for round edges and draws the breathing, scalloped foam
  shoreline + an outer foam line (`OceanDef` shore_*), and a speed-based bow wave.
  `TrashField.clear_nearest` clears closest-first (cheats, tests, later big tools).
- **Shop & progress** (Phase 3): `data/shop.tres` (`ShopDef`) lists every `UpgradeDef`
  (`data/upgrades/`): one-time tools/boats (`grants_tool` / `grants_boat`) or levelled stats
  (`stat` + `value_at(level)`), locked by `requires`, `requires_boat_tier`, `requires_percent`.
  `Progress` (pure, lives in `GameState.progress`) owns levels, owned tools, the hotbar
  (`slots` = `BoatDef.tool_slots`: 1-8; a new tool fills an empty slot, else replaces the
  lowest-tier one), stat values, prices (`plan` = x1/x10/MAX) and plain-English lock reasons.
  `GameState.buy` pays then `_apply_purchase` (milestone time, `upgrade_purchased`,
  `hotbar_changed`, `tool_changed`); `GameState.grant` is free (cheats, dev flags).
  `Combo` (pure, `GameState.combo`): every grab adds `ToolDef.combo_weight`; each piece
  remembers its multiplier and pays with it when the Recycler crunches it.
- **Tools**: `CleanupTool.create(def, progress)` picks by `ToolDef.kind`: Hands, GrabberStick,
  ScoopNet, ClawCrane, MagnetPulse, VacuumHose (`scripts/entities/tools/`). They give reach,
  cooldown and area (plus upgrades) and pick `targets()` with `TrashField.gather_capsule`
  (`metal_mask()` for the magnet, a cone for the vacuum). Phase 6.5: the **vacuum and magnet
  are `auto_deposit`**: their catch skips the hold and is paid as one `BigTools.haul` (no
  per-piece Lucky Duck / Whirlpool count). The vacuum is a firehose: `_suck` takes
  `CleanupTool.suction_rate()` pieces/s (size upgrade squared x pieces mult / cooldown; a
  `VacuumHose.max_pieces()` gulp = 0.25 s of it, at most `feel.vacuum_max_per_frame`) and
  shows only `vacuum_shown_per_second` of them (`Juice.launch_suck`); the magnet shows
  `magnet_shown_pieces`, a crane load `crane_shown_pieces` (the rest go in unseen).
  The crane jib is a 3-stage telescope (`ToolModels.CRANE_STAGE_TRAVEL`, sums to
  `DeckCrane.MAX_EXTEND`, always overlapping). `ToolHands` (camera child, meshes
  from `ToolModels`) animates held tools; bare hands still use `DeckhandHands`. The
  `DeckCrane` (one per `BoatDef.crane_mounts` spot in use, tier 3+) swings out, drops the claw, grabs a
  circle, swings over the hopper, then stows over the side. The `Conveyor` moves the oldest
  deck-pile piece into the hopper whenever `Recycler.has_room()`.
- **Shop UI**: `ShopScreen` (Tab; state SHOP, the world keeps running), `ShopIcons`
  (procedurally drawn icons), `IconView`, `Hotbar` (keys 1-8, recharge pie), `ComboMeter`
  (appears from the 2nd quick grab).
- **Boats**: tiers 1-3 (`leaky_dinghy`, `fishing_skiff`, `trawler`). Buying one plays
  `BoatShowcase` (state CINEMATIC: its own orbiting camera, smoke puffs, confetti, banner;
  `EventBus.new_boat_show` hides the HUD and hands) and calls `World.swap_boat` (clears and
  pays for the trash under the bigger hull, `Boat.change_def`, recycler, pile, zoom, deck
  gear). The ocean's `hull_dent` sinks the water under the hull so foam never shows through
  a low deck.
- **Eco Points & Sea Chart** (Phase 4, key K): `data/skill_tree.tres` (`SkillTreeDef`, 35 stops
  in five branches) -> `SkillTree` (pure; states OWNED / AVAILABLE / LOCKED / BLOCKED, BLOCKED =
  needs a game part that isn't there yet, `GameState.has_feature`). `collect_mods` feeds
  `Progress.set_skill_mods`, so every stat is (shop + adds) x multipliers; tricks are
  `perk_...` stats (`Progress.perk`). Streamer, drone and offline stops stay BLOCKED until
  their phases set `GameState.features`. UI: `SkillTreeScreen` + `widgets/SeaChart`
  (custom-drawn parchment, pan/zoom, ink splash).
- **Perks** (`scripts/systems/Perks.gd`, numbers in `data/perks.tres`): whirlpool, Nitro Gust
  (Shift, `GustBadge`), Ram Scoop, Sticky Hull, Crane Autopilot, Lucky Duck. CRIT and Magnetic
  Mesh live in `PlayerControl`; Golden Grinder and Coin Fountain in `Recycler`. All announce
  with `EventBus.perk_triggered`. Pieces they take go straight to the Recycler
  (`Juice.launch_to_hopper`), never through the hold.
- **Milestones**: `World` calls `GameState.set_percent` whenever `field.removed` changes ->
  `Milestones.advance` (pure) -> Eco Points + `EventBus.milestone_reached` -> `MilestoneShow`
  (queue; slow-mo, banner, rays, `ConfettiBurst`, cheering hands/deckhand). Slow motion always
  goes through `TimeScale` (named requests, the slowest wins), never `Engine.time_scale`.
- **Wildlife** (`data/wildlife.tres`): each animal kind is one MultiMesh (`CreatureModels`,
  `creature.gdshader` bends tails and wings by vertex position). Dolphin, orca and whale are
  lofted bodies (`_loft`: Catmull-Rom rings, markings cut exactly along a paint function by
  `_paint_quad`) with lens-section fins/flukes (`_paddle`, `_flukes`). Swimmers stay in clean water
  (`_clean_area`). The water is opaque, so animals must ride high to be seen. 90% glow and 99%
  rainbow are the shader globals `biolum` and `rainbow` (fade in over 6 s).
- **Deckhand** (`Deckhand` + `DeckhandModels`, `data/deckhand.tres`): posed in code, rubber-hose
  limbs, swapped face meshes. Visible from the camera behind the boat and in the NEW BOAT!
  show, hidden in first person (there `DeckhandHands.cheer` plays). It faces -Z, so a positive
  X rotation leans back / looks up.
- **Pacing**: `data/pace.tres` (`PaceDef`) holds the section 12 targets;
  `GameState.mark_milestone` records buy times (and `first_sail` from `World`); F1 shows
  target/actual; `tools/pace_sim.gd` checks it headless.
- **Late game** (Phase 5, numbers in `data/late_game.tres` = `LateGameDef`):
  - **Recyclers are upgrades** (`UpgradeDef.grants_recycler`, `RecyclerDef.tier`,
    `Progress.recycler`, `ShopDef.starting_recycler`): rusty compactor -> Shredder -> Steam
    -> Plasma -> Black Hole. `EventBus.recycler_changed` -> `Recycler.set_model`
    (`RecyclerModels`, `black_hole.gdshader`, spaghetti flights in `Juice`).
  - **Bulk hauls**: big tools never use the hold. `BigTools.haul()` pays (combo, jackpots) ->
    `Recycler.accept_bulk` (bulk_pieces / bulk_value) -> crunched and paid in
    lumps (`EventBus.bulk_recycled`). Recyclers faster than `lump_above_per_second` lump
    ordinary pieces too. **Two lanes** (after Phase 9): the queue (hands, belt, cranes) and the bulk
    hauls are crunched side by side, and a full lane hurries so everything is paid within about
    `LateGameDef.pay_within_seconds` / Recycler Overclock (before, the vacuum could wait minutes).
    `pace_sim` copies this. The HUD shows "+N on the way" (`Recycler.waiting_coins`).
  - **Big clears**: `TrashField.cells_in_circle / cells_in_cone` (nearest first),
    `take_from_cell`, `clumps`, `list_chunk_pieces`. `ClearJob` time-slices a clear at
    `pieces_per_frame` (under `TrashLookDef.mass_removal_threshold`, so the renderer never
    rebuilds).
  - **Tools 6-9**: `ToolDef.passive` tools (drones, booms) never take a hotbar slot.
    `CleanerDrones` (one MultiMesh; pads from `BoatDef.drone_pads`; they need a Trawler and
    perch on the Recycler until a Barge brings the drone bay: our way to match the spec's
    pace table (drones at ~60 min) with its boat table (Barge = drone bay)).
    `SweeperBooms` (Eco Clipper and up, `BoatDef.boom_mount`): `boom_rate` pieces/s from the V
    ahead, nearest first; the boat only advances as fast as they clear (any trash in a cell
    blocks it). Whirlpool and laser are hotbar tools: `PlayerControl` -> `BigTools.fire`
    (`vortex` / `laser_burn` globals in `trash_motion`, `laser_beam.gdshader`), Mothership only
    (`min_boat_tier` 6; the laser comes from `BoatDef.uplink_mount`).
  - **Boats 4-8** (Phase 5.5): `ShipModels` (see below); radar, turbines and the uplink dish
    are `Parts` spinners turned by `Boat`.
  - **Last 1%**: `Sonar` (R) unlocks under `sonar_unlock_share` of the trash left: an
    expanding ring, then beacons on the biggest clumps. Under `pillar_threshold` pieces
    every piece gets a light pillar. `MiniMap` (M, top-right, `minimap.gdshader` reads the
    density texture) shows the boat, beacons and pillars.
  - F3 adds Late-game kit, Next Recycler, Leave 2% (Sonar), Leave 1,000 pieces.
  - Pacing: the sim has the bot use every tool (big-shot spot search, ploughing, drone trips);
    booms take ~half the ocean. Change late prices -> rerun it.
- **Phase 5.5** (the user's revisions):
  - **Walking**: `DeckWalker` (`data/deck.tres` = `DeckDef`) keeps your feet in boat space
    and rides the waves; `FirstPersonCamera` follows it (head-bob). `DeckMap` (from
    `BoatModels.deck_map` / `ShipModels.deck_map`) = floor areas with heights (stairs are
    ramps), blocks (Recycler, cabin, mast...), rails, `center`, `waypoints` (stair foot/top
    on ships). Rail rule (`_try_move`): on the ground a rail stops you unless you're on top
    of it; mid-jump you clear it if it's within `vault_height` of where you jumped from.
    Over the side -> `fell_overboard`, fade, back at `center`. F = tiller
    (`toggle_tiller`); V always puts you at the tiller. Hand tools reach from your feet
    (zero-length reach segment), the crane/drones/booms/charges/whirlpool/laser from the boat
    (`CleanupTool.reaches_from_boat`).
  - **Autopilot** (`Autopilot`, pure; upgrade `autopilot`, 2 levels): Cruise Control holds
    the sail setting for the speed you let go at (`Boat.cruise_throttle()`), Trash Seeker
    sails to the nearest trash and brakes so it could always stop in the room left
    (v = sqrt(2 x brake x share x gap)), stopping `seek_stop_gap` from the hull. The boat
    passes its speed into `command()`.
  - **Ploughing**: `BoatDef.plough_*` (max pieces per cell, pieces/s, speed kept...).
    `Boat._plough` -> `TrashField.shove_cell` / `move_piece` move pieces just outside the hull
    (away from the bow); `type_override` keeps a moved piece's look; `pending_added` /
    `pending_moves` tell `TrashRenderer`. % cleaned never changes (trash only moved).
  - **Depth Charge Racks** (`DepthCharges`, numbers in `LateGameDef` charge group, mounts in
    `BoatDef.charge_mounts`): each reload both sides lob barrels at the thickest spot
    (`ChargeAim.find_target`, pure, also used by `pace_sim`); blasts are `ClearJob`s hauled to
    the Recycler (`BigTools.haul`). Upgrades `charge_radius`, `charge_reload`, `charge_racks`.
  - **Extra Cranes**: `BoatDef.crane_mounts` (+ `crane_scale`), `World.cranes`, a click sends
    the nearest idle crane (`PlayerControl.CraneJob`); Crane Autopilot staggers them all.
  - **Ships** (`ShipModels`, pure): `IDS` = barge, clipper, mothership, tidebreaker, ark. A
    `Plan` per ship drives `build()` (wing sails = boom + `Parts.extra_booms`),
    `layout()` (the BoatDef numbers `make_default_data` merges in: mounts, pads, racks,
    stand position) and `deck_map()` / `perches()`.
  - **Win dance** (`WinDance`, pure beat math; numbers in `WildlifeDef` "Win dance"):
    `Wildlife.start_dance()` poses every MultiMesh animal on one beat (rings, conga, leaps,
    spy-hops, whale breach) while `CameraRig.show_orbit` circles; World starts it from the
    last milestone show and returns to first person after `dance_finished`.
  - **Popup director** (`Juice`): Recycler coins pop out of the chute and fade there
    (`pop_coins`; the HUD counter just counts up; Phase 6.5) and roll into one tally; at most
    `max_small_popups`; big announcements queue (`announce_overlap`) and a new one cuts the
    old one (`announce_cut`); `Settings.popups` All / Big only / Off. The HUD redraws
    % cleaned whenever `field.removed` changes (any way trash leaves). HUD counters bump at
    most every `counter_bump_gap`; the full JACKPOT! show at most every `jackpot_show_gap`.
  - **Drones**: scan cells near the boat (`_find_spot`), each claims its own target
    (`_claims_in`), all free drones launch with a short stagger; `drone_range` upgrade.
  - **Level caps**: `UpgradeDef.taper_from` / `taper`: full steps up to `taper_from`, then
    each step shrinks (geometric), so level 25 stays sensible.
  - **Pacing bot**: walks (deck spots, Recycler, tiller unless Trash Seeker), ploughs thin
    trash on the way, fires depth charges, shares crane work. `PaceDef.stat_budget_share`:
    stats may take only that share of all coins earned (with 25 levels there's always a
    cheap level). `goal_ids` accepts "id:N" (save for level N). Phase 6.5: it vacuums from
    where it stands (walks to the rail first) in 1 s bursts, prefers the hose over ploughing
    once `suction_rate` beats the booms, hauls vacuum/magnet catches as bulk, and prints
    what each hotbar tool took.
- **Trash MultiMesh edits** (`TrashRenderer`): hiding a piece or lighting its outline edits
  our CPU copy (`_mm_bufs`) and `_flush_instances` re-uploads each changed MultiMesh once a
  frame. Never call `MultiMesh.set_instance_*` on a MultiMesh filled with `.buffer`: after
  every rebuild Godot reads the whole buffer back from the GPU first (a ~10 ms stall).
  **Tidying** (Phase 8): removed pieces leave gaps in a chunk's buffers and added pieces
  (ploughing, chat dumps) are appended, so a busy chunk grows. `ChunkData.waste` counts both;
  `_compact` rebuilds the worst included chunk over `compact_min_waste` / `compact_waste_share`
  at most every `compact_gap` s (`TrashLookDef`), then re-uploads that band (`stat_compactions`).
- **Phase 6** (art & juice pass):
  - **ToonFx** (`scripts/systems/ToonFx.gd`, numbers in `data/fx.tres` = `FxDef`): pooled toon
    effects, `puff` / `smoke` / `boom` (kinds STEAM, SMOKE, SOOT, FIRE, DUST; banded puffs with
    curl tails, `fx_smoke*.gdshader`, `fx_curl`), `flash` (impact circles), `event_streaks` (wind
    ribbons) and `speed_lines`. `ToonFx.current` is the one in the world. Effects multiply by the
    `fx_unlit_tint` global so they darken at night.
  - **Day/night** (`DayCycle` node in World, pure math in `DayMath`, numbers in
    `data/day_cycle.tres` = `DayCycleDef` with `DayLook` dawn/sunset/night; day = `WorldLook`):
    moves the sun/moon (`sun_direction`/`moon_direction` in `sky.gdshader`: stars, moon, halo),
    repaints every 0.5 s (sun light, `toon_shadow_tint`, `fx_unlit_tint`, `sea_tint`,
    `sea_glow_boost`, fog, clouds), and hangs a lantern at the masthead (`lantern_glass.gdshader`).
    `Settings.time_of_day` = Day and night / Always day / sunset / night. `hold_at` freezes it.
  - **Rolling clears**: when many cells empty at once (`clean_roll_batch`), `TrashRenderer`
    gives each a short noise-based delay, so a big clear rolls to blue instead of popping.
  - **UI skin**: `StoryBox` (StyleBox: parchment panel + rope border + brass rivets),
    `ButtonSquash` (every Button squashes and springs on press), `TitleLogo` (animated logo),
    wooden scroll bars in `UiTheme`. Settings pages scroll.
  - **Boot splash + shader warm-up**: `Main` starts in BOOT with `BootSplash` (logo, rope bar,
    fun lines); `ShaderWarmup` draws a tiny copy of every material in the world (plus a quad
    for each spatial shader nobody uses yet) in front of the camera, then PLAYING. Dev runs
    skip it unless `--splash`.
  - **Graphics choices** on top of the preset: `Settings.small_trash_outlines`,
    `trash_budget`, `wildlife_amount`, `foam_detail` (+ `time_of_day`, `wind_streaks`).
    Gameplay reads `Settings.effective_preset()` (the preset with those applied), never
    `get_active_preset()` directly. `screen_shake` scales `CameraRig.shake` and
    `FirstPersonCamera.kick` (0 = off). Soft shadow filter per preset (`shadow_filter`).
  - Hands: `HandModels` uses smooth shading (MeshKit `smooth_shading`); decks have ribs,
    stripes and nails (`BoatModels._interior_trim`).
- **Audio** (Phase 7, sound effects rebuilt from real recordings in Phase 12):
  - **Sound effects** are finished files in `audio/sfx/` (`<id>_<take>.wav`), listed in `data/audio/sound_bank.tres`
    (`SoundBankDef` of `SoundDef`: `clips`, `climbs` = the takes are notes going up, `crowd_db` = quieter when repeated).
    They're cooked offline by `SoundKitchen` (`tools/`) from the recipes in `tools/sound_recipes.gd`: layers of recordings
    (`"rec": ["name@seconds"]`, tuning, scatter, `"glock"` = the nearest real glockenspiel note) and synth layers, balanced by
    ear loudness; every file comes out equally loud (-17 dB), so `volume_db` is the mix. Whales, laser, sonar, fanfares and two
    hums are still synth recipes (`tools/sound_designs.gd`), cooked the same way. `SoundBank` falls back to rendering `layers`
    with `Synth` at startup for a sound without clips. Loops must be imported uncompressed (`cook_sounds` writes that into the
    `.import`): Godot's QOA plays a wrong sample at the loop point; `SoundBank._set_looping` also pads the end.
    Recipe words worth knowing: `variants` (a climbing sound with several versions of each note, `SoundDef.variants`),
    `stereo` + `pan` (a wave crossing from ear to ear), `half_rate`, `wub` layers (the Plasma bass: one low note, never a tune), `bend` (slide up into the note), `own` (the note a
    recording sings, when the tuner would guess wrong).
  - **The satisfying part** (`SoundDirector`; numbers in `AudioDef` "Game sounds" / "Buying things"): `TrashType.sound` names a
    material with three sounds: `grab_<m>`, `drop_<m>` (Juice, into the hopper), `crush_<m>`. A grab = a `plip` (a finger popped out of a
    cheek, 9 notes in 6 versions, only real mouths) climbing G major pentatonic per combo + the material; a net plays a run of pops (`grab_run_gap`), bare hands pop when the fingers
    touch it (`DeckhandHands.touched`). The Recycler = `crush_<m>` + this model's bite (`BITES`), its hum dips
    (`hum_bite_pitch`), then `coin` climbs while money keeps coming (`coin_streak_time`; lumps ding at most every
    `coin_lump_gap`); the Black Hole pays softly (`quiet_coin_db`, `void_pay` instead of `coin_pour`). Buying = `upgrade_hit`
    + `chime` bells up a G chord, starting higher near the last level; only big buys and MAXED get the cash register.
  - **`AudioBus`** (autoload): buses Master (muffle low-pass for overboard + hard limiter) /
    Music (low-pass for menus + light reverb) / SFX / Ambient. `play(id, semitones, db)`, `play_step(id, step)` (a climbing sound's note), `play_soon(delay, id...)` = one
    `AudioStreamPolyphonic` player with a voice cap per sound (oldest stolen) and `min_gap`;
    A light compressor sits on SFX. `play_at(id, pos)` = pool of `AudioStreamPlayer3D` under a PAUSABLE node; `make_loop` /
    `set_loop` / `free_loop` = faded loop handles. Mixer and ambience numbers: `data/audio/audio.tres`
    (`AudioDef`). `played` counts every sound (DevCapture prints it at the end of a run).
  - **`SoundDirector`** (World child) turns EventBus signals and gear state into sounds and loops
    (hums per Recycler model, vacuum, drones, booms, plough, conveyor, cranes, combo plip climbing
    `plip_steps`, critter calls near real animals, creaks, slaps, knocks). Systems that already use
    autoloads play their own (Juice, DeckWalker, DepthCharges, CleanerDrones, Sonar, BigTools,
    ButtonSquash for every button).
  - **The sea** (`SeaSounds`, run by `MusicDirector`): recorded calm waves. One `sea_wave` (10 stereo takes) every few
    seconds with a lull after each set, a very soft `sea_bed`, `sea_wash` along the hull with speed, `sea_wind` in gusts.
    `SoundDef.ambient` sounds have their own polyphonic player on the Ambient bus: a polyphonic player's voices all come out
    on **its** bus, whatever bus you pass to `play_stream`. The user wants it calm: never steady noise.
  - **Music** is a live stream: `LiveStream` = an `AudioStreamGenerator` fed by a worker
    thread in 512-frame chunks from a pure engine (`MusicEngine`; main-thread
    controls go through a Mutex, never allocate in `fill`). `MusicDirector` (World child) sets the
    mix each frame. `ShantyComposer` (pure) writes 8-bar sections (A ends home,
    B on V; a new B every cycle). **The song book**: `MusicDef.songs` = 12 `ShantyDef`s (title, seed, tempo, 6/8 or 4/4,
    key, minor, night): tune 0 is the theme (seed 1717, the user likes it: keep it sample-identical), 8 by day, 4 calm
    ones after dark (soft harp, no stomping). After `rounds` times A A B A: a last chord, `song_gap` seconds of only waves,
    then one not played lately. Keys stay G, D or C (or their minors), so the pops and coins never clash. Numbers in
    `data/audio/music.tres`. The band: squeezebox + bass always, melody at 25%, drums at 50%, fiddle at
    75% (`join_percent`); quieter and muffled in menus, ducked under shows, swells at 100%, and the
    win dance switches to a 4/4 tune at `dance_bpm`, locked to the animals' beat. Fanfare / win
    jingle are sound effects. F1 shows the bank time, the tune's name and the music thread's load; F3 has "Next tune".
- **Streamer integration** (Phase 8; numbers in `data/stream_events.tres` = `StreamDef` with ten
  `StreamEventDef`s; everything in `scripts/stream/`):
  - **Events** are plain dictionaries `{source, user, kind "help"|"sabotage", amount, raw_type, message}`
    plus an optional `shown` ("sent $5.00", "sent 3 Rose"); `source` is the viewer's **platform**
    (`twitch`, `tiktok`, `youtube`, `kick`, `facebook`, `sim`...; `ChatRules.make_event`).
    Sources (any number at once, plus the simulator): `SimulatorAdapter` (F2 `StreamPanel`, Chaos Mode,
    always on; `pretend` = a platform or `MIXED`), `TwitchAdapter` (anonymous `justinfan` IRC over
    WebSocket: bits, subs, gift bombs counted once), and `WebSocketAdapter` with a `Format`: TIKTOK (a
    local TikTok LIVE bridge such as TikFinity, `ws://127.0.0.1:21213/`; `{event,data}` or bare; a gift
    streak counts when it ends), SOCIAL_STREAM (Social Stream Ninja's relay
    `StreamDef.social_stream_url` % session ID, an internet server: YouTube / Kick / Facebook / Twitch /
    TikTok in one, `type` = platform, `donoValue` in USD; its pill never shows the address), STREAMER_BOT
    (local `ws://127.0.0.1:8080/`, sends `ChatRules.streamerbot_subscribe()` first; YouTube + Kick),
    SIMPLE / CUSTOM (`ChatRules.JsonMap` field paths, `platform_field` or a fixed platform). Readers:
    `ChatRules.from_tiktok / from_social_stream / from_streamerbot / from_json`; cooldowns and gift-bomb
    skips are keyed `platform:user`; `sabotage_gifts` / `help_gifts` pick a side by gift name. `amount` is in
    the platform's own currency (cents where viewers pay real money). All share `StreamAdapter` (`platform`, status pill text, reconnect with doubling
    backoff, `lost_connection` -> toast). Pure parts the tests use directly: `ChatText` (name safety,
    `strip_tags`, `first_number`), `TwitchIrc`, `ChatRules`, `StreamQueue`, `StreamStats`, `DumpPlanner`.
    `LocalChatServer` (`scripts/dev/`, pure) is a fake bridge on 127.0.0.1 for tests and `--fake-chats`:
    never test against a real channel or relay without asking the user.
  - **Event prices** (user request, 2026-12-22): `ChatPrices` (pure; one shared by `StreamManager.rules`, `queue` and
    the simulator) = the game's prices (`StreamEventDef.min_amount`, `StreamDef.sub_amount`) plus the streamer's changes
    per platform (`Settings.event_prices`, only changed prices are saved). `pick()`: a gift buys the priciest event it can
    pay for, under the cheapest = nothing (`StreamQueue.push` returns false, `StreamManager.too_small`). Merged events
    keep `paid` per platform and add up shares of a price; free commands pay nothing. `PriceMenu` (Main child, group
    `price_menu`) pops up the first time a chat is switched on (`Settings.prices_shown`), or from Settings > Stream / F2.
    The old "Gift coins x" setting becomes matching prices once (`Settings._upgrade_gift_scale`).
    `tests/test_event_prices.gd`; capture: `--prices=twitch,youtube [--first-time]`.
  - **Platforms**: `StreamDef` `platform_ids` / `platform_names` / `platform_tags` / `platform_colors` /
    `platform_currencies` (`platform_name/tag/color(id)`, `currency(id)`, `amount_text(id, n)`; unknown ids get a capitalised name and `platform_other_color`).
    Alert cards show the full name in a coloured tag, leaderboard rows the short tag; `StreamQueue`
    merges keep `[name, amount, platform]` per viewer ("N viewers on M platforms!"), `StreamStats` keys
    boards by `platform\tname` and counts `by_platform` (F1).
  - **`StreamManager`** (World child, process ALWAYS, group `stream_manager`): keeps `sources` (one
    adapter per chat switched on; `_sync_sources` rebuilds only the chats whose settings changed, so
    typing in one box doesn't drop the others), cleans names and `shown`, queues
    (`StreamQueue`: tier from amount, up to `max_running` at once, floods over `merge_at` melt into one
    stronger event keeping each viewer's share, `sabotage_per_minute` cap), starts events only while
    PLAYING/SHOP and not `Settings.chat_paused`, recharges the **Chat Shield** (blocks a sabotage with a
    bubble), credits `StreamStats` (tug-of-war, leaderboards). It sets `GameState.features[&"streamer"]`
    (Streamer Mode or a live chat), which opens the Sea Chart's Streamer branch.
  - Free commands: up to `max_running` per `command_window` across all chats, plus per-viewer
    cooldowns. `--chat-trio` sends the F2 Trio (two whales and a Trashnado). Repeated acts use
    separate prop copies. Dump checks include planned and falling pieces from other acts.
    `tests/test_chat_overlap.gd` checks simultaneous starts, viewer credits, planning and the shield.
  - **`ChatEvents`** (World child, PAUSABLE) runs the ten acts (`scripts/stream/acts/Act*.gd`, base
    `ChatAct`; models in `StreamModels`, `tornado.gdshader`, `chat_shield.gdshader`). Help acts take
    trash with `take_circle` / `take_cells` under the late-game `pieces_per_frame` budget and pay
    `help_payout` (x0.5) through `BigTools.haul(..., pay_share)`. Sabotage acts **plan** first
    (`plan_dump` -> `DumpPlanner.Job` on a worker thread checks every candidate spot; it keeps
    `min_escape_area` cells of open water reachable from the boat, else trims the dump to cells the boat
    can't reach), then `land` the pieces (`TrashField.add_piece`, `dump_per_frame`), never within
    `keep_out()` (= `safe_radius` + hull half width) of the hull. % cleaned goes backwards (HUD flashes
    red). After each dump a rescue check runs; if you're boxed in anyway the sea parts around you.
    Backup spots are the first plan slid away (`_shifted`), not rebuilt; `dump_path` scans each stretch's
    box once with a byte map (`_seen_mark`). Dumped pieces follow the sea's own mix
    (`TrashType.rarity_weight`, `ChatAct.trash_type`): an even mix of fridges and carts doubled the GPU
    load. Every act's shape is built at load (`_prebuild_props` -> `_mesh_cache`, ~60 ms, F1), so the first
    cargo ship or tornado doesn't freeze the game for ~0.2 s; models join the world on first use, and the
    gulls and whale borrow `Wildlife.shared_shape` (a second copy of those two shapes cost ~0.25 ms a
    frame of GPU time even unused, cause unknown).
  - **HUD** (`StreamHud`, Phase 8 part of the HUD): tug-of-war under the % plaque (`HUD.add_top_center`),
    one status pill per chat (`status_adapters()`, cut to `PILL_CHARS`) + shield badge + leaderboard
    (platform tag, name shortened, pieces never cut) under the minimap, alert cards (`HUD.add_layer`,
    platform tag over the name) slide in
    from the right under the leaderboard (from the left when a webcam is on the right). Colours from
    `StreamDef` (colorblind pair with `Settings.colorblind_palette`), plus a "+" / "!" badge.
  - **Streamer Mode** (`Settings` stream section, Settings > Stream page): `HUD.apply_streamer_layout`
    scales the HUD CanvasLayer (`streamer_hud_scale`) and shifts the webcam corner's holder down by the
    cam height; F1 and F3 are hidden; `capture_size` makes a borderless window of that exact size.
    The Stream page has one switch per chat (Twitch, TikTok LIVE, Social Stream Ninja, Streamer.bot,
    another bridge) with plain-English setup steps; the session ID box is `secret`. Old saves'
    single `chat_source` moves to the matching switch once (`Settings._upgrade_chat_source`).
- **Phase 9** (Ship It):
  - **Game flow**: `Main` = BOOT (splash, first start only) -> `SpeedTest` (first launch only) -> TITLE
    (`TitleScreen` over `World.show_title_view`: orbiting camera, no HUD) -> play. The `Curtain` tide wipe covers
    scene changes. Continue resumes a voyage; New Game starts from scratch. New Ocean+ is a separate action
    after a clear and carries progress forward. Dev runs (`--capture`, `--bench`) skip title, speed test and saving.
  - **Saves**: Phase 8.5's `scripts/resources/VoyageSave.gd` is the native format (`user://savegame.dat`,
    `savegame.bak1` through `.bak3`). `SaveSystem` takes a snapshot on the main thread; a worker packs the
    grid masks as runs, saves the type overrides, compresses with ZSTD and checks the SHA-256 digest before
    rotating the backups and renaming the temporary file. Save every 30 s (`data/save.tres`), at milestones,
    on focus loss and on quit. `SaveCodec` reads upstream Phase 9 (`TTIDE`) files for import, not normal writes.
    Restore progress before building the boat, then the seeded field before rendering, then cargo (including
    catches in flight). Validate before applying; fall back to the newest good backup and protect unreadable or
    newer saves. Add new progress to both snapshot and restore, with defaults for existing voyages.
  - **Night Shift**: `OfflineIncome` (`data/offline_income.tres`) estimates automatic intake from equipment,
    trash remaining and Recycler capacity, not recent earnings. Pay 50% for at most two hours, once per return,
    with `OfflineSummary` on the HUD. Coins only: don't advance the grid, queue, milestones or combo.
  - **New Ocean+**: `GameState.ocean_multiplier()` and `ocean_balance()` use `data/ocean_progression.tres`
    (`OceanProgressionDef`). Keep boat, upgrades, tools, skills, coins, Eco Points and lifetime totals. Change the
    seed, reset the ocean milestones and grow each side by 32 cells up to 512 at the original trash density.
    Add 25% of base coin value per clear (1x, 1.25x, 1.5x...), even after the map stops growing.
  - **Expanded Sea Chart**: `SkillTreeDef.nodes` combines the original 35 stops in `data/skill_tree.tres`
    with 12 outer stops in `data/skill_tree_outer.tres` at runtime. The Inspector edits the sheets separately.
  - **Chat**: F2 (`StreamPanel`) lists all ten commands and runs the simulator and Chaos Mode. It shares
    `Settings.free_chat_commands` with Settings > Stream (off by default). The switch gates free commands,
    not paid events or simulated ones. The Twitch counter includes ordinary messages.
  - **Ending**: last milestone -> `WinSequence.start()` (state WIN_SEQUENCE: no controls, HUD hidden; dance, golden hour via
    `DayCycle.show_time`, `Fireworks`) -> `WinScreen` (POST_GAME: stats, chat boards, Roll the credits / Keep sailing /
    New Ocean+). `GameState.won` marks it seen; loading a 100% save that never saw it plays it. Numbers in
    `data/ending.tres` (`EndingDef`). Fireworks move entirely in `firework.gdshader` (`FireworkShapes` = pure shapes).
  - **Credits**: `data/credits.tres` (`CreditsDef` + `CreditsSection`): every job goes to everybody in `people`, order
    mixed by `names_for(i)`. `CreditsScreen` draws a long page into a SubViewport; `credits_crawl.gdshader` tilts it over
    `credits_sky.gdshader`. Opens from the stats screen, the title and the pause menu (group `credits`).
  - **Keys**: `InputDefaults` (defaults, `REBINDABLE`, `apply(binds)`, `rebind` swaps with the owner, controller
    layout). `Settings.key_binds` stores only changed keys. **Texts must never name a key directly**: use
    `InputDefaults.words("Press {key:open_shop}")` and refresh on `EventBus.controls_changed`. `GamepadInput` (Main
    child): look, triggers, tool stepping, and a stick-driven mouse pointer in every menu.
  - `StoryDialog.ask()` = yes/no box, `Toasts` shows `EventBus.toast_requested`, `SpeedTest` also has the "running slow?" watchdog
    (`data/speed_test.tres`).
  - **Release**: `export_presets.cfg` (Windows, Linux, macOS; one file each), `tools/build_release.ps1`,
    `tools/make_icon.gd` (icon.svg -> icon.ico), `tools/make_licenses.gd` (LICENSES.txt). New version: `config/version` in
    project.godot plus the version fields in `export_presets.cfg`. F3 cheats need `-- --debug` in release builds.
- **Phase 10** (endgame):
  - `GameState.simulation_running()` allows PLAYING and SHOP. Keep player input behind `is_playing()`.
    The shop shares HUD `LiveRates`. Autopilot stays engaged; manual steering coasts. Milestone shows
    and the ending wait for PLAYING. The real pause menu still stops work.
  - `Recycler._kick` shares one animation bounce across simultaneous drops. Only springs substep,
    never cargo or payments. `tests/test_recycler_stability.gd` exercises all five models.
  - `ShipModels.crew_boat` builds the tier 9 Harbor Sentinel and tier 10 Horizon data. `DeckCrew`
    takes turns searching from the rails (`CrewCast`, `data/crew.tres`), yields to the captain's
    hover and pending catches, and pays actual removals through the bulk lane without using combo.
    `CrewRoster` and Night Shift share `CrewDef`. Hires cannot exceed `BoatDef.crew_stations`.
  - `GearEvolution.active` derives four bonuses from maxed upgrades, not separate save flags.
    Numbers in `data/evolutions.tres`. `CaptainMastery` (`data/mastery.tres`) multiplies Sea Chart
    bonuses after `SkillTree.collect_mods`. Voyage v3 saves ranks; older voyages default to none.
  - Captures: `--mastery --skills=all --eco=98`, `--chat-panel --queue-demo --sim-platform=mixed`,
    `--buy=grabber_stick,scoop_net,magnet_pulse,vacuum_hose,horizon,hire_crew:4 --crew-photos`
    (or `--shop-tab=5` instead of `--crew-photos`). F1 shows hires, catches, evolutions and ranks.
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
  `@warning_ignore_start` must come after the class doc comment; a shader that writes
  `POSITION` must write it on every path (write it unconditionally); dev autoplay must wait
  in real seconds, not frames (the game runs at 144+ fps); `Vector2/3` parameters are
  copies (no out-params); a parameter named `scale` shadows a CanvasLayer/Node3D property;
  `CleanupTool.targets()` never returns more than `max_pieces()` (a continuous tool must
  override it, or it is throttled to the frame rate);
  in a `s|...|` perl edit, `\|` is regex alternation, not a literal bar (use `s{}{}`);
  perl `s{}{}` needs balanced braces (for code with braces use an `index`/`substr` swap),
  and never pass `"$1..."` through a helper sub (it interpolates at call time and eats
  lines); in a `.tres` a property written before `script = ExtResource(...)` is silently
  dropped on load; GLSL functions must be defined before use; a node with process mode
  INHERIT under World (ALWAYS) keeps running while paused (set PAUSABLE); `_input` runs
  before the GUI, so gate mouse capture on `GameState.is_playing()`; setting `position` on a
  Control inside a container before layout bakes in wrong anchors (use `offset_top` /
  `offset_bottom`); colors written as plain `vec3` in a shader are linear (not `source_color`),
  so they look washed out unless you write darker, linear values; a typed `Array[float]`
  can't take a ternary of array literals (untyped `Array` at runtime: use `.assign()`); in
  perl double-quoted replacement strings write `@` as `\@` and `"` as `\"`, and a failed edit exits
  non-zero, so anything chained after it with `&&` is silently skipped; tests must not name a
  class whose script uses an autoload (e.g. `DayCycle.NOON`), put such constants in a pure class
  (`DayMath.NOON`); list resource folders with `ResourceLoader.list_directory` (exported games
  store files renamed, so `DirAccess` misses them); a settings key saved as a StringName
  (`&"potato"`) doesn't load into a String-typed check and vice versa; a `const` Transform3D can't call `Basis.from_scale` (use `Basis(x, y, z)`); a child class can't redeclare a parent's variable (`_wait`); local names `show`, `ready`, `round`, `color` shadow Node3D / Node / built-ins / base-class members; `JSON.parse_string` prints an engine error on bad input (use `JSON.new().parse()` for text from outside); a multi-line lambda as a call argument followed by more arguments doesn't parse (assign it to a var first); a local named `script` shadows `Object.script`; a `clip_text` Label in an HBox has no minimum width and collapses to nothing (give it `custom_minimum_size` or cut the text yourself); a `return [x]` into a typed `Array[T]` return needs a typed local first.

## Phase status
- [x] Phase 0: Project & Toon Foundation
- [x] Phase 1: Trash Field & Core Loop
- [x] Phase 1.5: First-Person (user-approved addition)
- [x] Phase 2: Sailing
- [x] Phase 3: Economy, Shop & Tools
- [x] Phase 4: Skill Tree & Milestones
- [x] Phase 5: Late-Game Power Fantasy
- [x] Phase 5.5: Revisions (user-approved: walking, Autopilot, ploughing, depth charges,
      extra cranes, modern ships + tiers 7-8, level caps, calmer text, win dance)
- [x] Phase 6: Full Art & Juice Pass
- [x] Phase 6.5: Revisions (user-approved: remodelled sea animals, much stronger tools,
      telescoping crane arm, coins pop at the Recycler, calmer late-game text)
- [x] Phase 7: Audio (synthesized sound effects, adaptive sea-shanty band, live sea and wind)
- [x] Phase 8: Streamer Integration (simulator, Twitch, TikTok LIVE, YouTube / Kick / Facebook via
      Social Stream Ninja or Streamer.bot, all at once with platform tags; 10 chat events,
      never-trapped dumps, alerts, tug-of-war, leaderboards, Chat Shield, Streamer Mode)
- [x] Phase 9: Ship It (title, ending with fireworks and stats, scrolling credits, key rebinding, controller,
      speed test, faster Recycler, icon, export presets, README). Keeps Phase 8.5 voyages, backups, Night Shift,
      expanded Sea Chart and repeatable New Ocean+; imports Phase 9 saves. Building the .exe requires the
      export templates (ask the user before downloading: 1.35 GB).
- [x] Phase 10: Live shop, stable Recycler, Captain's Mastery, gear evolutions, two crew ships,
      hired deckhands, shared chat queue readout and voyage v3.
- [x] Phase 12: Real sounds (user request: satisfying pick-ups, grinder and upgrades from CC0 recordings)

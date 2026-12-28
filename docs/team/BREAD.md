# Bread's list

You've got technical testing, gameplay flow, **New Ocean+**, performance and graphics presets.
Write your answers right
in this file, and tick things off in [CHECKLIST.md](CHECKLIST.md).

**Paste this to your Claude to start:**

> Get the latest Trash Tide from GitHub. Read CLAUDE.md, docs/team/README.md and
> docs/team/BREAD.md. I'm Bread. Start me on section 1 and go one step at a time. Make a branch
> named bread/something for any changes.

## 1. Technical testing, performance and graphics presets

For comparison, YanisYoplin's PC (RTX 5070 Ti, High) measured 192 fps at the start and
215 fps with a full late-game ship.

- Press **F1** at the start and again late in the game. Write down both.
- Try all five **graphics presets** (Potato, Low, Medium, High, Ultra). Does each one look right, and how
  fast is it? Does the speed test on the first start pick a sensible one for your computer?
- Write down every **stutter** and what was happening when it hit.
- Play 20 minutes with a **controller**, menus included.
- Try the **Linux or Mac** version if you can. As far as we know, nobody has run them yet.
- Quit in the middle of things (shop open, hands full, during a milestone). Does Continue bring
  it all back?
- Watch the 100% dance on the **Ocean Ark**. The ship may tip over too far. Seen once, never confirmed.

### Graphics results — Windows, Ryzen 7 5700X3D / RTX 3080

Godot 4.8 Forward+, 1600×900, uncapped. **F1 average / 1% low in fps** from up to 1,024 recent
frames. Each view ran for 8 seconds after warm-up. Compared a fresh Dinghy with a sailing Ocean Ark
equipped with cranes, drones, booms, depth charges and Black Hole Recycler. This tests late-game
gear in dense trash, not a nearly empty ocean.

| Preset | Start | Ocean Ark | What stood out in the screenshots |
|---|---:|---:|---|
| Potato | 849.2 / 619.2 | 346.7 / 261.7 | **Nearby pieces invisible at spawn.** Starting FPS isn't a fair comparison. |
| Low | 692.8 / 483.8 | 307.7 / 208.8 | Pieces visible at spawn. Only the flat pattern visible beyond the Ark in this shot. |
| Medium | 427.1 / 329.4 | 316.1 / 202.6 | Individual pieces visible around the Ark. No obvious defects. |
| High | 215.7 / 183.5 | 177.6 / 85.9 | The Ark reached the 1% celebration during this sample. No obvious defects. |
| Ultra | 109.4 / 92.9 | 104.6 / 71.9 | Most distant detail. No obvious defects, but below 144 fps. |

**Potato: reproducible starting visibility bug.** Start a fresh ocean on Potato and look beside
the Dinghy. Only the flat distant pattern shows where the game asks you to grab pieces. F1 reports
`near 0 m` and one chunk. The four chunks touching the start contain 8,070 pieces, more than the
5,000 budget. `TrashRenderer._update_near_field` ends the draw distance at the first chunk it
can't fit, which is still 0 m away. A separate capture with only `--tweak=trash_instance_budget:10000`
restored the pieces. Six-second benchmarks averaged 742 fps stock vs. 722 with the change on this PC.
This was a temporary test, not a change to the preset. Check weaker hardware and other spawn layouts
before adopting a higher budget.

**Frame spikes:** One frame over 33.3 ms across the ten timed views: 157.3 ms at 0.16 s into
Potato's stationary start sample. Cause unknown. No such spikes during the Ark runs.

**First launch:** The speed test picked **High** (217 fps vs. Ultra's 98), a sensible choice
for 144 fps on average, not a guarantee. Separate 15-second High benchmarks measured 227.7 / 202.6
at the start and 202.9 / 159.4 on the Ark (GPU 4.02 / 4.48 ms). Medium had more headroom in the F1 test.

- **Continue:** fresh launch, title and backup recovery passed. In a local test, three simulated
  window closes kept the purchase and balance with the shop open, put the
  held duck on deck once, and kept the first milestone and Eco Points without replaying the banner.
- **Ark:** reviewed the automated 100% dance captures. No tip-over reproduced. A separate run
  measured 1,071 physics ticks: maximum tilt from vertical 3.35°, roll 2.40°, pitch 2.35°.
  One early frame was obscured, so check the camera transition if it happens in normal play.
- **Controller:** simulated look, trigger press/release, shop and back passed. This doesn't measure
  aiming comfort or count toward the 20 minutes. Only Windows was available here.

### Bread's controller playtest — PS5 DualSense Edge, Windows

**Time played:** About 20 minutes from a fresh start, including menus, then another 5 minutes
using the 1 million coin cheat to buy as many upgrades as I could.

**Performance:** Both stretches played smoothly. I noticed no stutters in either one.

**Title screen:** I had to switch to keyboard and mouse to select **Set Sail!** on a fresh
start. I couldn't start the voyage with the controller alone.

**Verdict: passable.** I could play and had a good time. The menus felt like moving a mouse
with a stick, though. I went back into Settings a couple of times just to find the buttons for
the Shop and Sea Chart (skill tree). I also couldn't remember how to switch to third person.

**Requests for Jaishun and Yanis:**

- Highlight **Set Sail!** on a fresh start (or **Continue** with a save) when using a
  controller. Let me press **✕** on the DualSense to start without moving a cursor.
- Show the current Shop, Sea Chart and camera view shortcuts during play, for both keyboard
  and controller. Update them when the player switches devices or changes a binding.
- Let the D-pad or stick move a visible highlight between menu items so I can select an item
  without aiming a cursor at it.
- Keep the cursor as an option, with its own speed slider separate from camera sensitivity.
- Let me rebind controller buttons, just as I can rebind keyboard controls.
- Show button symbols that match the controller in the hints. On my pad, the default Shop
  prompt should show **△** rather than **Y**.

**Review:** [Bread’s answers](reviews/bread.txt) include 35 of 48 ratings and all four written
answers. The other 13 ratings are blank, not negative scores. To compare, paste the text into
**Compare everyone** in [the review](review.html) after completing your own review.

### Controller follow-up — Windows, simulated inputs

The title fix was only the start. In this build, follow the gold outline in Settings and
the Shop, or the teal ring on the Sea Chart. It shows what the next press will do. The
on-deck shortcuts update when the input device or binding changes. Menu controls stay
fixed so swapping gameplay buttons can't take away Back. No voyage format or price changes.

Godot exercised both input modes at 100% and 150% UI scale, including a funded purchase,
hotbar slots, crew assignments, switching devices without buying, and cancelling a reset.
The chart test reached every stop by direction alone. Starting values for holding a direction:
0.38 s before the first repeat and 0.13 s after that, in `data/feel.tres`.

**Still needs a physical DualSense Edge pass:**

1. Start or Continue with ✕. Without looking in Settings, find Shop, Sea Chart and camera.
2. In Shop, tap once per card, then hold to cross a row. Try to land on a chosen item
   ten times. If taps double-step, lengthen the initial delay. If holds overshoot more
   than once, slow the repeats. Confirm once and check the sound, price and slot highlight.
3. In the Shop, switch to the cursor with R3. Point at an upgrade and tap □ to cycle
   x1, x10 and MAX. Check that only ✕ spends coins. Try △ for Hide finished and L1/R1
   for tabs without leaving cursor mode. Switch back with R3 and try a chart stop and Mastery.
4. In Controls, check Auto shows the right symbols. Try changing cursor speed without
   changing look speed. Swap Shop and camera, quit, Continue and check both prompts.
   Reset controller buttons and check the keyboard layout stays yours.

## 2. Making the game flow better

A robot player finished the first ocean in 3 hours 43 minutes. It isn't a real person, but it
shows where the game might drag:

| Time | What happens |
|---|---|
| 0:22 to 0:37 | 15 minutes with nothing new between the Autopilot and the Fishing Skiff |
| 1:20 | The ocean is only 5% clean after an hour and twenty minutes |
| **2:01 to 2:52** | **51 minutes with no new boat, tool or machine, only more levels** |
| 2:59 to 3:43 | The whole second half of the ocean goes in 43 minutes |

**Local simulation, not Bread's playtime:** Dinghy at 22 min (0.23%), Barge at 80 min (5.05%),
Clipper at 122 min (24.36%), Mothership at 180 min (51.11%), Tidebreaker at 219 min (99.61%),
Ark at 100% (3:42:45). All six checkpoints loaded with a clear hull and the right tool, then
saved again. Starting Ocean 2 from the finish kept the Ark, with 1,173,611 pieces at 1.25× pay.

Play through those stretches (F3 can skip ahead), then write **at least five ideas for Jaishun**.
Small ones count.

**Draft ideas for discussion, not yet sent.** The first is my requested change. The other four
are possible solutions to the problems I reported, not agreed changes.

| # | Where it drags | Your idea | Small, medium or big job? |
|---|---|---|---|
| 1 | Aiming at the Recycler for every load feels like a chore. | Let the deposit button work when I'm close to the Recycler, without precise aiming. | Medium |
| 2 | Saving up for the magnet feels slow. | Compare a slightly lower price with the current one in a pacing test. | Small |
| 3 | The combo number goes up, but the benefit isn't clear. | Show what the multiplier adds to the payout. | Small |
| 4 | One piece can stop the boat even with Trash Seeker. | Have the pilot steer around a lone blocker if there's room. | Medium |
| 5 | Hunting down the last few pieces drags. | Let Sonar point to the nearest remaining piece as well as marking it on the map. | Medium |

- Send these to Jaishun. He answers in his own file.

### Tide Turners playtest — combined branch

- **Keyboard and mouse:** `godot --path . -- --playtest` goes straight to the dinghy without saving or starting live chat. Click once, turn with the mouse, press F to walk, then W. Press F again near the tiller to steer. Try closing F2 and F3 in either order, opening the shop, and switching away and back. Mouse look should return after menus. After switching windows, click once to recover it without grabbing. Automated benchmark and screenshot windows aren't playable.
- **Quieter deck:** compare Game > Pop-up text on All, Big moments only and Off. The first click, grab and unload tips should take turns. Check that coins still arrive, a failed grab still explains why, and a milestone doesn't cover gift alerts or results.

The five ideas above are now playable. These are starting values, not final balance decisions.

- **First load:** grab a piece, turn your back to the Recycler and right-click nearby. The piece should leave your hands once without crossing the camera. Try E and the left trigger too. Behind the boat, right-drag should turn the camera without unloading, even if you drag back to where you started. Starting value: 5 pixels of click tolerance. Try ten clicks and ten turns. If a turn unloads, lower the threshold; if ordinary clicks turn instead, raise it. Step away and try again: the prompt should explain how to get closer, not ask you to aim. Check that a normal grab still works beside the machine.
- **Ship upgrade:** compare free hold space and the view from the tiller before and after buying a boat. Walk around the hopper on a small deck. Try a combo and watch for the extra gold when the Recycler pays, not when you grab.
- **Last pieces:** use Trash Seeker with a lone piece between the boat and a patch. It should go around when there's room and come back for the last piece. At 98% clean, ping Sonar. Let a drone take its target and check that the gold arrow finds another one.
- **Observer test:** leave free commands off, choose TikTok in the simulator and send a gift. Then turn on Team Tides in Settings → Stream with balloon drops off. Check that the launch screen has no team counters. Try gifts on both sides, likes and follows without typing in chat. Only the bonus events should surface, not progress toward them. Try a small gift during shopping and check that its thank-you waits for the deck. Can a spectator name the gift sender, what happened and how many pieces actually landed? If three cards feel rushed, increase the gap first. If the player can't keep up, lower Sabotage difficulty without weakening Help.

**Robot results, not a human playthrough:** Ocean 1 took 3:46:50 against four hours. Magnet Pulse arrived at 72:13. First sail (12:01 vs 10:00) and Whirlpool (3:03:46 vs 2:30:00) still ran late. Check whether the Barge purchase, rather than the price of the magnet itself, is the main wait. On the same six-second Horizon sweep, crew alone collected 179 pieces, the hose alone 461 and both together 640. Repeat with different gear before treating that as a general balance result.

## 3. New Ocean+ (you own this)

**What would bring me back for Ocean 3:** More upgrades to work toward. My favourite moment
on my first playthrough was unlocking all the tools, automation and skill trees, even before
upgrading the gear. I wanted to start Ocean 2, but the list of things left to buy was already short.

**What happens today when you start another ocean:**

- You keep everything: boat, tools, upgrades, skills, coins.
- Trash pays 25% more each time (1x, 1.25x, 1.5x...).
- The sea grows: 1 million pieces, then 1.17, 1.36, 1.56 and 1.78 million. It stops growing at ocean 5.
- The same milestones, animals, sky and trash come back in a new layout.

**The problem:** the only reward is more coins, and coins run out of uses. After its first ocean
the robot still had the Black Hole Recycler, two crew ships and four deckhands left to buy, so ocean 2
has goals. After that there's almost nothing left to want.

**The question to answer: why would somebody start ocean 3?** Three directions to start from. Mix
them, or throw them out:

1. **Every ocean is a different place.** Icy, tropical, foggy, night-time, each with its own trash,
   animals, light and music. (YanisYoplin makes the sounds and music for it.)
2. **Every ocean has a twist you choose.** Double trash but double pay. No autopilot. Storms. Chat
   sabotage costs half.
3. **Every ocean unlocks something you can't buy.** A new tool, a boat colour, a piece of a story, an
   animal that follows you.

- Start a New Ocean+ yourself and write down the minute you got bored, if you did.
- Fill in the pitch below, one page at most, and send it to Jaishun and YanisYoplin.
- Once all three say yes, build the **smallest version** first: one new ocean, not five.

**Earlier pitch: save for a different way to clean each ocean**

- **Ocean 2:** Decide between a stronger vacuum, bigger drone loads and a wider whirlpool. Try a manual tool first, then pair it with an automatic one. Which feels better on a crowded stretch?
- **Ocean 3:** Save for faster deckhands, wider charge blasts or a bigger laser. The first Solar Lens costs 12 million. A player who enjoys aiming can race the crew to the next patch rather than wait for them to finish it.
- **Ocean 5:** Keep improving the same kit through Mastery and try to beat a previous cleanup time. There's no Ocean 5 exclusive in this test. Check whether the new shopping list lasts that long before adding more levels.
- **Sea Chart:** In Ocean 1, follow Long Arms → Wide Sweep → Magnetic Mesh (needs the Scoop Net) → Deep Pockets → Seine Stitch → Full Draw. The whole route costs 41 Eco Points. Check that the chart explains the next purchase without asking you to finish an ocean. Only the shop refits wait for later oceans.
- **Carry over:** Keep the ship, purchases, unspent money and chart. A new layout and fresh milestones still start each ocean. Chat challenges are optional and don't gate solo upgrades.
- **First comparison:** Continue a finished voyage, start Ocean 2 and test the pump and drone refits separately, then together. Log cost, pieces/s, and how long until the next thing worth buying. Repeat in Ocean 3 with crew and laser. A human playtest is still needed.

**Don't break these:** voyages people already have must still load, the boat must never get trapped, and
the plain New Ocean+ must stay for anyone who just wants to relax.

### Coin sinks — review build, not approved balance

**Try the kit:** With Godot 4.8, run `godot --path . -- --ocean-test`. This is an unsaved
Ocean 5 Clipper with 1.5B coins, its ordinary deck gear and one level of Echo. No live chat.
Buy one thing at a time in **Shop → Ocean+**. Restart the shortcut to try a different charter.
Use **F3 → Leave 2% (Sonar)** to skip to the last pieces. Turn off Streamer Mode if F3 is hidden.

**Starting prices.** These totals cover only new permanent purchases, not the six earlier
Ocean+ refits, the prerequisite gear or any rentals. The 13 cards together add 50 levels
(including the two one-time tools) costing about **811.5M** at normal pace.

| First available | First level per card | All new permanent levels in that row |
|---|---|---:|
| 1, 90% clean | Echo Salvage 200K (Automation, Clipper or larger) | 1.99M |
| 2 | Channel Cutter 3.5M, Wide Passage 1.6M, Polar Coils 1.7M | 26.52M |
| 3 | Wake Net 7.5M, Outriggers 3.2M, Power Winches 3.9M | 78.18M |
| 4 | Double Boiler 10.5M, Barrel Lift 12M, Jet Rotors 14.5M | 280.29M |
| 5 | Deep Sounder 18M, Echo Array 22M, Wing Booms 24M | 424.50M |

From Ocean 4, choose **none or one** of Pump (hose), Fleet (drones) or Salvo (charges).
Each charter's three levels cost 12M, 16.2M and 21.87M times the ocean payout multiplier.
That means 21M to sign on Ocean 4, or **100.14M total** to max one on Ocean 5. Each extra
level adds half the previous bonus. No mid-ocean swap. Continue keeps it; starting the next
map removes only the charter. The next one is never automatic, even after Ocean 5.

**Human checks still needed:**

1. Aim from both cameras without instructions. Can you predict the wave's direction and sail
   a Clipper down the cleared strip? Compare aiming straight through the patch with cutting
   across the edge. If a full-width lane is hard to read, fix the markers before raising power.
2. Sail the same bank before and after buying the Wake Net, then try maxed booms. Compare
   pieces/s. If the nets never find extra pieces, move the strips farther out before raising the rate.
3. Try a ping with and without Echo. Can an observer tell which pieces were collected and which
   are just marked? If the end becomes waiting for pings, reduce the pull on dense patches.
4. On a normal voyage, log what you can afford at each start, including Night Shift. If no
   charter feels worth trying, lower the signing price. If you can max every new card immediately,
   raise the later levels first. If Sonar upgrades come too late to use, lower their early prices.
   Check cancellation and the one-ocean warning with a physical controller, too.

**Windows review measurements, not a human playthrough:** High, RTX 3080, Forward+, 10 s each.
Start: 169.0 fps average / 139.3 1% low / 5.092 ms GPU. Equipped Ocean 5 sailing:
152.7 / 75.6 / 5.524 ms. Average exceeded 144, but the sailing lows need attention.
A shared-patch test removed and paid 2,016 pieces once: Echo 500, nets 67, Cutter 1,449.
The Ocean 1 bot finished in **3:47:06** vs **3:46:50** before, earning 44.1M and finishing
with 403K. It bought three Echo levels but does not ping, so this checks the cost of the
new purchases, not how much faster a person can finish with Echo.

### Fleet Command — separate review after the coin sinks

**Starting values, not a playtime promise.** Six launches, 90 fitting levels and six sea-trial
specials cost **6,729,996,420 coins** at normal pace. The first price pass left the casual
model saving for the Mothership for two whole oceans. Lower launch prices let it buy
something in every ocean without removing the long-term targets. No time gates or upkeep.

`godot --headless --path . --script res://tools/fleet_pace.gd` estimates spending starting
in Ocean 5 with Horizon, max sorting, Black Hole, longer booms, Recycler chart, **zero**
coins and no ships. It spends on hulls first, then the cheapest available fitting. The
fleet competes for the same pieces without combo. No other purchases or offline income.

| Assumed flagship output | First three ships (minutes) | Last ship | All upgrades from Ocean 5 |
|---|---|---|---|
| 123 pieces/s, short streaks | 12 / 52 / 129 | Ocean 10 | Ocean 20, about 26 hours |
| 245 pieces/s, longer streaks | 3 / 14 / 36 | Ocean 10 | Ocean 15, about 12 hours |
| 500 pieces/s continuously at 4.5× | 2 / 6 / 15 | Ocean 10 | Ocean 13, about 6 hours |

**Windows check:** 1600×900, High, RTX 3080, ten seconds sailing in Ocean 10. Without
support ships: 142.5 FPS average / 107.5 low 1%. With six at base level: 128.3 / 85.5,
6.58 ms GPU and 474 draw calls. Another playtest was open on the same GPU, so retest
alone before release. The fleet run was below the 144 FPS target.
F1 shows how many ships are at sea and the fleet's actual catch this session.

In `tests/test_fleet_full.gd` the six fully upgraded ships on Auto collected 20,784
pieces in one simulated minute on Ocean 10. They also cleared a separate scatter of
1,000 single pieces (including all four corners) in 257.6 simulated seconds without
help. This checks that the fleet can finish the search, not how every map will play.

This is a spending model, **not additional hours of unique content**. It estimates travel
and assumes steady flagship output even at the last scraps. Someone with banked coins or
Mastery might skip most of the saving. All six launches still need the right oceans and
all six specials need actual work. Try the following before agreeing on the balance:

1. Open `godot --path . -- --fleet-test`. Without help, commission two ships, match each to
   the chart, then send one northwest and one southeast. Try the controller, too. If you
   can't tell where they went, improve course visibility before changing their speed.
2. Compare Auto to Stray patrol with 1,000 pieces left. Does the Skiff beat your own
   manual search? Try docking and recalling it. If travel dominates, raise scout speed;
   if both orders choose the same work on a mixed map, increase the priority of strays.
3. On a normal voyage, record the opening purse, F1 ocean averages, time between meaningful
   purchases and when the sea trials finish. If a player runs out of interesting choices for
   an hour, bring forward a launch or lower its cost rather than adding more levels.
4. Try to buy a special early. Try two rapid confirms, a tool on the same patch, pause,
   Continue and a new ocean. No duplicate catches, charges, lost ships or automatic renewal
   of the separate Fleet charter. Check on a spare save, not the unsaved review kit.

## 4. What I like and don't like

- Fill in [the review](review.html), send it to the chat and save it as `reviews/bread.txt`.
- Answer Jaishun's ideas here. For each one: love it, maybe or no, and **why**.

| Jaishun's idea | Love it / maybe / no | Why |
|---|---|---|
| | | |
| | | |

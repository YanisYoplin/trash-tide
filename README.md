# Trash Tide

A cel-shaded, cartoon ocean-cleanup game. You start on a leaky little dinghy in a sea of
**one million pieces of floating trash**, picking up bottles one by one with your own hands.
Upgrade your way to nets, cranes, magnets, vacuum hoses, drones, depth charges, a whirlpool
generator, an orbital laser and ever bigger ships, until the whole ocean sparkles blue again
and the wildlife comes back (and dances).

A full clean-up takes about 3.5 to 4 hours. Streamers can let their chat help, or make it
much worse.

Made with [Godot 4.8](https://godotengine.org). All the art is made in code, and the
music, sea and wind are played live by the game itself. The sound effects are mixed from real
recordings that their makers gave away for free (CC0). Fonts: Lilita One and Nunito (SIL Open
Font License). See `LICENSES.txt`.

**By YanisYoplin & Jaishun** (and also by Jaishun & YanisYoplin).

---

## Playing it

**The easy way:** if there's a ready-made build on this page's **Releases** (on the right),
download the .zip for your computer, unzip it, and double-click `TrashTide`.

- **Windows** may say "Windows protected your PC", because the game has no paid certificate.
  Click **More info**, then **Run anyway**.
- **macOS**: right-click the app, choose **Open**, then **Open** again. If macOS still
  refuses, go to System Settings > Privacy & Security and click **Open Anyway**.
- **Linux**: make the file executable first (`chmod +x TrashTide.x86_64`).

**From the source (also easy):**

1. Install **Godot 4.8** (the standard version, not .NET) from
   [godotengine.org/download](https://godotengine.org/download). It's free.
2. Click the green **Code** button on this page, then **Download ZIP**, and unzip it.
3. Open Godot, click **Import**, pick the `project.godot` file in the unzipped folder, then
   **Import & Edit**. The first time takes a minute.
4. Press **F5** to play.

### Controls

You can change gameplay keys and mouse buttons in **Settings > Controls**.

| Key | What it does |
|---|---|
| Mouse | Look around |
| Left click | Grab trash / drop it into the Recycler / use your tool |
| W A S D | Walk around the deck (at the tiller: sail the boat) |
| Space | Jump (over the rail = man overboard!) |
| F | Take or let go of the tiller |
| V | Switch between first person and the camera behind the boat |
| Right drag, mouse wheel | Turn and zoom the camera behind the boat |
| 1 - 8 | Pick a tool |
| Right click or E | Empty the hold near the Recycler without aiming. Behind the boat, click without dragging. |
| Shift | Nitro Gust (once you've unlocked it) |
| Tab | Shop |
| K | Sea Chart (skill tree, spend Eco Points) |
| R | Sonar Ping (finds the last bits of trash, near the end) |
| M | Switch between the local compass and a full chart of the ocean |
| Esc | Pause and settings |
| F1 | Performance and pace. From Ocean 2 on, see this ocean's cleanup time, average rates and coin bonus instead of first-ocean purchase targets. |
| F2 | Chat simulator, free command switch and command list |
| F3 | Cheat panel (debug only) |
| F11 | Fullscreen |
| N | Reopen the results and New Ocean+ after choosing Keep Sailing |

**Controller (Xbox style):** left stick walks and sails, right stick looks, RT grabs, LT
empties the hold, LB / RB change tool, A jumps, X is the tiller, Y the shop, B the camera,
Start the menu. Click the left stick for Nitro Gust. On the D-pad, up opens the Sea Chart,
right pings Sonar, down toggles the map and left reopens your results after a win.

**Menus:** use the left stick or D-pad to highlight a choice. A (Cross) selects it and
B (Circle) goes back. Use the shoulder buttons to change Settings or Shop tabs. In Settings,
left/right changes a value. Click the right stick to switch between highlighting and a free
cursor in Settings, the Shop or Sea Chart. The right stick scrolls or zooms the chart.
In the Shop, both modes let you cycle x1 → x10 → MAX, switch tabs and hide finished items.
Changing the quantity updates the prices without buying anything.

| In the menu | Xbox | PlayStation |
|---|---|---|
| Shop: change quantity / hide or show finished | X / Y | □ / △ |
| Sea Chart: change branch | LB / RB | L1 / R1 |
| Sea Chart: zoom / switch to or from Mastery | X / Y | □ / △ |
| Switch between cursor and selection | Click right stick | R3 |

**Settings > Controls:** choose your button symbols, set cursor and look speed separately,
or select a gameplay action and press its new button. If another action uses that button,
the two swap. Start (Options) cancels an assignment. Menu controls, sticks and triggers
stay fixed. Resetting controller buttons leaves keyboard controls alone.

**Hands-on test:** `godot --path . -- --playtest` starts a fresh, unsaved voyage without
connecting to chat. Click the ocean once to look around. You start steering: **F** lets go
of the tiller so **W A S D** move your feet. Closing the last **F2** or **F3** panel restores
mouse look if it was active. Windows marked **Automated test** are not playable.

**Testing cheats:** use **F3** in Godot or start with `-- --debug` for an unsaved title-screen run.
In a normal editor run, changes made with cheats will be saved, except for the **Ocean 10 kit**.
That button saves your voyage first and opens a temporary Horizon with 15B coins and the shop open.
Use **Esc → Title screen → Continue** to return to your voyage. Closing the game also discards the kit.

### Good to know

- **Saving is automatic.** Pick **Continue** on the title screen to return to your boat and ocean.
  If playing from the editor, quit through **Esc** rather than stopping the game in Godot.
- **Less text?** In **Esc > Game > Pop-up text**, choose **Big moments only** (the default for new settings) to hide routine coin and perk text. **Off** also hides jackpot text and tutorial tips. Warnings, rewards and viewer acknowledgments still come through.
- **Too slow?** Try **Esc > Graphics > Speed test**, or pick a lower Quality preset.
- **Finished the ocean?** Choose **New Ocean+** to keep your progress. **New Game** starts over.

## From trash to coins

The **hold** is what you're carrying. Each boat tier above the Dinghy includes two more
spaces, even before you buy gear. **Combo: +… gold** shows extra coins from recent combo
payouts, not the full value of your catch. The **hopper** is the Recycler's waiting line.
A bigger hopper lets the conveyor unload longer before it has to wait. Hands and cranes
can still drop off when it's full. The Recycler processes bulk catches, like the vacuum's,
alongside the hopper and speeds up when either line gets busy. **On the way** shows coins
still owed to you. Buy **Recycler Overclock** to get paid faster.

**Pieces/s** counts everything taken out of the water, including help from chat.
**Coins/s** counts earnings, so spending coins in the shop won't lower it. Both rates
also appear in the shop. Automatic gear keeps working there. Leave the tiller with
Autopilot engaged before shopping if you want the boat to keep sailing. Close the shop
and open the pause menu when you need a break.

After **Ocean Ark**, buy **Harbor Sentinel** for two crew stations or upgrade it to
**Horizon** for four. In **Shop > Crew**, **Hire Deckhand** fills a station. MAX never
charges for more workers than you have room for. **Quick Crew** and **Long Lines**
improve the work rate and reach of every hire, including future ones. Your tools and
hotbar stay yours to use. Under **Deck roster**, click a tool icon for each hire.
Choose Bare Hands, Grabber Stick, Scoop Net, Magnet Pulse (metal only) or Vacuum Hose.
Buy missing gear in **Tools**. Everyone can use the same tool for free. Choices carry
into New Ocean+ and count toward Night Shift. Until you choose, each station uses its
usual specialty or Bare Hands if you don't own it yet. Each station shows its catches
and average pieces per second since you equipped that tool. Both reset on a tool
change, ship change or reload and at the start of a new ocean.

Buy a tool upgrade once and every deckhand using that tool gets it, including future hires.
Crew training stacks with your upgrades. **Magnetic Mesh** gives each net its extra metal
sweep. Crew hoses and magnets charge the ship's **Storm Coil** and help **Hot Swap**
reload your Cutter. Deckhands still cast at their own pace, take short vacuum gulps,
leave your combo alone and send their catches straight to the Recycler.

Spend Eco Points on the **Sea Chart**. You can reach any of its 55 stops in Ocean 1.
Follow the dotted routes and pick up any required gear. You don't need to finish an ocean
to specialize. Zoom out to spot upgrades like **Twin Rollers** for a faster Recycler and
**Horizon Scouts** for longer drone range. After 30 stops, open **Captain's Mastery**
on the chart. Spend spare leaves on wider casts, a longer combo window, faster sailing,
faster drones, quicker volleys or faster recycling. Each track starts at 5 leaves, then
costs 3 more per rank. Later ranks give smaller gains. No chat connection is required.

Max out a machine's own upgrades to evolve it for free:

| Machine | Finish upgrading | Bonus |
|---|---|---|
| Crane | Claw size and extra cranes | Magnetic Sweep collects nearby metal. |
| Depth charges | Blast radius, reload and extra racks | Undertow leaves a vortex after the blast. |
| Booms | Length | Twin Jets collect beyond the boom tips. |
| Drones | Count, speed and range | Tractor Beams collect on return flights. |

Hires, training, mastery ranks and evolved gear all carry over to New Ocean+.

**Chasing the last few pieces?** At 90% clean with an Eco Clipper or larger, look for
**Echo Salvage** under Automation. Once Sonar is ready, each ping sends up to 50 pieces
per level to your Recycler, starting with the smallest patches. No extra hotbar slot needed.

**What to save for in later oceans:** The shop keeps the same six tabs. Look in **Tools**
for gear you aim, **Automation** for passive collectors and Sonar, and **Crew** for training.

- **Ocean 2:** Aim the **Channel Cutter** across a trash bank. Fire along the lane markers,
  then follow the wave. Wide Passage broadens the lane. You can also improve your vacuum,
  drone loads, whirlpool and magnet.
- **Ocean 3:** Buy a **Wake Net** and sail along the edge of a patch. Two nets skim behind
  your stern while you move. Upgrade their width or winches, train your crew,
  or save for bigger depth charge blasts and laser shots.
- **Ocean 4:** Cut the wait between waves and volleys or speed up your drones.
  **Turbo Pump** boosts vacuum reach and suction, **Drone Scoops** increase each
  drone's haul, and **Wider Blasts** expand the depth charge radius. Buy all three
  in any order, up to level 3 each.
- **Ocean 5:** Deep Sounder can bring Sonar forward from 98% to 90% clean. Echo Array
  can raise a fully upgraded ping to 500 pieces. Wing Booms widen the sweep ahead of you.

Both new tools need an Eco Clipper or larger. All upgrades carry over to the next ocean.

**Try it without changing your voyage:** Run `godot --path . -- --ocean-test` with Godot 4.8
from the project folder, or start the game executable with `-- --ocean-test --debug`.
This opens an unsaved Ocean 5 with an Eco Clipper, one Echo level and 1.5 billion coins.
Buy the Cutter in **Tools** and Wake Net in **Automation**. For a quick Sonar test, choose **Leave 2%
(Sonar)** in the debug panel. Close the game and launch normally to get back to your save.

### Power Rig upgrades from Ocean 3

Find Storm Coil, Hot Swap and Aftershock in **Tools**, Bow Breaker in **Boat**,
and Auto Echo in **Automation**. These upgrades are permanent and work together.

- **Steer:** Bow Breaker sends a wave straight ahead under forward power. Turn to line up
  the next wave. Forward Sweep extends your booms, and Rapid Reel brings the cranes back faster.
- **Aim:** Charge Storm Coil with real catches from the hose, magnet, Cutter, whirlpool or laser.
  Watch the charge by your hold. Crew hoses and magnets count, but drones and lightning don't.
  Aftershock adds a second sweep around a laser blast.
- **Switch tools:** Fire the Cutter, then use the hose or magnet. With Hot Swap, each catch
  speeds up the next shot. Watch the shadow shrink on the Cutter's slot.
- **Finish:** With Auto Echo, ping once when Sonar unlocks to repeat it, then ping again to stop.
  The current catch finishes. Auto Echo switches off when the ocean is clean.

**Quick test:** `godot --path . -- --rig-test --debug` opens **Tools** on an unsaved Ocean 10
Horizon with the matching tools, Autopilot level 2 and 15 billion coins. Try MAX on Storm Coil,
Bow Breaker and Hot Swap. Close the shop and try a Cutter shot. For Auto Echo use the debug
panel's **Leave 2% (Sonar)**. Restart the test for a fresh kit.

## Saving and starting another ocean

The game saves every 30 seconds, at milestones, when you switch windows and when you quit.
It keeps three backups. Under **Esc > Game**, choose **Save now** for an extra checkpoint or
**Open the folder** to see the files. **Esc > Voyage** shows your lifetime totals and coin
multiplier. Existing Phase 8.5 voyages work as before, and the game imports Phase 9 saves
automatically. When you Continue, the game archives older saves as `savegame_before_migration.dat`
(and matching backups) before writing the new format. Keep those copies if you plan to
return to an older build. Saves are marked **v8** so older builds won't mistake new
Rig purchases for a damaged voyage. Ocean+ v7 saves keep all their permanent refits. Any active charter on a v5 save becomes a permanent
upgrade at the same level. Open Fleet Command voyages in the Fleet Command build.
Erasing progress removes the active save and its rotating backups,
not the archives or your settings.

Unlock **Night Shift** on the Sea Chart and equip automatic gear such as drones. While
you're away, you earn half your crew's estimated automatic income for up to two hours.
The crew earns coins without clearing any of the ocean.

At 100%, watch the animals dance under the fireworks, check your results and roll the
credits. Choose **Keep sailing** to explore, then press **N** to reopen the results.
**New Ocean+** gives you a fresh layout and keeps your boat, gear, skills, coins and Eco
Points. Each clear adds 25% of the original coin value: the first three oceans pay 1×,
1.25× and 1.5×. The bonus keeps rising even after the map stops growing.

## Playing with chat

Press **F2** to try any of the ten events or let imaginary viewers loose in **Chaos Mode**.
No stream needed. To connect real chats, open **Esc > Stream**. You can use several at once:
Twitch, TikTok LIVE via a local bridge, YouTube and Kick via Streamer.bot, or multiple
platforms including Facebook via Social Stream Ninja. **Streamer Mode** leaves room for a
webcam and hides F1 and F3. Platform tags show who's helping or sabotaging you.

For Twitch, turn it on and enter your channel. The game reads chat without posting. The
counter under the compass counts messages since connecting, even if they aren't commands.
You don't need to be live.

**Free chat commands are off by default.** Turn them on in **Esc > Stream** or **F2**.
Paid events and the simulator work either way.

| Help | Event | Sabotage | Event | Normal price |
|---|---|---|---|---|
| `!clean` | Seagull Squad | `!dump` | Litterbug | 1 (any gift) |
| `!bomb` | Cleanup Bomb | `!truck` | Garbage Truck Drop | 100 |
| `!whale` | Hungry Whale | `!meteor` | Trash Meteor Shower | 500 |
| `!fleet` | Cleanup Fleet | `!spill` | Cargo Ship Spill | 1,000 |
| `!tsunami` | Tsunami of Clean | `!trashnado` | TRASHNADO | 5,000 |

**Set your own prices.** The first time you switch a chat on, the game shows its normal
prices and lets you change them. After that, use **Event prices** in **Esc > Stream** or **F2**.
Each platform has its own list in its own currency: Bits on Twitch, coins on TikTok, dollars
on YouTube (100 in the table = $1.00), KICKs on Kick and Stars on Facebook. You also choose
what a sub or membership counts as (normally 500, or $5.00).

A gift buys the priciest event it can pay for. Smaller gifts get a thank-you and count toward active team goals. A burst of small gifts shares a thank-you.
Give every event on one side a different price: if two match, only the bigger one happens.
New prices count from the next gift, and **Back to the game's prices** undoes your changes.

**Follows and likes bring trash too.** A new follower's star balloon drops 25 pieces with
their name on it, once per viewer until you close the game. Each like adds 1 piece: likes are
added up and dropped together by a heart balloon every few seconds. Switch either one off, or
change the pieces, at the bottom of **Event prices**. A busy TikTok can send thousands of
likes, so turn that number down or off if the sea fills up too fast. They never use up a paid
event's place, and they never land next to your boat.

What arrives depends on the platform:

| Platform | Follows | Likes |
|---|---|---|
| TikTok | through your TikTok bridge | through your TikTok bridge |
| YouTube | new subscribers, through Social Stream Ninja or Streamer.bot | through Streamer.bot, or Social Stream Ninja with its like totals switched on |
| Kick | through Social Stream Ninja or Streamer.bot | Kick has none |
| Twitch | through Streamer.bot or Social Stream Ninja | Twitch has none |
| Facebook | only if your chat app passes them on | only if your chat app passes them on |

Start a message with one command. A viewer can use one free command every 30 seconds by
default, per platform. Up to three free commands can arrive together in any 1.5 seconds
across all chats. Commands sent too soon are ignored. Paid events skip those cooldowns.

**Up to three chat events run at once**, even three of the same kind. Try **F2 → Trio**
to send two whales and a Trashnado together. F2 shows the shared queue and how many
slots are in use. Each free slot takes the next eligible event immediately.
At six sabotage starts in a rolling minute, further sabotage waits but help
can go ahead. When a fifth event waits, ordinary help events combine into one stronger event
and ordinary sabotage into another. Team goals stay separate. Each viewer keeps credit. A combined event can count
under several platforms on F2. Chat Shield halves the next sabotage load instead of cancelling the show. The viewer still gets credit for what lands. The line under the tug-of-war reports actual pieces, not the advertised maximum. Gift receipts and thank-yous wait while the Shop covers the HUD. Free balloon results can't displace paid receipts. If a long shopping trip fills the receipt queue, extra results show as combined cleanup and dump totals.

**Team Tides** is optional in Settings → Stream. A like adds one Help point, a new follow adds 100 Sabotage points, and each gift message adds 100 points on its own side (a streak counts once). Balloon drops are separate: turn them off if you want likes and follows to build goals without adding trash directly. At 1,000 points the team sends a whale or a meteor shower. Each side then rests for 45 seconds while points keep building. Reach 2,000 before launch for a fleet or cargo spill instead. A crowd shares one launch and its credit; the normal queue and safety checks still apply.

**No typing needed.** Gifts work with both Team Tides and free chat commands off. To try it offline, choose TikTok in the F2 simulator and send a gift. Team Tides tracks points in the background. Only the bonus event and its results appear, not a points target or timer. Team points never compete with gifts for credit. Switching Team Tides off clears unlaunched goals, not queued gifts or acts already running.

**Gap between event starts** spaces out the ten regular acts, including team launches. **Event power** changes both sides and **Sabotage difficulty** further scales only dumps. Balloon amounts and gift prices stay independent.

## Finding trash
The white arrow points where the boat is headed. The blue fan shows where you're
looking. The amber and cream stripes mark the edge of the ocean, both on the map
and on the water.

Buy **Autopilot** and press **F** to leave the tiller. Level 1 holds your course.
Level 2 (Trash Seeker) heads for the pink mark on the map and stops beside trash
so you can pick it up. It steers around a lone piece when there's a clear way past it
to a larger patch. With **Sweeper Booms** fitted, it keeps sweeping instead. Near the
end, ping **Sonar** once to track the nearest remaining piece with a gold arrow.

Switch cameras with **V** (Xbox **B** / PlayStation **Circle**) without interrupting
Autopilot. In third person, **F** (Xbox **X** / PlayStation **Square**) toggles it
on or off. Look under the cleanup meter: **MANUAL** means you're steering, **CRUISE**
holds your current speed (including zero), and **AUTO · Trash Seeker** follows the pink target.
The button beside the status shows what pressing it will do. Orbit the camera, use tools
or shop while the boat steers. Press **W A S D** or move the left stick to take over.
In first person, movement still walks the deck while Autopilot is on. Press **F**
near the tiller to steer again.

---

## Making a version to share

You need Godot 4.8 and its **export templates**, a one-time download of about 1.35 GB:
open the project in Godot, then **Editor > Manage Export Templates > Download and Install**.

**With one command** (Windows): right-click `tools/build_release.ps1` and choose
**Run with PowerShell**. It looks for Godot in a `Godot` folder in your user folder; if yours
is somewhere else, run it with `-Godot C:\path\to\Godot.exe`. You get three files in `builds/`:
one each for Windows, Linux and macOS.

**By hand:** in Godot choose **Project > Export**, pick **Windows**, click **Export Project**,
and untick **Export With Debug**. The whole game is one .exe file. Send `LICENSES.txt` along
with it (the build script does this for you).

### Putting it on itch.io

1. Make a free account on [itch.io](https://itch.io), then choose **Upload new project** from
   the arrow next to your name.
2. Fill in a title and a short description. Set **Kind of project** to **Downloadable** and
   pick a price (or **No payments**).
3. Upload the .zip files from `builds/`, and tick the matching system (Windows, Linux, macOS)
   next to each one.
4. Add a cover picture (630 x 500) and some screenshots.
5. Set visibility to **Restricted** first: only people with the password or a key can see the
   page, which is great for friends. Change it to **Public** when you're ready.
6. For a new version, raise `config/version` in `project.godot`, build again, and replace the
   files on the page. Everyone keeps their save.

### Steam, one day

None of this is needed to share the game with friends, but for Steam you would need:

- A **Steamworks** account and the one-time fee per game (100 US dollars when this was
  written), plus tax and bank details from whoever publishes it.
- A **store page**: several sizes of artwork, at least five screenshots, a trailer, and an age
  rating questionnaire. The page has to be up for a while before you can launch, and Valve
  reviews both the page and the build.
- The build uploaded with Valve's **SteamPipe** tool.
- Nice extras: **achievements** (the milestones are perfect for that), **Steam Cloud** for
  saves, and Steam Deck testing. In Godot that's usually done with the free GodotSteam add-on.
- For macOS outside itch.io: an Apple Developer account to sign the app. For Windows: a
  code-signing certificate makes the "protected your PC" message go away.

---

## Looking under the hood

- `docs/GAME_SPEC.md` is the design; `CLAUDE.md` explains how the code fits together.
- Almost every number in the game (prices, speeds, sizes, the credits!) lives in `data/` as
  `.tres` files you can open and change in Godot's Inspector.
- Tests: `godot --headless --path . --script res://tests/run_tests.gd`
- To change the credits, open `data/credits.tres`: every job goes to every person in the list,
  and the game mixes up who comes first.

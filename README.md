# Trash Tide

A cel-shaded, cartoon ocean-cleanup game. You start on a leaky little dinghy in a sea of
**one million pieces of floating trash**, picking up bottles one by one with your own hands.
Upgrade your way to nets, cranes, magnets, vacuum hoses, drones, depth charges, a whirlpool
generator, an orbital laser and ever bigger ships, until the whole ocean sparkles blue again
and the wildlife comes back (and dances).

Your first ocean takes about 3.5 to 4 hours to clean. Start **New Ocean+** to keep your
ship and crew, cut lanes through trash banks and unlock new upgrades through Ocean 10.
Streamers can let chat help with a hungry whale or send a Trashnado straight into the action.

Made with [Godot 4.8](https://godotengine.org). All the art is made in code, and the
music, sea and wind are played live by the game itself. The sound effects are mixed from real
recordings that their makers gave away for free (CC0). Fonts: Lilita One and Nunito (SIL Open
Font License). See `LICENSES.txt`.

**By YanisYoplin & Jaishun** (and also by Jaishun & YanisYoplin).

---

## Playing it

[Controls](#controls) · [Finding trash](#finding-trash) · [Sonar](#finding-the-last-pieces-with-sonar) · [New Ocean+ upgrades](#what-to-save-for-in-new-ocean) · [Playing with chat](#playing-with-chat)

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
| F | Take or leave the tiller in first person. Behind the boat, toggle Autopilot once purchased. |
| V | Switch between first person and the camera behind the boat |
| Right drag, mouse wheel | Turn and zoom the camera behind the boat |
| 1 - 8 | Pick a tool |
| Right click or E | Empty the hold near the Recycler without aiming. Behind the boat, click without dragging. |
| Shift | Nitro Gust (once you've unlocked it) |
| Tab | Shop |
| K | Sea Chart (skill tree, spend Eco Points) |
| R | Ping Sonar to find the last pieces. With Auto Echo, press once to start repeating and again to stop. |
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
In a normal editor run, cheats affect your save. The [Ocean 10 kit](#try-late-game-gear-without-changing-your-voyage)
is the exception.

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

### Finding the last pieces with Sonar

At **98% clean**, press **R** to mark the biggest patches and follow the gold arrow to the
nearest piece. Want Sonar to collect trash too? With an Eco Clipper or larger, you can buy
**Echo Salvage** in **Shop > Automation** at **90% clean**, even in Ocean 1. You still need
to wait for Sonar to wake up. Each ping sends up to 50 pieces per level straight to the
Recycler, starting with the smallest patches. It doesn't take a hotbar slot.

- **Ocean 5:** Max **Deep Sounder** to start pinging at 90%. **Echo Array** raises a fully
  upgraded Echo Salvage from 250 to 500 pieces per ping. Buy **Auto Echo** to repeat pings
  with one press of **R**. Press again to stop after the current catch.
- **Ocean 6:** With Auto Echo, **Deep Haul** adds 200 pieces per level, up to **1,500 per ping**
  with all three capacity upgrades maxed.
- **Ocean 8:** **Fast Return** also needs Auto Echo. At full power it cuts the wait between
  pings from eight seconds to four.

If a chat dump pushes you below the cleanup threshold, Auto Echo waits until Sonar is ready
again. It switches off when the ocean is clean.

### What to save for in New Ocean+

From Ocean 2 on, look near the top of each shop tab for gear with new upgrades. Scroll to
the bottom for a preview of the next ocean. Buy the gear first, then pick the upgrades
that suit how you play. Purchases carry over.

| Ocean | What opens up |
|---|---|
| **2** | Buy the **Channel Cutter** in **Tools** and aim down a bank. Fire along the lane markers, then follow the wave. **Wide Passage** makes room to turn. You can also improve your hose, magnet, whirlpool and drone loads. |
| **3** | With the Cutter, buy **Bow Breaker** in **Boat** to fire waves as you steer. In **Automation**, **Wake Net** skims both sides of the stern while you move. **Belt Lanes** lets the conveyor carry several pieces at once. In **Crew**, **Relay Crew** speeds up every deckhand. |
| **4** | With the Vacuum Hose, buy **Storm Coil** in **Tools** to turn catches into lightning. **Fan Nozzle** lets the hose pull from a wider area and **Rapid Reel** brings cranes back sooner. **Turbo Pump**, **Drone Scoops** and **Wider Blasts** each have three levels. |
| **5** | **Long Swell** sends bow waves farther. **Magnet Sling** lets you reach distant metal. **Wing Booms** widens your sweep. Buy **Auto Echo** to automate Sonar. |
| **6** | **Deep Cut** opens longer lanes, **Forked Bolt** lets lightning jump wider gaps, and **Quick Launch** shortens the wait between drone trips. |
| **7** | **Far Tide** lets you cast whirlpools farther away. **Thunderhead** collects more per lightning strike. **Forward Sweep** extends the booms ahead of your ship. |
| **8** | **Surge Pump** shortens the wait between Bow Breaker waves. Pair it with Long Swell to keep a route open through thick trash. |
| **9** | **Flash Charge** takes fewer catches to trigger lightning. **Aftershock** adds a second sweep around the edge of an orbital laser blast. Try aiming between two patches. |
| **10** | **Hot Swap** lets you and your crew reload the Cutter faster by catching trash with hoses and magnets. |

The Channel Cutter and Wake Net both need an Eco Clipper or larger. The Cutter uses a
hotbar slot. The net works automatically.

### Putting the Power Rig to work

- **Steer down a bank.** Bow Breaker fires straight ahead under forward power. Once a wave
  leaves the bow, you can turn to line up the next one without moving the first.
- **Chain catches.** Watch the Storm Coil meter by your hold. Catches from your hose,
  magnet, Cutter, whirlpool and laser charge it. Crew hoses and magnets count too.
  Drones, lightning and the laser's second pulse don't.
- **Reload while you work.** With Hot Swap, fire the Cutter and switch to your hose or magnet.
  Watch the shadow shrink on the Cutter's slot. You and your crew share one allowance per
  shot: 500 pieces earn the full reduction, up to 90% of the reload at level 6.

### Try late-game gear without changing your voyage

- **Ocean 5:** Run `godot --path . -- --ocean-test` from the project folder or start the
  executable with `-- --ocean-test --debug`. You get an Eco Clipper, one Echo Salvage level
  and 1.5 billion coins. Try buying the Cutter and Wake Net together.
- **Ocean 10:** In Godot, choose **F3 > Ocean 10 kit** to save your voyage and try the Horizon
  with Autopilot level 2 and 15 billion coins. Choose **Esc > Title screen > Continue** to
  return. To start directly in the temporary kit, run `godot --path . -- --rig-test --debug`.

In either test, choose **F3 > Leave 2% (Sonar)** to try a ping. If F3 is hidden, turn off
Streamer Mode. Close the game and launch normally to leave a command-line test.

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

### Before you go live

1. **Practice offline.** Simulated events change your ocean. To protect your save, start
   with `godot --path . -- --playtest` from the project folder. Press **F2**, set **Pretend
   platform** to Twitch or TikTok and hover over an event to see its price. Try **Trio** for
   two whales and a Trashnado, or **Chaos Mode** for a steady stream of pretend viewers.
   Restart normally before connecting to real chats.
2. **Set up your screen.** In **Esc > Stream**, turn on **Streamer Mode** to enlarge the HUD,
   reserve a corner for your webcam and match the capture window to your recorder. This
   hides F1 and F3. You can still use F2.
3. **Connect your chats.** Switch on each platform in **Esc > Stream** and follow its setup
   steps. Several can run together. Alerts and leaderboard entries show the viewer's platform.
   Check **Connections** and use **Reconnect** if a feed goes quiet.

| Where you stream | How to connect |
|---|---|
| Twitch | Enter your channel name. The game reads chat without logging in or posting. The counter under the compass counts all messages, even when you're offline. |
| TikTok LIVE | Connect a local bridge such as TikFinity and copy its WebSocket address into the game. A gift streak counts once, at its full value, when it ends. |
| YouTube or Kick | Connect your account in Streamer.bot and start its WebSocket server. |
| Several platforms, including Facebook | Open your chats in Social Stream Ninja. Enable remote API control and sending chat messages to the API server. Enter your session ID in the game and keep it private. |

### Commands and gifts

**Free chat commands are off by default.** Turn them on in **Esc > Stream** or **F2**.
Gifts and the simulator work either way. Viewers can start a message with one command.
By default each viewer waits 30 seconds between commands on the same platform. The game
accepts up to three free commands across all chats in 1.5 seconds and ignores any extras.
Paid events skip both limits.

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

**Pick a side.** Gifts help by default. In **Esc > Stream**, list gift names under
**Gifts that sabotage** or change the default. When a message comes with a gift, viewers
can say `clean` or `dump` to pick a side unless the gift name already decides it.

A gift buys the priciest event it can afford on that side. For example, at the default
Twitch prices, **500 Bits** with `clean` sends a whale. The same amount with `dump` sends
meteors. Give events on the same side different prices: if two match, only the bigger one
happens. Changes apply from the next gift. **Back to the game's prices** resets that platform.
Gifts below the cheapest event still get a thank-you and count toward active team goals.

### Follows, likes and Team Tides

By default a new follower's star balloon drops **25 pieces** with their name on it. Each
viewer counts once per platform per session. Each like adds **one piece** to a heart
balloon that drops every few seconds. Balloons have their own slots and stay clear of your
boat. To change the amounts or turn off either drop, open **F2 > Event prices**. These
settings apply across platforms.

What arrives depends on the platform:

| Platform | Follows | Likes |
|---|---|---|
| TikTok | through your TikTok bridge | through your TikTok bridge |
| YouTube | new subscribers, through Social Stream Ninja or Streamer.bot | through Streamer.bot, or Social Stream Ninja with its like totals switched on |
| Kick | through Social Stream Ninja or Streamer.bot | Kick has none |
| Twitch | through Streamer.bot or Social Stream Ninja | Twitch has none |
| Facebook | only if your chat app passes them on | only if your chat app passes them on |

Turn on **Team Tides** in **Esc > Stream** for bonus events without typing. A like adds
**1 Help point**, a new follow adds **100 Sabotage points**, and each gift adds **100 points**
to its own side. A streak counts once. Gifts still trigger their usual events.

| Team | At 1,000 points | If the team reaches 2,000 before launch |
|---|---|---|
| Help | Hungry Whale | Cleanup Fleet |
| Sabotage | Trash Meteor Shower | Cargo Ship Spill |

Each side waits 45 seconds after launching before it can launch again. Points keep building
in the background. Viewers see the bonus event and its results, not a countdown. Switching
Team Tides off clears unlaunched goals but leaves queued gifts and running events alone.

**Want likes to help without adding trash?** Turn on Team Tides and turn off **Likes drop
trash**. Likes still earn Help points. The same trick works for follows and Sabotage points.

### Keeping up with a busy chat

Press **F2** to see the shared queue. Up to three regular events can run together, even
three of the same kind. After six sabotage starts in a rolling minute, further sabotage
waits while Help can still go ahead. When a fifth event waits, ordinary events combine by
side. Team bonuses stay separate, and each viewer keeps credit.

| If you want to… | Change this in **Esc > Stream** |
|---|---|
| Give viewers time to see each event | Raise **Gap between event starts**. At zero, events can start together. This also applies to team bonuses. |
| Make dumps smaller without weakening Help | Lower **Sabotage difficulty**. Use **Event power** to scale both sides. Neither changes gift prices or balloon amounts. |
| Take a break without disconnecting | Turn on **Pause chat events**. New events wait in the queue while those already running finish. |
| Manage names on screen | Set **Blocked words in names** or hide **Top helpers / saboteurs**. |

Turn on **Streamer Mode** or a chat to open the **Streamer** branch of the Sea Chart.
Follow the route through **Thick Skin**, then spend **4 Eco Points** on **Chat Shield**.
It halves the next sabotage load and recharges in two minutes. The viewer still gets
credit for what lands. The line under the tug-of-war shows actual pieces, not the maximum
an event could move.

Events keep running while you shop. Gift results and thank-yous wait until you're back
on deck. A burst of small gifts can share a thank-you. If the queue of results fills up,
extra results appear as combined cleanup and dump totals.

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

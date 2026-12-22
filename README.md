# Trash Tide

A cel-shaded, cartoon ocean-cleanup game. You start on a leaky little dinghy in a sea of
**one million pieces of floating trash**, picking up bottles one by one with your own hands.
Upgrade your way to nets, cranes, magnets, vacuum hoses, drones, depth charges, a whirlpool
generator, an orbital laser and ever bigger ships, until the whole ocean sparkles blue again
and the wildlife comes back (and dances).

A full clean-up takes about 3.5 to 4 hours. Streamers can let their chat help, or make it
much worse.

Made with [Godot 4.8](https://godotengine.org). All the art is made in code and every sound
and note of music is synthesized by the game itself. Fonts: Lilita One and Nunito (SIL Open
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

Every key can be changed in **Settings > Controls**.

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
| E | Drop what you're holding into the Recycler |
| Shift | Nitro Gust (once you've unlocked it) |
| Tab | Shop |
| K | Sea Chart (spend Eco Points) |
| R | Sonar Ping (finds the last bits of trash) |
| M | Big map |
| Esc | Menu and settings |
| F1 | Performance numbers |
| F2 | Pretend chat events (no stream needed) |
| F11 | Fullscreen |

**Controller (Xbox style):** left stick walks and sails, right stick looks, RT grabs, LT
empties the hold, LB / RB change tool, A jumps, X is the tiller, Y the shop, B the camera,
Start the menu. In menus the left stick moves the pointer, A clicks and B goes back.

**Testing cheats:** start the game with `-- --debug` (or play from the Godot editor) and
press **F3**.

### Good to know

- **Saving is automatic**: every 30 seconds, at every milestone and when you quit, with
  three older copies in case one gets damaged. **Esc > Game > Open the folder** shows the files.
- **Too slow?** Esc > Graphics > **Speed test**, or pick a lower Quality preset.
- **Finished the ocean?** Watch the ending, roll the credits, keep sailing, or start
  **New Ocean+**: a bigger sea where every coin is worth more.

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

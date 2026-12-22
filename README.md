# Trash Tide

A cel-shaded, cartoon ocean-cleanup game. You start on a leaky little dinghy in a sea of
a million pieces of floating trash, picking up bottles one by one with your own hands.
Walk your deck, then upgrade your way to nets, cranes, magnets, vacuum hoses, drones,
sweeper booms, depth charges, a whirlpool generator, an orbital laser and ever bigger
ships, all the way up to the Ocean Ark, ploughing through the trash until the whole ocean
sparkles blue again and the wildlife comes back (and dances).

Made with [Godot 4.8](https://godotengine.org). All art is made in code; no outside art
or models. Fonts: Lilita One and Nunito (SIL Open Font License, see `fonts/`).

**Work in progress:** gameplay, art, sound and chat events (Phases 0-8 of 9, plus revisions) are in.
**Progress isn't saved yet**, so
closing the game starts you over.

## How to play it
1. Install **Godot 4.8** (the standard version, not .NET) from
   [godotengine.org/download](https://godotengine.org/download). It's free.
2. On this page, click the green **Code** button, then **Download ZIP**, and unzip it.
3. Open Godot, click **Import**, pick the `project.godot` file in the unzipped folder,
   then **Import & Edit**. The first import takes a minute.
4. Press **F5** (or the Play button at the top right) to play.

A decent graphics card helps: there are a million pieces of trash on screen. If it runs
slowly, press **Esc**, then pick a lower graphics preset.

## Controls
| Key | What it does |
|---|---|
| Mouse | Look around (click the game first) |
| Left click | Grab trash / drop it into the Recycler / use your tool |
| W A S D | Walk around the deck (at the tiller: sail the boat) |
| Space | Jump (over the rail = man overboard!) |
| F | Take or let go of the tiller (with Autopilot the boat keeps sailing) |
| V | Switch between first person and the camera behind the boat |
| Right drag, mouse wheel | Turn and zoom the camera behind the boat |
| 1 - 8 | Pick a tool |
| E | Drop what you're holding into the Recycler (in first person, look at it first) |
| Shift | Nitro Gust (once you've unlocked it) |
| Tab | Shop |
| K | Sea Chart (skill tree, spend Eco Points) |
| R | Sonar Ping (finds the last bits of trash, near the end) |
| M | Switch between the local compass and a full chart of the ocean |
| Esc | Pause and settings |
| F1 | Performance numbers |
| F2 | Chat simulator and free command list |
| F3 | Cheat panel (free coins, skip ahead to the late game, and more) |
| F11 | Fullscreen |

## Free chat commands
In **Esc → Settings → Stream**, turn on Twitch, enter your channel and enable **Free chat commands**.
The game reads chat without posting. The counter under the compass counts messages since connecting,
even if they aren't commands. You don't need to be live.

| Help | Event | Sabotage | Event |
|---|---|---|---|
| `!clean` | Seagull Squad | `!dump` | Litterbug |
| `!bomb` | Cleanup Bomb | `!truck` | Garbage Truck Drop |
| `!whale` | Hungry Whale | `!meteor` | Trash Meteor Shower |
| `!fleet` | Cleanup Fleet | `!spill` | Cargo Ship Spill |
| `!tsunami` | Tsunami of Clean | `!trashnado` | TRASHNADO |

Start a message with one command. No Bits or subscription needed. All commands share the same
per-viewer cooldown. Busy chats can merge events, and the Chat Shield can still block sabotage.

## Finding trash
The white arrow points where the boat is headed. The blue fan shows where you're
looking. The amber and cream stripes mark the edge of the ocean, both on the map
and on the water.

Buy **Autopilot** and press **F** to leave the tiller. Level 1 holds your course.
Level 2 (Trash Seeker) heads for the pink mark on the map and stops beside trash
so you can pick it up. With **Sweeper Booms** fitted, it keeps sweeping instead.
Press **F** beside the tiller or switch to the chase camera with **V** to steer yourself.

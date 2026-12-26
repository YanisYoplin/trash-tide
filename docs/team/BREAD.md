# Bread's list

You've got the music, the soundscape, the tech checks, the flow of the game and **New Ocean+**.
Write your answers right in this file.

**Paste this to your Claude to start:**

> Get the latest Trash Tide from GitHub. Read CLAUDE.md, docs/team/README.md and
> docs/team/BREAD.md. I'm Bread. Start me on section 1 and go one step at a time. Make a branch
> named bread/something for any changes.

## 1. Sound and music

The sound effects were just rebuilt from real recordings. The Claude that made them can't hear,
so nobody with good ears has judged them yet. That's you.

Run the game from Godot (F5) and press **F3** for the sound test.

- [ ] **Pick-ups:** grab ten things quickly. Do the rising pops still feel good on the hundredth?
- [ ] **The Recycler:** there are five, and each bites differently. Which is best? Which is weakest?
- [ ] **Upgrades:** hammer, cash register, bells. Reward, or noise?
- [ ] **Late game:** everything firing at once. Is it exciting or just a wall of sound?
- [ ] **The band:** it starts with squeezebox and bass, adds a melody at 25% clean, drums at 50%
      and a fiddle at 75%. Does it get old after an hour?
- [ ] **The sea:** does dirty water sound different from clean water? Should it?

| Sound | Too loud / too quiet / annoying / perfect | What you'd do |
|---|---|---|
| | | |
| | | |
| | | |

**Go further if you want:** a calmer tune for night, a tense one for sabotage, a different tune for
every ocean. Tempo, key and tune number are in `data/audio/music.tres`, so your Claude can try a
new one in a minute.

To swap a sound, replace its file in `audio/sfx/` with a `.wav` of the same name. To remix from
the raw recordings, ask YanisYoplin for the `sound_sources` folder.

## 2. Tech checks

Speed has only been measured on YanisYoplin's PC (RTX 5070 Ti, High): 192 fps at the start and
215 fps with a full late-game ship. We need other computers.

- [ ] Press **F1** at the start and again late in the game. Write down both.
- [ ] Play 20 minutes with a **controller**, menus included.
- [ ] Try the **Linux or Mac** version if you can. As far as we know, nobody has run them yet.
- [ ] Quit in the middle of things (shop open, hands full, during a milestone). Does Continue bring
      it all back?
- [ ] Watch the 100% dance on the **Ocean Ark**. The ship may tip over too far. Seen once, never confirmed.

| Computer / graphics card | Quality setting | Fps at the start | Fps late | Anything odd |
|---|---|---|---|---|
| | | | | |
| | | | | |

## 3. Making the game flow better

A robot player finished the first ocean in 3 hours 43 minutes. It isn't a real person, but it
shows where the game might drag:

| Time | What happens |
|---|---|
| 0:22 to 0:37 | 15 minutes with nothing new between the Autopilot and the Fishing Skiff |
| 1:20 | The ocean is only 5% clean after an hour and twenty minutes |
| **2:01 to 2:52** | **51 minutes with no new boat, tool or machine, only more levels** |
| 2:59 to 3:43 | The whole second half of the ocean goes in 43 minutes |

Play through those stretches (F3 can skip ahead), then write **at least five ideas for Jaishun**.
Small ones count.

| # | Where it drags | Your idea | Small, medium or big job? |
|---|---|---|---|
| 1 | | | |
| 2 | | | |
| 3 | | | |
| 4 | | | |
| 5 | | | |

- [ ] Send these to Jaishun. He answers in his own file.

## 4. New Ocean+ (you own this)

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
   animals, light and music. This one uses your music side the most.
2. **Every ocean has a twist you choose.** Double trash but double pay. No autopilot. Storms. Chat
   sabotage costs half.
3. **Every ocean unlocks something you can't buy.** A new tool, a boat colour, a piece of a story, an
   animal that follows you.

- [ ] Start a New Ocean+ yourself and write down the minute you got bored, if you did.
- [ ] Fill in the pitch below, one page at most, and send it to Jaishun and YanisYoplin.
- [ ] Once all three say yes, build the **smallest version** first: one new ocean, not five.

**My pitch**

- In ocean 2, the player is excited because:
- In ocean 5, the player is still here because:
- What's new to see:
- What's new to hear:
- What's new to do:
- What carries over, and what doesn't:
- The smallest version we could try first:

**Don't break these:** voyages people already have must still load, the boat must never get trapped, and
the plain New Ocean+ must stay for anyone who just wants to relax.

## 5. What I like and don't like

- [ ] Fill in [the review](review.html), send it to the chat and save it as `reviews/bread.txt`.
- [ ] Answer Jaishun's ideas here. For each one: love it, maybe or no, and **why**.

| Jaishun's idea | Love it / maybe / no | Why |
|---|---|---|
| | | |
| | | |

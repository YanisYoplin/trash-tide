# Trash Tide team plan

Three people, three Claudes, one game. This page says who does what and how to avoid
undoing each other's work.

**This repo is public.** Anyone can read these files, so keep private stuff in the group chat.

| Who | In charge of | Details |
|---|---|---|
| **Bread** | Technical testing, gameplay flow, New Ocean+, performance, graphics presets | [BREAD.md](BREAD.md) |
| **Jaishun** | Quality of life, visual presentation, UI and wording, chat events, new ideas | [JAISHUN.md](JAISHUN.md) |
| **YanisYoplin** | Sound effects, music, final decisions, live stream testing, merging changes | [YANIS.md](YANIS.md) |

**What's done and what isn't: [CHECKLIST.md](CHECKLIST.md)**

## This round, in order

1. **Get the newest version** and play at least 30 minutes. The sounds are all new, so turn
   sound effects up to about 70%.
2. **Fill in the review on your own.** Open [review.html](review.html) (download the repo, then
   double-click the file). It has 48 statements, from strongly disagree to strongly agree.
   Don't look at the others' answers first.
3. **Share your answers.** Press **Copy my answers** and send the text to the group chat.
   Paste all three into **Compare everyone**. It sorts everything into *keep it*, *refine it*,
   *talk about it* and *rework or remove*.
4. **Swap ideas.** Bread writes his flow ideas in BREAD.md. Jaishun writes his idea list in
   JAISHUN.md. Then each one answers the other's list.
5. **Pick three things together**: one fix, one quality of life idea, one New Ocean+ idea.
   Only then does anybody build something big.

Save each person's answers as `reviews/bread.txt`, `reviews/jaishun.txt` and
`reviews/yanis.txt`, and the copied summary as `reviews/SUMMARY.md`. All three Claudes can
then read what you agreed on.

## Working without breaking each other's stuff

- **Start by getting the latest version from GitHub.** Every time.
- **Work on your own branch**, named after you: `bread/ocean-two`, `jaishun/photo-mode`.
- **Finish with a pull request**, and let one other person play it before it's merged. The main
  version should always be playable.
- **Only edit your own list** (BREAD.md, JAISHUN.md or YANIS.md). Answer the other person in your own file.
- **Say so in the chat before touching someone else's area.** These are the areas:

| Bread | Jaishun | YanisYoplin | Ask everybody first |
|---|---|---|---|
| `data/ocean_progression.tres` and New Ocean+ code | `scripts/ui/`, wording, names, jokes | `audio/`, `data/audio/`, `scripts/audio/` | How saves work (`VoyageSave.gd`, `SaveSystem.gd`) |
| `data/speed_test.tres`, `data/quality_presets/` | `data/trash_types/`, `data/wildlife.tres` | `tools/sound_*`, `tools/cook_sounds.gd` | Prices and pacing (`data/upgrades/`, `data/pace.tres`) |
| | `data/stream_events.tres` (chat events) | | `project.godot`, `CLAUDE.md` |

- **Sounds must be CC0** (free for anyone to use), and every one gets listed in
  `audio/SOUND_CREDITS.txt`. No real brands, and nothing from other games.

## For the Claudes

Read `CLAUDE.md` first, then this page, then your person's list. Tick finished work off in
`CHECKLIST.md`, only in your person's part, and only when it's really done. Before every pull request, run
the strict warnings check and all the tests in `tests/`, and say in the pull request what you
checked and what you couldn't. A price lives in two places: `data/upgrades/<id>.tres` and
`tools/make_default_data.gd`. If you change what gets saved, voyages people already have must
still load.

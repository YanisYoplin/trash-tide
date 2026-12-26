# Trash Tide team plan

Three people, three Claudes, one game. This page says who does what and how to avoid
undoing each other's work.

**This repo is public.** Anyone can read these files, so keep private stuff in the group chat.

| Who | In charge of | List |
|---|---|---|
| **Bread** | Music and soundscape, tech checks, game flow, New Ocean+ | [BREAD.md](BREAD.md) |
| **Jaishun** | New ideas, quality of life, names and jokes, how the game looks and reads | [JAISHUN.md](JAISHUN.md) |
| **YanisYoplin** | Final say, merging, live stream test | [below](#yanisyoplins-list) |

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
- **Work on your own branch**, named after you: `bread/night-music`, `jaishun/photo-mode`.
- **Finish with a pull request**, and let one other person play it before it's merged. The main
  version should always be playable.
- **Only edit your own list** (BREAD.md or JAISHUN.md). Answer the other person in your own file.
- **Say so in the chat before touching someone else's area.** These are the areas:

| Bread | Jaishun | Ask everybody first |
|---|---|---|
| `audio/`, `data/audio/`, `scripts/audio/` | `scripts/ui/`, wording, names, jokes | How saves work (`VoyageSave.gd`, `SaveSystem.gd`) |
| `tools/sound_*`, `tools/cook_sounds.gd` | `data/trash_types/`, `data/wildlife.tres` | Prices and pacing (`data/upgrades/`, `data/pace.tres`) |
| `data/ocean_progression.tres` and New Ocean+ code | `data/stream_events.tres` (chat events) | `project.godot`, `CLAUDE.md` |

- **Sounds must be CC0** (free for anyone to use), and every one gets listed in
  `audio/SOUND_CREDITS.txt`. No real brands, and nothing from other games.

## For the Claudes

Read `CLAUDE.md` first, then this page, then your person's list. Before every pull request, run
the strict warnings check and all the tests in `tests/`, and say in the pull request what you
checked and what you couldn't. A price lives in two places: `data/upgrades/<id>.tres` and
`tools/make_default_data.gd`. If you change what gets saved, voyages people already have must
still load.

## YanisYoplin's list

- [ ] Give Jaishun access to the GitHub repo (needs his GitHub username).
- [ ] Send Bread the `sound_sources` folder (83 MB, not on GitHub). He needs it to remix sounds.
- [ ] Fill in the review too, then run the comparison and save the summary.
- [ ] Try chat events on a **real** stream. So far they've only been tested with pretend chats.
- [ ] Make the call when Bread and Jaishun can't agree.

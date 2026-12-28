# Trash Tide checklist

Fifteen areas, five each. **An area is covered when every box under it is ticked.**

This is the only place to tick boxes. Tell your Claude "tick off the controller test" and it
changes `[ ]` to `[x]` here. The details, and the space to write your answers, are in your own list:
[Bread](BREAD.md), [Jaishun](JAISHUN.md), [YanisYoplin](YANIS.md).

| Bread | Jaishun | YanisYoplin |
|---|---|---|
| Technical testing | Quality of life | Sound effects |
| Gameplay flow | Visual presentation | Music |
| New Ocean+ | UI and wording | Final decisions |
| Performance | Chat events | Live stream testing |
| Graphics presets | New ideas | Merging changes |

## Everybody first

Play the newest version for at least 30 minutes, then fill in [the review](review.html) on your own
and send your answers to the chat.

- [ ] Bread's review is in
- [ ] Jaishun's review is in
- [ ] YanisYoplin's review is in

---

## Bread

### Technical testing
- [x] Played 20 minutes with a controller, menus included
- [x] Implemented and tested controller selection, cursor, shortcuts and rebinding with simulated input on Windows
- [x] Checked free-cursor shop shortcuts, price updates, one x10 purchase, tab changes and filtering with simulated controller input
- [x] Checked keyboard walking, sailing, aiming, grabbing, unloading and mouse return after menus and a simulated controller disconnect
- [x] Tested right-click unloading in both views with simulated mouse input, including camera drags and interrupted clicks
- [x] Checked third-person Cruise Control and Trash Seeker, camera switching, steering takeover, controller remaps and Sweeper Booms during shopping with simulated input
- [x] Separated the third-person steering status from the button to start or stop automatic steering
- [x] Tested a clear launch HUD, gifts, likes and follows with 165 simulated TikTok viewers and no chat commands, plus a gift streak with team goals off
- [x] Verified simulator input isolation, controller price reset, and gift receipts during shopping and balloon bursts on Windows
- [ ] Recheck the revised menus, timing and Auto symbols on the physical DualSense Edge
- [x] Quit in the middle of something, and Continue brought it all back
- [x] Verified a fresh Ocean 1, the temporary F3 Ocean 10 kit, Continue, New Game and Voyage reset in a separate save folder
- [x] Verified the previous v3 build protects a v4 voyage with a new skill rather than restoring a valid older backup
- [x] Watched the 100% dance on the Ocean Ark and checked that the ship doesn't tip over
- [ ] Tried the Linux or Mac version, or wrote down that none of us can

### Gameplay flow
- [ ] Played the slow stretch (2:01 to 2:52, when nothing new shows up)
- [ ] Sent Jaishun at least five ideas to make the game flow better
- [ ] Answered Jaishun's ideas: love it, maybe or no, and why

### New Ocean+
- [x] Tested all eight extra Sea Chart stops in Ocean 1, including a full path to Full Draw by 50% clean, Continue and separate shop unlocks
- [x] Consolidated later-ocean gear into the original six shop tabs and checked controller navigation
- [ ] Played a second ocean and wrote down when it got boring
- [x] Wrote the one-page pitch: why would anybody start ocean 3?
- [x] Built the optional coin sinks on a review branch and checked Ocean 1–6 purchases, permanent refits and Continue in automated tests
- [x] Tested all 20 Power Rig cards through Ocean 10, exact MAX prices, controller checkout, Continue and carryover to Ocean 11
- [x] Checked shared deckhand upgrades, Magnetic Mesh, Storm Coil, Hot Swap, Night Shift and New Ocean+ carryover
- [ ] Play a normal, unfunded voyage with the Rig and record time and spending per ocean before settling prices
- [ ] All three of us said yes to the pitch
- [ ] Built the smallest version, and somebody else played it

### Performance
- [x] Wrote down the fps (F1) at the start and late in the game
- [x] Measured at least one computer that isn't YanisYoplin's
- [x] Wrote down every stutter and what was happening when it hit (none noticed in either controller session)

### Graphics presets
- [x] Tried all five: Potato, Low, Medium, High and Ultra
- [x] Wrote down the fps for each, and anything that looks broken
- [x] Checked that the speed test on the first start picks a sensible one

---

## Jaishun

### Quality of life
- [x] Rated the 12 ideas on the list: yes, maybe or no
- [ ] Added at least ten of his own
- [ ] Sent the top three to the chat

### Visual presentation
- [ ] Looked at the sea, the animals and the ships by day, at sunset and at night
- [ ] Took a screenshot of the ugliest thing and said what it should look like
- [ ] Picked the best-looking moment, so we know what to show people

### UI and wording
- [x] Read every name in the shop and the Sea Chart, and rewrote the boring ones
- [x] Read every menu and settings page, and listed anything confusing
- [ ] Watched somebody new play for 15 minutes and wrote down where they got stuck

### Chat events
- [ ] Tried all ten with F2: five that help and five that sabotage
- [ ] Named the funniest one and the weakest one
- [x] Invented two new ones, one cheap and one expensive

### New ideas
- [ ] Answered the ten warm-up questions and starred three favorites
- [x] Came up with three new kinds of trash and one new animal
- [ ] Answered Bread's flow ideas and added one weird idea to his New Ocean+ pitch

---

## YanisYoplin

### Sound effects
- [x] Listened to the pick-ups, all five Recyclers and the upgrades
- [x] Listened to the late game with everything going at once
- [x] Listed the sounds to change, and had them changed

### Music
- [ ] Played a whole hour with the music on
- [x] Heard the band at 25%, 50% and 75% clean (F3 can jump there)
- [x] Decided whether we want new tunes for night, sabotage or each new ocean

### Final decisions
- [ ] Compared all three reviews and saved the summary as `reviews/SUMMARY.md`
- [ ] Settled everything marked "talk about it"
- [ ] Picked the three things we build first: one fix, one quality of life idea, one New Ocean+ idea

### Live stream testing
- [ ] Turned the chat on during a real stream
- [ ] Saw a real follow or like, a real paid event and a real sabotage work
- [ ] Checked that the event prices feel right for real viewers

### Merging changes
- [x] Gave Jaishun access to the GitHub repo
- [ ] Every change was played by somebody who didn't make it before it went in
- [ ] Started the main version after the last merge, and it plays fine

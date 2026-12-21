# Later: after the first build

Nothing here is needed for the first build in `BRIEF.md`. Don't build from it until the user says so. Floor three is being designed with the user now (21 December 2026).

## Decided by the user

- **Player saves** (approved in Play, 21 December 2026). Returning players keep their coins, upgrades, bulbs and elevator repairs. They spawn beside the elevator on the last floor they were on.
  - Studio uses temporary saves by default. To test across Play sessions, set `TestSaves` to true on Workspace and remove `TestCoins`. This uses the separate `StudioProgress` data store. Verified across three Play sessions.
  - Each player has one automatic save. There is no slot selection.
  - Save every 30 seconds, on exit, and immediately at major milestones including paying for a repair and unlocking a floor.
  - Show the brass loading screen on every visit. Replay the opening from the start if interrupted. Once the player finishes it, skip it on future visits and go straight to their saved floor.
  - Save the total value of uncollected floor-one coins, including coins that piled up while downstairs. Rebuild an equivalent pile when the player returns. Positions can change.
  - If loading fails, retry automatically. If retries run out, disconnect the player with a message explaining that the save could not be loaded and asking them to rejoin. Never overwrite a save after a failed load.
  - If a player disconnects during the first repair or descent, they return to floor one and replay the full sequence. The repair stays paid, even if the replay is interrupted again.
  - Offline coin earnings unlock with the automatic sweeper. Until then, progress pauses while the player is away. The rate and time limit are still open.

- **Repairs after a rebirth:** shorten the elevator cutscene on floors the player has already repaired. Keep the full scene for a floor they repair for the first time. The shorter timing is still open.

- **Detailed assets for floor two:** the finished look of the six bulbs (the moth's shadow, the Guard's beam, the tiny lit room) at real bulb size, and its props and wear, get their own pass (user, 21 December 2026). Left to the agent: check the room's brightness on low graphics settings then, because it looks flat and too bright once about four bulbs are lit.
- **Automatic sweeper:** a later upgrade that sweeps floor one's coins for you and sends them down a pipe to the generator room. It costs floor three's keys (settled 21 December 2026). It is a transparent ghost with a broom: a pale copy of the player's own avatar, never explained at this point. It sweeps the coins toward a grate with slow, tired strokes. Slow enough that coins still pile up, so sweeping by hand stays worth it (settled 21 December 2026). Coins that drop through the grate join the player's total at once, whatever floor they are on; the pipe on floor two is only scenery, with a coin rattling through now and then (settled 21 December 2026, over a heap to collect under the pipe). It wanders to where the coins lie thickest and pushes them ahead of its broom in a growing pile until it reaches the grate, where they pour in together; then it starts again. Walking through its pile collects those coins by hand (settled 21 December 2026, over one coin at a time or fixed lines). Speed to be set by simulation, starting from about a third of what sweeping by hand earns.
- **Variants of the generator room** come back later, so the game needs a good supply of bulb designs. Not all should be tied to a place.
- **Layers:** going down is going back in time. Each layer is a different part of the hotel and an earlier decade. Boss rooms are bigger than normal floors, still enclosed, and feel very different.
- **Layer one:** vending machine, generator, lost luggage, badge machine, then the Night Guard.
- **The collecting pattern**, the game's most repeated floor: stand in a zone and collect random finds of different rarities. Few upgrades: more finds, rarer finds, more per find. You get the common ones first, and luck from deeper floors brings you back to finish the set.
- **Floor three, lost luggage:** suitcases slide down a chute. You hit them until they burst and the contents fly to you. Bigger trunks and rare golden ones come later.
  - Cases give old room keys, the game's second currency. Keys buy this floor's upgrades and special ones upstairs. The floor's big goal is the automatic sweeper (settled 21 December 2026).
  - The room is a baggage floor: cases slide in from the chute and spread out over the floor. The player walks among them, and a circle around them hits every case inside it automatically. Upgrades hit harder and send more cases, so cases that took five hits burst in one and several burst at once (settled 21 December 2026, from a moving sketch; the circle itself no longer grows).
  - The character swings a big repair wrench by themselves whenever a case is in the circle. Each hit lands with a thunk: cases jump, dent and bulge, then the locks snap and the contents fly out (settled 21 December 2026).
  - A burst throws out keys and belongings: shirts, socks, shoes and letters flutter down and fade after a couple of seconds while the keys fly to the player. Special bags have their own, such as a hat, bandages or a violin. Limit how much flies when several burst at once, so phones keep up and keys stay easy to see (settled 21 December 2026).
  - One board with three upgrades, paid in keys: Harder swing, More keys (every case pays more) and More luggage. More keys replaced Wider swing after the first Play, because only harder hits raised income and that felt slow (user, 21 December 2026). A heavy trunk stands there from the start and the wrench barely dents it. Once the player is strong enough it bursts with a big shower of keys; after that trunks come down the chute regularly, then golden cases now and then. The sweeper is bought separately (settled 21 December 2026).
  - A patient player can wear the trunk down without upgrades: every hit does a little and the damage stays, about a minute at the weakest swing (settled 21 December 2026). Left to the agent: a case takes 5 hits and pays 2 keys, a golden one 20 and a trunk 70 (raised from 40, because it takes 100 damage). In simulation the first upgrade comes around 0:30, the trunk around 3:20, the last upgrade around 6:30 and the gate's price around 9:00.
  - Medium luggage between the cases and the trunk (the user asked for it, 21 December 2026). Left to the agent: the same suitcases half again as large, one in five from the start, 20 damage and 10 keys. More luggage now sends 1 to 4 cases down together, landing in a bunch so one swing hits them all, because faster arrivals alone barely raised income. The circle stays at 6 studs. The gate went from 800 to 4,000 keys, since income now grows about thirtyfold.
  - The feel (swing, hits, bursts, health bars, board and these numbers) was approved in Play (21 December 2026).
  - A health bar appears over a case or trunk at its first hit (the user asked for it, 21 December 2026). Left to the agent: it fades after three quiet seconds and returns with the next hit.
  - The room is "the cage": the back wall is wire mesh with a locked gate. Behind it, rows of luggage go back into the dark, much farther than the hotel should reach, with one small lamp far away. The chute is on the right wall, the board on the left, the trunk in plain sight and the middle clear. Keep the mesh simple enough for phones (settled 21 December 2026, from a rough picture).
  - The gate is how the player gets the sweeper. It shows a big price in keys. On payment the keys fly into the lock and it clunks open. Far back the small lamp goes out, slow footsteps come closer, and the pale copy of the player walks out with a broom. It passes without looking at them and fades through the wall by the elevator, and the gate swings shut. When they go back up, it is sweeping floor one. About 8 seconds, eerie rather than scary, with no sudden appearance (settled 21 December 2026). The game holds the camera for the whole scene: a fixed shot down the dark rows shows the lamp going out, the figure arriving and it passing the player's character (settled 21 December 2026, over leaving the player in control).
  - Layout built as `Workspace.FloorThree`, approved in Play (21 December 2026). Left to the agent: 38 by 44 studs inside, ceiling 14, 40 studs straight below floor two, with floor two's elevator copied; the cage's rows go back another 84 studs.
  - Light: one warm hanging lamp over the middle and cold light behind the mesh, so the eye goes to the gate and the endless rows. The user likes how dark it is, corners included, so don't brighten it. The lamp swings a little when a trunk bursts, moving all the shadows (settled 21 December 2026).
  - Luggage: about two in three are ordinary suitcases in several colors, with a hatbox, a doctor's bag, a violin case and a carpet bag among them. Each has a paper tag, and all give the same keys (settled 21 December 2026). Built as models in `ReplicatedStorage.Luggage`; the whole look was approved in Play (21 December 2026). Left to the agent: the tags are unreadable lines for now, the trunk has a big padlock, rubber flaps hang over the chute, and the walls have floor two's posts and beams.
  - The way down: the elevator breaks down again on floor two and the player pays coins to repair it, at a bigger price than the first and with its own short repair scene (settled 21 December 2026, over needing a number of bulb kinds). The scene is the first repair's kneeling shot cut to about 5 seconds: a clunk, a ding and down. That animation stays in use for later repairs for now (settled 21 December 2026). Saves cover floor three before this opens.
  - Built and approved (21 December 2026): the repair costs 250,000 coins, about five minutes after floor two opens in the simulation, and is for sale from the first bulb. The sign reads "It won't go any lower". Teleport keeps working between floors one and two. The third card appears only once floor three is reached; its percentage is upgrades bought. Keys, upgrades, the opened trunk and the paid repair are saved; the luggage on the floor is not.
- **An idea for when the repair scenes are revamped** (the user wants it kept, 21 December 2026): the ride jolts to a stop between floors and the lamp goes out. Through the gap in the doors is a dim hallway with one lit room door, where no floor should be. The light under that door goes out, the motor catches and the ride goes on. Eerie, nothing jumping out. A later floor has to answer it.
- **Two rooms to keep for later** (the user liked them as concepts, 21 December 2026; no floor chosen):
  - *The mountain:* the elevator opens on things heaped to the ceiling. The player walks along the heap and digs in while a chute keeps adding more, so progress shows as a way cleared through the room, toward something hidden behind it. Compare *(the) Gnorp Apologue*'s one huge rock.
  - *The carousel:* things ride past on a belt from one flap to another, and the player bursts them before they leave. Its risk is that a miss feels like a punishment.
- **Floor four, badge machine:** stand on a mat and an old machine stamps a random staff title, shown over your head.
- **First boss, the Night Guard:** a tall, faceless guard with a flashlight. You never attack, and it never hits you, because that would be too violent with a human-like figure. Survive until time runs out: a sweeping beam, freezing while it looks, lights out with a few safe lit spots, and flashing floor sections. Upgrades give more hearts.
- **Restart:** a boss win rescues someone and always sends you back to the top. Permanent upgrades must be strong enough to skip the early floors or make them much faster. Bulbs found stay lit, but their boosts reset.
- **Rebirth tokens** come from beating the same boss again on later runs. Rescued people forget you and sell permanent upgrades for tokens.
- **First rescue, the restocker:** went down for more stock. In the guard's office: "I won't forget this." After the restart, at the machine: "Oh, hi. First day?"
- **Second rescue, the front desk person:** sells upgrades for the whole hotel. Each run they hand you a numbered shift card and greet you as new. The lobby is a full room by then.
- **The lobby** opens to the player after the first boss and holds the five people they rescue. Each stands for a kind of floor: the restocker the beginning floors, the front desk person messages and mail (a telephone switchboard, a mail room with tubes, unclaimed letters), which ties the phone ringing in the opening to the letters in the ending, the electrician electrical rooms and perhaps a boss themed around them, the cook the kitchen, wine and pastry floors, and a guest the general hotel room floors.
- **Upgrade trees:** rare, two or three in the whole game, the first in layer two. Pads on the floor that you step on to buy, costing money or any nearby currency.
- **Deeper activities:** leaking pipes (run to each leak and turn the valve) and laundry. The electrician is another person to rescue.
- **Ending:** the last repairman, who was the last elevator operator, waits at the bottom to be replaced. The letters were for them.

## The agent's reading, to confirm

The first win over each boss restarts the run. Beating that boss again pays tokens and lets you continue down; otherwise layer two could never be reached.

## Proposals, not agreed

- **Layer themes:** 1 staff basement, today. 2 laundry and waterworks, 1970s. 3 kitchen and restaurant, 1950s. 4 guest floors on opening night, 1930s. The elevator looks newer the deeper it goes, and at the bottom the doors open on the same lobby, bright and full of people.
- **Rooms:** layer 2 laundry in steps, pipes, a traveling salesman, the first tree. Layer 3 kitchen in steps, and a wine cellar that ages bottles while you're away. Layer 4 room service, a telephone switchboard, the second tree. One collection per layer. Background is in `C:/Users/easce/Projects/Improvement&Research/notes/incremental-rooms.md`.
- **Bulbs for later generator rooms**, shown to the user but not chosen yet: Kitchen (greenish humming tube), Candle (ballroom, gold, sways as if people danced above), Heartbeat (beats faster as you approach), Cut wire (glows although its wire is cut), Descent (elevator; its filament is an arrow pointing down, brighter on deeper floors), Dark (black glass that dims the lamps around it).
- **Luggage:** some cases carry the last repairman's name tag.
- **Badges** give the luck for rare bulbs and cost only earned currency. The rarest is "The Last Repairman".
- **Night Guard:** an empty ballroom with pillars. A wall clock runs to 6:00 AM, then the guard walks away and the office unlocks. A later upgrade makes the clock faster.
- **Restart:** resets coins, wall upgrades, keys, and bulb boosts. Keeps lit bulbs, badges, tokens, and rescued people. The first win also pays a few tokens, so there is something to buy at once.
- **Restocker sells** double coins, a machine that starts fast, and a head start. **Front desk sells** already repaired floors and more hearts. **Electrician sells** keeping part of the bulb boosts; the user suggested such an upgrade but was not sure.
- **Trees:** pads joined by wires that light up when bought, each lane improving another room.
- **Others to rescue**, not chosen for the lobby's five: night clerk, bellhop, housekeeper.
- **Guests phoning the front desk** with small requests, as a later update.
- Early clues to the last repairman, such as old repairs on each floor.

## Rules to respect

- Roblox [bans simulated gambling](https://about.roblox.com/community-standards), and [selling random items or luck](https://create.roblox.com/docs/production/monetization/paid-random-items) brings extra rules. Keep bulbs and badges payable only with earned currency.
- Aim for a Mild [content rating](https://create.roblox.com/docs/production/promotion/content-maturity): no jumpscares or gore. Checked 20 December 2026 for the earlier brief; re-check before the Night Guard.

## Tried and dropped

- A piston that launches you into the air to collect gears, as floor three: too weak. Roblox trampoline games had faded.
- An upgrade tree in layer one.

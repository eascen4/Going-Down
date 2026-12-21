# Later: after the first build

Nothing here is needed for the first build in `BRIEF.md`. Don't build from it until the user says so.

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
- **Automatic sweeper:** a later upgrade that sweeps floor one's coins for you and sends them down a pipe to the generator room. It costs another currency; which one is still open.
- **Variants of the generator room** come back later, so the game needs a good supply of bulb designs. Not all should be tied to a place.
- **Layers:** going down is going back in time. Each layer is a different part of the hotel and an earlier decade. Boss rooms are bigger than normal floors, still enclosed, and feel very different.
- **Layer one:** vending machine, generator, lost luggage, badge machine, then the Night Guard.
- **The collecting pattern**, the game's most repeated floor: stand in a zone and collect random finds of different rarities. Few upgrades: more finds, rarer finds, more per find. You get the common ones first, and luck from deeper floors brings you back to finish the set.
- **Floor three, lost luggage:** suitcases slide down a chute. You hit them until they burst and the contents fly to you. Bigger trunks and rare golden ones come later.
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
- **Luggage** gives old room keys as a currency. Some cases carry the last repairman's name tag.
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

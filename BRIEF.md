# Going Down (working title)

An incremental game on Roblox with a story. You ride an old hotel's elevator down, floor by floor and back in time, earning money in small detailed rooms and rescuing people who forget you. Written 20 December 2026; replaces the earlier brief.

**Build only the first build below.** Everything after it is in `LATER.md`, so nothing here blocks it.

## Decided by the user

- **Mix:** an incremental first, where each upgrade is satisfying, with a setting and story that make you want to continue. Semi-serious and slightly scary, lighter than *Potato Please*.
- **Place:** an old hotel. The elevator is faded 1930s luxury, the one beautiful thing left. Its doors open onto plain, worn staff rooms with warm lamps against cool walls. *DOORS* is the famous creepy hotel on Roblox, so this one must look different.
- **Rooms:** ordinary rooms of about the same size, detailed, with the right lighting and mood.
- **Loading screen** (settled 21 December 2026): a brass floor dial like the elevator's, whose needle drops from 5 to L as the game loads, a progress bar along the bottom, and the logo in a corner, blinking slowly. "GOING DOWN" stands in for the logo. It hides the opening until its lamps are fully lit, because Roblox fades them in over about a second. Left to the agent: the bottom right corner, the bell when the needle reaches L, and a fade through black. Built in `src/first`; waits for the user's yes on look and feel.
- **Opening:** you start inside the elevator. The doors open for a few seconds on the dark lobby, with an empty front desk. They close, it drops one floor, and jams at the vending machine.
  - Built from the Opus test, with a gentler bump and jam. The user approved it, jam included. It is `src/client/Opening.client.luau`, with its timings in `Balance.opening`. First person with a limited free look, then the normal camera once the first coins land.
  - The machine stands still until then. The server counts from the device's own report that the scene has started, and gives up waiting after 30 seconds.
  - Left to the agent: about 22 seconds in all, the lobby's lamps die one by one, and the picture keeps the lobby's own colors, without the test's gray filter.
- **The lobby** (settled 21 December 2026):
  - One real room, not a stage set. The opening shows it from the elevator, and the player first walks into it after the first boss. Its true size and layout are settled now; only what the elevator sees is finished now.
  - It must hold everyone the player rescues. Five people are planned.
  - Everyone has their own place, themed to them, dark and empty until they are rescued; each rescue lights one up. The restocker has broken vending machines, the front desk person the reception desk with a switchboard and slots full of unclaimed letters, the electrician electrical gear, the cook kitchen things, wine and pastries, and a guest a corner like a hotel room. Every corner of the room is used. The restocker is met at floor one's machine first, as in `LATER.md`, and has their place here after that.
  - The user approved the layout (`Workspace.Lobby`). Left to the agent: 44 by 56 studs, ceiling 16, 40 studs straight above floor one; one person per corner (restocker back left, cook back right, electrician front left, guest front right) and the desk on the right between them. The guest's corner is beside the elevator, so the opening doesn't show it.
  - Seen from the elevator: decrepit and abandoned, with cobwebs, an empty reception counter on the right, and glass doors far off with a storm outside.
  - Start from the Opus test build (`ModelTest/going-down/OpusElevator`, `ReplicatedStorage.Sets.Lobby`), whose room and mood the user preferred. Light and color come from the Astra build (`ModelTest/going-down/AstraElevator`, `Workspace.NightDesk`): cold blue storm light along a wet floor against small warm lamps. Opus's light was too dull.
  - The user approved the light and look. Only the guest's corner, which the opening doesn't show, is still plain. For scripts: lamps carry an `Order` attribute (1 dies first, the desk lamp last). A flash raises `Storm.Night`, `Storm.Lightning`, `Storm.DoorLight`, the `Storm.Bolt` parts and the painted `Paint.Shaft` sheets. Keep `Night` darker than (176, 204, 226), which hides the bolt. The lobby has its own copy of the elevator, dimmed.
  - From the same test: the elevator's jam was a bit too exaggerated.
- **Floor one:** the vending machine shakes by itself and drops coins. You sweep them up by walking near them, like *Depth Incremental*'s worms. Upgrades are on the wall and cost coins.
- **Floor one's room** (settled 20 December 2026):
  - A service room where the elevator drops off deliveries. Someone was halfway through restocking the machine.
  - An average room, neither huge nor cramped: about 40 by 30 studs, ceiling 14. The machine is across from the elevator, so you see it when the doors open.
  - Upgrades on one long wall. Pipes, gauges, and the restocking things on the other. The middle stays clear.
  - Upgrades are physical panels you walk up to. Only blank wall pieces in step 1, no buying.
  - One closed staff door, no window.
  - An open snack crate, a jacket with a name tag on a hook, and a stock list that stops halfway. Nothing spilled or broken. Generic text for now, such as SNACKS; no real names.
  - Light like the boiler room photo: warm hanging lamps, cool walls, dark corners, not an evenly bright room. Every coin on the floor must be visible on a phone. The machine's window must not wash out the snacks.
  - Walls blue-green below and old plaster above, not too blue. Plain gray floor.
  - Stylized but detailed, worn but still working. Not just blocks.
  - The machine is rounded and red, lit inside, with a round sign. The elevator is the one beautiful thing: patterned brass doors in a stepped frame.
  - Normal third-person camera.
  - The old lobbies looked fake and flat: walls blown out white, coins hard to see, text cut off. Avoid all three.
  - Left to the agent: the restocking things sit in a shallow alcove, light shows under the staff door, one lamp dips slightly now and then, the camera zooms out 16 studs at most, the elevator is dim until repaired, and there are five panels with big amber buttons and blank plates until the upgrades are settled. The first view tilts down so the machine shows above the player's head. The jacket and a cap match the machine's red. Roblox draws simpler, flatter light at low graphics levels, even in Studio on Automatic, so the dark corners are shading painted on the walls, floor, and ceiling, not only missing light. Check any light change at levels 1 and 21.
- **Floor one's job** (settled 20 December 2026):
  - The machine shakes by itself and drops coins on the floor. You sweep them up by walking near them.
  - Coins fly to you with a small pop and a number, like the worms. It must feel satisfying, not weak. Golden coins get a bigger burst.
  - Five wall upgrades: more coins per shake, faster shakes, wider pickup reach, coin value, and golden coins as a later one. You walk up to a panel to buy, and see the difference after each one.
  - Sound: a hum, the rattle, a coin sound that stays pleasant when it repeats, and the elevator's bell. Only sounds free to use on Roblox.
  - The elevator shows its repair price. Paying, the opening, and the ride come in step 3.
  - Easy to read on a phone: what you have and what things cost are always on screen.
  - Pacing: first upgrade around 0:30, the repair affordable around 4:00. Prices and timings were left to the agent and checked by simulation.
  - Built by the agent where the user left it open: coin value shows as a taller stack, a golden coin is one big glowing coin worth 10 times; each purchase makes the machine shake at once; the reach shows as a circle on the floor; affordable buttons glow and pulse; a price card at the top right with the coin total, every price, and the repair's progress; a brass-framed sign beside the elevator with the repair price and a bar, and the bell rings once when you can afford it; buying is a Roblox prompt at the panel, shown only within 5 studs so a neighbour's prompt can't take over.
- **Floor two:** a dark room with a dead generator. Stand in a zone and your character cranks it automatically. Cranking gives light bulbs of different rarities. Each type found lights up on the wall, so the room gets brighter. Power makes the vending machine faster.
- **Pace of the first five minutes:** see the table. The user approved the sequence; the times are guesses.

| Time | What happens |
|---|---|
| 0:00 | In the elevator. The doors open on the dark lobby: empty desk, phone ringing |
| 0:08 | The doors close, it drops one floor, shudders, and jams |
| 0:15 | The doors open on the vending machine. It rattles and the first coins drop |
| 0:30 | First upgrade. The next shake drops visibly more |
| 1:00-4:00 | The machine gets wilder and coins cover the floor. The elevator shows its repair price |
| 4:00 | You pay, its lights come back, and you ride down |
| 4:15 | Darkness and a dead generator. You crank it, and the first bulb lights part of the room |

## Still a proposal

Ask the user before building any of these:

- **Sound still to settle:** the elevator's motor and the phone upstairs. The opening uses the test's sounds; the user approved the scene without naming them.
- **Bulbs:** which ones exist and what each boosts. Repeats strengthen that bulb's boost, and the rarest sockets stay visibly dark.
- All names, prices, sizes, timings, and wording, except floor one's, which the user left to the agent.

## References

Starting points, not designs to copy. What to take from each is in `references/README.md`. The favorite is the lighting in `references/6-boiler-room.jpg`.

Coins and floor must be easy to see on a phone: dark corners, not a dark room.

## The first build

Floor one, the elevator ride, and a rougher floor two, for one player. The lobby is built at its true size, but only what the elevator sees is finished; the player walks into it after the first boss.

**It works if, after ten minutes, the user says yes to all three:**

1. Each upgrade feels satisfying.
2. The room feels like a real place, with the right light and mood.
3. I want to go down because I'm curious, not only because the number went up.

**Stop** if two rounds of fixes don't get there, and rethink it with the user instead of adding floors.

**Leave out:** floors three and beyond, the boss, the restart, saving, purchases, leaderboards, multiplayer features, and walking around the lobby.

## Order of work

One step per session. Each ends with the user's yes.

1. **Floor one's room.** Settle the layout and details with the user, then a gray version at real size with real lighting to walk through, then the finished look. *The user approved the layout and size. The finished look is built and waits for their yes.*
2. **Floor one's job.** Coins, pickup, sound, and wall upgrades, until sweeping feels good. *Built and played through by the agent; waits for the user's yes on feel.*
3. **Opening and elevator.** The lobby view, the jam, the repair, and the ride. *The opening is built and approved. The repair and the ride are not built yet.*
4. **Floor two.** The crank, the bulbs, and the faster vending machine.
5. **The ten-minute playtest** against the three questions.

The room is ordinary parts in the place on Roblox (`Workspace.FloorOne`), which is not in git, including the repair sign. Floor one's rules are `src/shared/FloorOne.luau`, its numbers `src/shared/Balance.luau`, and `tests/pacing.test.luau` simulates a player walking the real floor. The old lobby builder is gone. `pressElevator` and the ride timer are kept in the rules, with their tests, for step 3, but nothing in the game calls them yet.

## Risks

- **Two audiences:** story players and incremental players may want different things.
- **Detail against clarity:** too many props can hide coins and slow phones.
- **Copied structure:** many games follow *Depth*. Rooms, story, and feel must make the difference.
- **Scope:** the full idea has about four layers. Nothing after floor two matters if these two floors aren't fun.

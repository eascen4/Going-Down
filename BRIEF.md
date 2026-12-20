# Going Down (working title)

An incremental game on Roblox with a story. You ride an old hotel's elevator down, floor by floor and back in time, earning money in small detailed rooms and rescuing people who forget you. Written 20 December 2026; replaces the earlier brief.

**Build only the first build below.** Everything after it is in `LATER.md`, so nothing here blocks it.

## Decided by the user

- **Mix:** an incremental first, where each upgrade is satisfying, with a setting and story that make you want to continue. Semi-serious and slightly scary, lighter than *Potato Please*.
- **Place:** an old hotel. The elevator is faded 1930s luxury, the one beautiful thing left. Its doors open onto plain, worn staff rooms with warm lamps against cool walls. *DOORS* is the famous creepy hotel on Roblox, so this one must look different.
- **Rooms:** ordinary rooms of about the same size, detailed, with the right lighting and mood.
- **Opening:** you start inside the elevator. The doors open for a few seconds on the dark lobby, with an empty front desk. They close, it drops one floor, and jams at the vending machine.
- **Floor one:** the vending machine shakes by itself and drops coins. You sweep them up by walking near them, like *Depth Incremental*'s worms. Upgrades are on the wall and cost coins.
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

- **Wall upgrades:** more coins per shake, faster shakes, wider pickup reach, coin value, and golden coins a little later. Each changes something you can see.
- **Floor one's details** show that the restocker left mid-job: an open crate of snacks, a jacket and name tag on a hook, a stock list that stops halfway. Pipes and gauges on the walls. The middle of the floor stays clear.
- **Sound:** an electrical hum, the machine's rattle, a coin sound that stays pleasant when repeated, the elevator's bell and motor, and the phone upstairs.
- **Bulbs:** which ones exist and what each boosts. Repeats strengthen that bulb's boost, and the rarest sockets stay visibly dark.
- All names, prices, sizes, timings, and wording.

## References

Starting points, not designs to copy. What to take from each is in `references/README.md`. The favorite is the lighting in `references/6-boiler-room.jpg`.

Coins and floor must be easy to see on a phone: dark corners, not a dark room.

## The first build

Floor one, the elevator ride, and a rougher floor two, for one player. The lobby only needs to look right from inside the elevator for now; it becomes a full room later.

**It works if, after ten minutes, the user says yes to all three:**

1. Each upgrade feels satisfying.
2. The room feels like a real place, with the right light and mood.
3. I want to go down because I'm curious, not only because the number went up.

**Stop** if two rounds of fixes don't get there, and rethink it with the user instead of adding floors.

**Leave out:** floors three and beyond, the boss, the restart, saving, purchases, leaderboards, multiplayer features, and walking around the lobby.

## Order of work

One step per session. Each ends with the user's yes.

1. **Floor one's room.** Settle the layout and details with the user, then a gray version at real size with real lighting to walk through, then the finished look.
2. **Floor one's job.** Coins, pickup, sound, and wall upgrades, until sweeping feels good.
3. **Opening and elevator.** The lobby view, the jam, the repair, and the ride.
4. **Floor two.** The crank, the bulbs, and the faster vending machine.
5. **The ten-minute playtest** against the three questions.

The first attempt's scripts are still here: coin drops, two upgrades, a paid elevator, tests, and `src/server/Room.luau`, which builds the old lobby. Reuse the rules where they fit. The user was disappointed by both lobbies, so replace that room instead of building on it. The place on Roblox is new.

## Risks

- **Two audiences:** story players and incremental players may want different things.
- **Detail against clarity:** too many props can hide coins and slow phones.
- **Copied structure:** many games follow *Depth*. Rooms, story, and feel must make the difference.
- **Scope:** the full idea has about four layers. Nothing after floor two matters if these two floors aren't fun.

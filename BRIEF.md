# Going Down (working title)

An incremental game on Roblox with a story. You ride an old hotel's elevator down, floor by floor and back in time, earning money in small detailed rooms and rescuing people who forget you. Written 20 December 2026; replaces the earlier brief.

**Build only the first build below.** Everything after it is in `LATER.md`, so nothing here blocks it.

## Decided by the user

- **Mix:** an incremental first, where each upgrade is satisfying, with a setting and story that make you want to continue. Semi-serious and scary; nothing is ruled out for being too scary (user, 26 December 2026).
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
  - Everyone has their own place, themed to them, dark and empty until they are rescued; each rescue lights one up. The restocker has broken vending machines, the front desk person the reception desk with a switchboard and slots full of unclaimed letters, the electrician electrical gear, the cook kitchen things, wine and pastries, and a guest a corner like a hotel room. Every corner of the room is used. Everyone rescued, the restocker included, is met here and not on the floors (user, 27 December 2026).
  - The user approved the layout (`Workspace.Lobby`). Left to the agent: 44 by 56 studs, ceiling 16, 40 studs straight above floor one; one person per corner (restocker back left, cook back right, electrician front left, guest front right) and the desk on the right between them. The guest's corner is beside the elevator, so the opening doesn't show it.
  - Seen from the elevator: decrepit and abandoned, with cobwebs, an empty reception counter on the right, and glass doors far off with a storm outside.
  - Start from the Opus test build (`ModelTest/going-down/OpusElevator`, `ReplicatedStorage.Sets.Lobby`), whose room and mood the user preferred. Light and color come from the Astra build (`ModelTest/going-down/AstraElevator`, `Workspace.NightDesk`): cold blue storm light along a wet floor against small warm lamps. Opus's light was too dull.
  - The user approved the light and look. Only the guest's corner, which the opening doesn't show, is still plain. For scripts: lamps carry an `Order` attribute (1 dies first, the desk lamp last). A flash raises `Storm.Night`, `Storm.Lightning`, `Storm.DoorLight`, the `Storm.Bolt` parts and the painted `Paint.Shaft` sheets. Keep `Night` darker than (176, 204, 226), which hides the bolt. The lobby has its own copy of the elevator, dimmed.
  - From the same test: the elevator's jam was a bit too exaggerated.
- **Floor one:** the vending machine shakes by itself and drops coins. You sweep them up by walking near them, like *Depth Incremental*'s worms. Upgrades cost coins.
- **Floor one's room** (revised 21 December 2026):
  - A service room where the elevator drops off deliveries. Someone was halfway through restocking the machine.
  - An average room, neither huge nor cramped: about 50 by 38 studs, ceiling 16 (enlarged from 40 by 30 by 14, 26 December 2026; approved in Play). The machine is across from the elevator, so you see it when the doors open.
  - Coins land in front of the machine, in an area about a fifth smaller than in the old room, and at most 90 lie there (110 before). At 40% smaller, wider reach wasn't worth buying (user, 26 December 2026).
  - Keep the middle clear. Keep the ceiling pipes, cut back the wall pipes and remove the dials and gears.
  - The user approved the clearer layout with the staff noticeboard in Roblox version 11. Keep the three pinned papers on the right wall beside the restocking alcove and the floor beneath it clear.
  - Across rooms, keep sightlines clear and use detail where it helps players read the room. Do not use the original floor one as a template.
  - One closed staff door, no window.
  - An open snack crate, a shirt on a hook, and a stock list that stops halfway. Keep the shirt flat with straight sleeves, a chest pocket and a badge above it. Draw the pocket and badge on the surface. No modeled wrinkles or cuffs. Nothing spilled or broken. Generic text for now, such as SNACKS; no real names.
  - Shallow, round opal-glass lights sit flush against the ceiling with dark, aged metal rims. Keep the player's view clear. Soft amber pools of light, cool walls and dark corners like the boiler room photo. Every coin on the floor must be visible on a phone. The machine's window must not wash out the snacks.
  - Walls blue-green below and old plaster above, not too blue. Plain gray floor.
  - Stylized but detailed, worn but still working. Not just blocks.
  - The first machine should feel a little ominous. Keep its rounded shape, with faded brick-red paint, a warm amber light inside and no sign above it. Use simple snack packets with flat labels. The elevator is the one beautiful thing: patterned brass doors in a stepped frame.
  - Normal third-person camera.
  - The old lobbies looked fake and flat: walls blown out white, coins hard to see, text cut off. Avoid all three.
  - Left to the agent: the restocking things sit in a shallow alcove, light shows under the staff door, one lamp dips slightly now and then, the camera zooms out 16 studs at most, and the elevator is dim until repaired. The first view tilts down so the machine shows above the player's head. The shirt and a cap match the machine's red. Roblox draws simpler, flatter light at low graphics levels, even in Studio on Automatic, so the dark corners are shading painted on the walls, floor, and ceiling, not only missing light. Check any light change at levels 1 and 21.
- **Floor one's job** (settled 20 December 2026):
  - The machine shakes by itself and drops coins on the floor. You sweep them up by walking near them.
  - Coins fly to you with a small pop and a number, like the worms. It must feel satisfying, not weak. Golden coins get a bigger burst.
  - Five upgrades: more coins per shake, faster shakes, wider pickup reach, coin value, and golden coins as a later one. Each purchase should make a visible difference.
  - Replace the physical panels with two flat, clickable boards on the left wall as you enter from the elevator. Facing the wall, group upgrades by starting price. The left board, **Collection**, has More coins, Faster shakes and Wider reach. The right board, **Coin value**, has Coin value and Golden coins. Keep this order as prices change.
  - Players can click or tap either board from anywhere inside floor one's room, including the restocking alcove. No need to approach the wall.
  - Sound: a hum, the rattle, a coin sound that stays pleasant when it repeats, and the elevator's bell. Only sounds free to use on Roblox.
  - The elevator shows its repair price. Paying, the opening, and the ride come in step 3.
  - Keep the player's coin total visible on screen and easy to read on a phone. Show upgrade prices on the wall and the repair price at the elevator.
  - Pacing: first upgrade around 0:30, the repair affordable around 4:00. Prices and timings were left to the agent and checked by simulation.
  - Built by the agent where the user left it open: coin value shows as a taller stack, a golden coin is one big glowing coin worth 10 times; each purchase makes the machine shake at once; the reach shows as a circle on the floor; a brass-framed sign beside the elevator with the repair price and a bar, and the bell rings once when you can afford it.
- **First repair cutscene** (21 December 2026):
  - Hold the interaction button beside the elevator to pay for the repair. Releasing early cancels without spending coins.
  - Allow about 11 seconds from payment to arrival the first time a floor is repaired. After Play feedback, try 3 seconds on the repair, 2 on the shake and reaction, then 6 in first person for the doors closing and the descent.
  - On payment, cut straight to the player already kneeling inside the elevator and working on the repair. Skip the walk in. Match the user's reference from the service room, looking straight into the open elevator. Keep the full brass doorway, sunburst, threshold and the sign and call button on the left in frame.
  - The player is down on one knee, the other foot planted in front, working on something in the panel that the camera can't see. When the elevator shakes, the player flinches slightly, gets to their feet quickly and looks around. Keep the surprise understated.
  - When the repair takes, a heavy clunk and a short metallic rattle accompany the shake. The motor starts up, followed by a clear elevator ding.
  - As the player turns their head toward the open doors, cut directly to first person looking out into the service room. The doors close, then the elevator descends to floor two.
  - The repaired elevator descends smoothly, with a gentle vibration and a steady motor hum. Keep the lights steady and leave out the creaks so the player can feel the repair worked.
  - For step 3, end at arrival with the doors closed. The reveal waits for floor two in step 4.
- **New models, animations and cutscenes for floors one to three and the lobby** (user, 27 December 2026): everything in the showcase goes into the game: the elevator, vending machine, generator, bulbs, luggage and its room, coins, keys and belongings, the lobby's main pieces, floor one's doors, lamps and boards, the character animations, and the new opening, elevator repairs and gate scene. They live in `Assets/GoingDown/`, each with a `card.json` that lists what changed; `showcase/index.html` shows them beside the old ones.
  - Two corrections before their scenes go in. The opening: much less camera movement, so you always know what is going on. The later repair: no tap on the elevator, and the shots before and after it become one, so it has two shots instead of four.
  - `showcase/check/report.md` says what each model needs and in which order to bring them in. Not part of this: the extra ride between floors with a hallway, which was only an idea.
  - In the game since 27 December 2026: its models and what moves on them, on floors one to four and in the lobby. The user approved them in Play the same day. The character animations are built and the user approved them in Play the same day: other players see them too, including their wrenches and a generator that turns silently, the player walks up to the button or lock by themselves while paying, and a caught badge stays in the hand for a moment. A body does one movement at a time, by the order in `src/client/Bodies.luau`; only `Skeleton.luau` turns joints for them. `scripts/moves.py` turns the assets' recorded motion into `src/client/moves/`; `Assets/GoingDown/uploads.json` lists the Roblox ids.
  - The new opening, both elevator repairs, the gate scene and the elevator doors' motion are built, and the user approved them in Play (27 December 2026). `scripts/shots.py` packs the approved films into `src/client/shots/`, so change the film, not the numbers. All of it is in the saved place since version 47, with the gate scene's broom and key in `ReplicatedStorage.SceneProps`, which `scripts/scene-props.luau` made.
    - Left to the agent: a small dial inside every elevator over the doors, with the needle's rest on each floor; the lock's bolt slides back when the key turns; the player stands a little left of the lock as they push the new gate, because its lock plate is where the film's hand was; close views go up for tall avatars. The gate scene takes 36 seconds.
  - **Sound of the gate scene: nearly silent** (user, 27 December 2026, over a low hum that builds, or the waltz slow and broken): only the player's steps, the key, and the broom somewhere in the dark, then a very loud slam. Astra made the final sound and light of the opening, both repairs and the gate scene, and the user approved them in Play (27 December 2026). Each scene is one recording. Both are in the saved place since version 48.
- **Background music** (user, 27 December 2026): the game is a little too silent, because only the boss fights have music. The rest of the game gets background music too, different in each layer. What it sounds like is being settled in its own thread.
  - **After hearing it in Play** (user, 27 December 2026): the music is far too sparse, and the piano sounds like it plays random notes. It should be a little more continuous. The volume and the button are fine. This replaces the gaps and the shuffled phrases below; The user chose "Rolling" from three new composed sketches (27 December 2026, over a piano alone with a slow song, or long chords carrying the tune): a falling tune over a steady ripple of lower notes, looping. Its piano was too harsh and the whole a little too basic, so of three softer versions the user chose "In the back" (27 December 2026, over a softer piano in the lead, or a piano and a reed sharing the tune): long, warm chords and a quiet bass carry the music, and the piano is half hidden among them. The sketches are in `sketches-2/` and `sketches-3/` of the same folder. The versions for all four floors, one looping piece of about three minutes each, and the ghost's second piano are approved by ear from previews (user, 28 December 2026); they are in `final-2/`. Layer one is the only layer with a piece per floor (see LATER.md). The rest below still holds, with these changes: nothing pauses or comes in a random order, the waltz comes once in each loop, and each visit starts at another place in the piece.
  - **Layer one: sparse night-shift music** (user, 27 December 2026, over a steady, cozy groove, or a dark drone without a melody): a few slow, soft notes on a worn electric piano over a warm, low tone. A short phrase, then about 10 seconds of only the room, then a different phrase. Calm, a little lonely, slightly off. Chosen by ear from three sketches (user, 27 December 2026): the tune of sketch 3 with the shorter gaps of sketch 2. They and the brief are in `Assets/GoingDown/background-music/layer-one/`.
  - **It has no source in the room** (user, 27 December 2026, over an old radio on a shelf, or the hotel's ceiling speakers): it is just there, as in a film, and equally clear everywhere on the floor.
  - **One piece that changes on each of layer one's four floors** (user, 27 December 2026, over a separate piece for each floor, or the same music on all four): the same tune and piano, stranger the further down. Floor one is the plain, calm version; floor two is lower and emptier, with fewer notes; floor three adds a second soft instrument; floor four is a little more off, with some notes slightly out of tune.
  - **It hints at the bosses' waltz, more on each floor** (user, 27 December 2026, over no hint at all, or the background music being the waltz itself): nothing on floor one. On floor two a phrase now and then ends on two or three of its notes, very slowly. By floor four almost its whole first line is heard, broken off before the end. The hints stay rare, so the waltz isn't worn out before the Night Guard.
  - **In the elevator it fades away, and the new floor starts fresh** (user, 27 December 2026, over carrying on and changing on the way, or the elevator having its own 1930s tune): as the doors close the piano fades and only the motor is heard. On the new floor there are a few seconds of just the room, then its first notes. Each visit starts with a different phrase, because players jump between floors often.
  - **Scenes keep their own sound, and the music stays away after a scare** (user, 27 December 2026, over always coming back the same way, or breaking off in the middle of a phrase): it fades out as any scene starts and returns a few seconds after a normal one, such as a repair. After the gate scene it doesn't come back on floor three until the player has left in the elevator.
  - **While you roll badges on floor four the piano plays on, more quietly** (user, 27 December 2026, over waiting until about 10 seconds after the last roll). The machine and its music box notes stay on top, and the piano is written to fit them so they don't clash.
  - **On floor one a second piano joins in once the ghost sweeps there** (user, 27 December 2026, over the ghost humming when you stand near it, or nothing changing): the calm piano plays as before, but now and then a second, fainter one answers with the same phrase, clearly a little late: a pale copy, one step behind, like the ghost.
  - **No new room sounds** (user, 27 December 2026: "B or C", to keep the scope down, over a quiet sound for each room plus rare small ones; the agent took C, only the music, over B, a quiet steady sound for each room): the rooms keep the sounds they have, such as the vending machine's hum. The music's low tone plays on through the gaps, so they aren't silent; check by ear in the sketches.
  - **A small music button** (user, 27 December 2026, over a settings menu with sliders, or no button): a note icon in a corner. A tap fades the music out, another brings it back, and the game remembers the choice for the next visit. It controls the boss music too; everything else keeps its sound. Left to the agent: it only silences the boss music and never stops it, because the fight is timed to it.
  - Built, waiting for the user's test in Play (28 December 2026): `src/shared/Tune.luau` decides when the music comes in and how loud, `src/client/Music.client.luau` plays it and has the button, the numbers are in `Balance.music`. Left to the agent: the button sits left of the coin total; music starts 3 seconds after the doors open; Teleport's ride takes only a second, so there the old floor's music dies away faster; the volume is as loud as the first music, which the user approved. The lobby has no music yet, and on later runs, where the gate opens without its scene, floor three's music plays on. The scenes with the Night Guard keep their own sound, also the waltz in them.
- **Fast travel between floors** (being settled, 21 December 2026):
  - Icon buttons on the left side of the screen, in the middle. One, Teleport, opens a menu of floors to travel to. The user's references are *Depth Incremental*'s side buttons and Teleport menu.
  - Teleport is the only button for now. Add others when a feature needs one.
  - The button first appears on floor two, a few seconds after the player's first crank, popping in with a soft bell. The dark reveal stays free of new buttons. Both floors are open from then on.
  - Side buttons are the bare icon with a strong outline and its name below, with no tile or background, so they don't look like phone apps.
  - Look: that menu's layout with big picture cards, made from the hotel: dark wood, brass and the machine's red, and an elevator with a floor dial as the Teleport icon. More serious and less bright than the references. Widen the palette beyond yellow brass: deep red and the walls' blue-green, with brass as trim (user, 21 December 2026).
  - Each floor's card has a blurred screenshot of the most recognizable thing on that floor, its name, and how complete it is, such as "45% complete": the share of upgrade levels bought on floor one, and of bulbs found on floor two. The floor you are on also says "You are here".
  - Choosing a floor slides elevator doors (deep red panels, brass trim, blue-green diamonds) shut across the screen from wherever you stand, with a short hum and a ding, then they open on the other floor. About one second. You stand just outside that floor's elevator, facing the room, so on floor one the whole pile of coins is in view.
  - Walking into the elevator on either floor also opens the menu, once Teleport is earned (user, 21 December 2026). Left to the agent: walking out closes it, and if you close it yourself it stays closed until you walk in again.
  - `T` opens the menu on a keyboard (`Y` on a controller), and the button shows a small `T` while a keyboard is in use. You can walk while it is open. The floors sit under "Layer One", with no hint of a third. The floor you are on is dimmed and can't be chosen. Dying brings you back at the elevator of the floor you were on.
  - Built, waiting for the user's yes: the look, the doors and the trip. Rules in `src/shared/Travel.luau`, screen in `src/client/Travel.client.luau`, floors and timings in `Balance.floors` and `Balance.travel`. The camera lands close behind the player, because the car's chandelier would hide the coins, and eases back as they walk.
  - Connected to floor two: its landing spot, its percent (bulbs found), the button after the first bulb, and floor one's elevator doors opening again after the ride. All four cards have their pictures (27 December 2026): the vending machine, the generator under its bulbs, a pile of suitcases and the badge machine's eye. The user approved them in Play. They and the script that makes them are in `Assets/GoingDown/teleport-pictures/`.
- **Upgrade UI across all rooms:** at most three upgrades per board. Split larger groups across boards. Use the approved dark hotel directory style with cream lettering, fine brass lines, simple line icons and amber accents. Keep purchase feedback restrained. Give each upgrade a column with its name, level, icon, current and next effect, and a price button aligned with its neighbours.
- **Floor two:** a dark room with a dead generator. Stand in a zone and your character cranks it automatically. Cranking gives light bulbs of different rarities. Each type found lights up on the wall, so the room gets brighter. Each bulb makes floor one's coins worth more.
  - While the player is downstairs, floor one's coins pile up. They go back to a floor buried in coins and sweep it. Extra coins merge into bigger, more valuable heaps once the floor is full (settled 21 December 2026).
  - Bulbs raise two things: floor one's coin value and luck. Common bulbs add a little, rare ones a lot. Luck means better odds of rare bulbs, and of golden coins on floor one. This replaces both the faster vending machine and the separate first-find bonuses. The first of each type also lights its socket (settled 21 December 2026).
  - Each kind has a limit, smaller for rarer bulbs, so nobody gains from staying in the room (user, 21 December 2026). Left to the agent: 25, 20, 15, 10, 5 and 3 from common to rarest, approved with the whole room finished in about 6 to 8 minutes. Since 26 December 2026 only the first four kinds fill up that fast (see the rarity scale below). Extra bulbs still come out, dim and marked MAX, and add nothing. Approved in Play.
  - Bulbs are a mix: some come from places around the hotel, some are strange, and not all of them are tied to a place (settled 21 December 2026).
  - The first room's six bulbs, common to rarest: Service (plain, warm), Frosted (milky globe, soft light), Switchboard (tiny, red, blinks like an unanswered call; fairly easy to find, so something odd shows early), Moth (a moth's shadow circles inside, with no moth), Guard's (cold white, one narrow beam), Window (a tiny lit room inside that is not this one, with someone standing in it) (settled 21 December 2026).
  - Its upgrades are more finds, rarer finds and more per find, on one board, paid with coins from floor one. After a minute or so of cranking, the first trip back up should pay for at least one upgrade, ideally two (settled 21 December 2026).
  - Layout (approved): a bit bigger than floor one, 45 by 58 studs inside, ceiling 22 (enlarged from 36 by 46 by 20, 26 December 2026; approved in Play). The generator stands in the center of the room, and all six sockets are in a row on the back wall, across from the elevator. The player can crank from anywhere around the generator; a marked line on the floor shows the area, widened after Play to 21 by 16 studs. There is a handle on every side, all turning together, and the character turns the nearest one. The upgrade board is on the left wall (settled 21 December 2026).
  - On arrival it is nearly black. The elevator's warm light falls across the floor and catches the generator, so its doors stay open. The six sockets catch a faint glint. Left to the agent: each new bulb also reaches farther toward the elevator, until the full set lights the whole room (settled 21 December 2026).
  - Built and approved in Play, saved as Roblox version 18: the crank, the six bulbs, their light, and what they add. Left to the agent: a bulb about every 4 seconds, the first after 3. The player stands still inside the line to crank, and steps up to the nearest handle; the right hand holds it. Dying brings you back beside floor two's elevator. Rules in `src/shared/FloorTwo.luau`, numbers in `Balance.floorTwo`, screen in `src/client/Generator.client.luau`, room in `Workspace.FloorTwo`. The bulbs are still plain balls of light. They stay real bulb size, about 1 to 2 studs, not enlarged to show their details (user, 21 December 2026).
  - The board, "Generator" (settled 21 December 2026): Faster crank (a bulb every 4, 3, 2.2, 1.6 seconds; 2,500, 8,000, 22,000 coins), Rarer bulbs (bulb luck times 1, 1.5, 2.25, 3.5; 4,000, 12,000, 30,000) and More bulbs (1, 2, 3, 4 at a time; 7,000, 18,000, 45,000). A purchase shows in the action, not on the machine: the handles spin faster, several bulbs burst out together, and rarer bulbs flash brighter and sound deeper. The player can buy from anywhere in the room. In simulation a minute of cranking pays for two on the first trip up, or one without golden coins. Left to the agent: the board stays dark until the first bulb, and each purchase brings the next bulbs at once. Approved in Play, saved as Roblox version 19.
  - A list of the bulbs floats above the generator as plain text, not a sign, always facing the player: each bulb's name, odds and how many you have, with the coin and luck boosts below, like *Depth Incremental*'s Stone Fossils. A bulb not yet found shows "? ? ?" and its odds. The ceiling is 6 studs higher to make room (settled 21 December 2026). Left to the agent: the odds are the current ones, so they improve with luck and Rarer bulbs, and the list stays dark until the first bulb. Built in `src/client/BulbList.client.luau`, approved in Play and saved as version 19.
- **Rarity scale on floors one and two** (user, 26 December 2026; the whole game's scale is in `LATER.md`):
  - Golden coins are 2, 4 and 6% before luck, for 120, 240 and 400 coins. On reaching the Night Guard about 1 in 5 is golden.
  - Bulbs before luck: Service common, Frosted 1 in 4, Switchboard 1 in 8, Moth 1 in 120, Guard's 1 in 8,000, Window 1 in 500,000. The rule is in `src/shared/Luck.luau`, for badges too: checked from the rarest down, luck divides the number, and no kind takes more than half of what gets to it, so common ones can always be found.
  - The second repair costs 60,000. In simulation: first repair about 4:18, second about 6 minutes after floor two opens, four kinds full about 7, the Guard's bulb after about 9 minutes of cranking (22 for the unlucky), the Window bulb after some 4 hours without layer two's luck.
  - The balancing is the agent's to look after. Some things may take a little long, but not excessively (user, 26 December 2026).
  - The Window bulb's dark socket does nothing special: the dark glass and the "? ? ?" with its long odds speak for themselves (user, 26 December 2026, over a half-second glimpse of someone in a lit window, or the moth's shadow settling on it). Nothing may say "come back later".
  - The room's light stays as it is: with four bulbs it is readable, and the end near the elevator stays dark (the agent's advice, shown in pictures).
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

- **Sound still to settle:** the spark crackle at the jam in the opening. Astra chose its motor and phone sounds, and the user approved them (27 December 2026).
- **Bulbs:** how much coin value and luck each adds. First-try numbers are in `Balance.floorTwo` for the user to judge in Play. The rarest sockets stay visibly dark.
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

1. **Floor one's room.** The user approved the revised layout, lighting, machine, snacks and uniform in Roblox version 13. Use this version as the reference for later rooms.
2. **Floor one's job.** Coins, pickup, sound, and clickable upgrades, until sweeping feels good. *With room-wide buying, the typical simulation averages 30 seconds to the first upgrade and 4:03 to afford repair. The user still needs to judge readability and feel in Play.*
3. **Opening and elevator.** The lobby view, the jam, the repair, and the ride. *The opening is built and approved. The repair and ride are built through the closed-door arrival and await the user's Play feedback.*
4. **Floor two.** The crank, the bulbs, and the coin value and luck they add. *The layout, crank and bulbs are approved. The upgrade board, the bulb list and the bulb limits are approved too. The user put off the detailed bulbs and props to a later pass, so the plain shapes stay for the playtest.*
5. **The ten-minute playtest** against the three questions. *Passed: the user said yes to all three (21 December 2026). The first build is done; agree with the user on what comes next before building from `LATER.md`.*

The room is ordinary parts in the place on Roblox (`Workspace.FloorOne`), which is not in git, including the repair sign. Floor one's rules are `src/shared/FloorOne.luau`, its numbers `src/shared/Balance.luau`, and `tests/pacing.test.luau` simulates a player walking the real floor. The old lobby builder is gone. The server checks the hold, distance and payment. The agent chose a one-second hold on the call button. `Opening.client.luau` reuses the car for the repair and simulates descent in place. `RepairPose.luau` poses the player's avatar.

## Risks

- **Two audiences:** story players and incremental players may want different things.
- **Detail against clarity:** too many props can hide coins and slow phones.
- **Copied structure:** many games follow *Depth*. Rooms, story, and feel must make the difference.
- **Scope:** the full idea has six layers. Nothing after floor two matters if these two floors aren't fun.

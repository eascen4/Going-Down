# Punch clock

Model one reusable wall clock for Going Down in Blender. Call it `PunchClock`. Workers stamp their cards in it. The same clock hangs on every floor of layer one, an hour later each time: 2:00, 3:00, 4:00 and 5:00. It quietly leads up to the giant clock of the layer's boss.

Match the **middle clock, B**, in [concepts.png](concepts.png).

- A dark wooden case with a worn, stepped edge. At the top, a large cream dial with twelve plain numerals, dark hands and a thin brass rim.
- Below the dial, a dark metal plate with a card slot, one paper card sticking out, and a small brass push plate marked PUNCH IN.
- 2.8 wide, 4.8 tall and about 0.6 deep, with a dial about 2.3 across. That is a bit larger than life, so the hour reads from the far end of a 50-stud room on a phone.
- Worn but still in use. Stylized and detailed, with soft bevels and real thickness, not just blocks. Chips and scratches are few and believable.
- It must not outshine the elevator, which is the one beautiful thing: brass only on the rim and the push plate, and dulled.
- Leave out gears, a pendulum, real names or brands, lights and glow.

## How to build it

- Blender 5.3 is at `C:/Program Files/Blender Foundation/Blender 5.3/blender.exe`, not on the PATH. Run it without a window: `blender -b --python assets/punch-clock/build.py`. The script starts from an empty scene and makes everything, so a fix is a change to the script.
- One Blender unit is one stud. The back of the case lies flat against the wall, its middle at the origin. Up is +Z and the front faces -Y.
- `HourHand` and `MinuteHand` are separate objects, with their origins at the middle of the dial and both pointing at 12. The game turns the hour hand. Join the rest into a few objects by material.
- At most 4,000 triangles in all, because it hangs on every floor and phones draw it. No loose, hidden or overlapping faces.
- Color comes from one shared texture of at most 1024 by 1024, embedded in the export, with the numerals and PUNCH IN in it. Use a free font and name it in the script. Roblox ignores Blender's procedural materials, so bake or paint anything that must survive.

## What to hand back

All in `assets/punch-clock/`: `build.py`, `PunchClock.blend` to open and look at, `PunchClock.glb` for Studio, and pictures in `renders/`: front, side, three-quarter and close-up at 2:00, the front at 5:00, and one from about 45 studs away with a 70-degree view. Light them with one dim warm lamp from above against a dull gray plaster wall with a dark green lower half, like the room.

Check the exported GLB by importing it into an empty scene: sizes, triangle count, texture, hand origins, and that 2:00 points up and to the right from the front. Stay out of Studio. The thread with the room window imports it.

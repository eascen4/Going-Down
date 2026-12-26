# Punch clock

Build one reusable wall clock for Going Down. Call it `PunchClock`. Workers stamp their cards in it. The same clock hangs on every floor of layer one, an hour later each time: 2:00, 3:00, 4:00 and 5:00. It quietly leads up to the giant clock of the layer's boss.

Match the **middle clock, B**, in [concepts.png](concepts.png).

- A dark wooden case with a worn, stepped edge. At the top, a large cream dial with twelve plain numerals, dark hands and a thin brass rim.
- Below the dial, a dark metal plate with a card slot, one paper card sticking out, and a small brass push plate marked PUNCH IN.
- About 2.8 studs wide, 4.8 tall and 0.6 deep, with a dial about 2.3 across. That is a bit larger than life, so the hour reads from the far end of a 50-stud room.
- Worn but still in use: stylized and detailed, not just blocks. It must not outshine the elevator, which is the one beautiful thing.
- Leave out gears, a pendulum, real names or brands, lights, and any glow. It hangs in dim warm light and must read there without one.

## How to build it

- Write `assets/punch-clock/build.luau`: a Luau chunk that returns `function(hour: number): Model`. The room is changed by another thread, which runs this file there, so it must build the whole clock without anything else from the place.
- Pivot at the middle of the back, facing along the pivot's look direction. Every part anchored, with collision, touch and queries off.
- Ordinary parts and surface text and drawings. No uploaded meshes or images. Keep the part count low, because phones draw it on every floor.
- Name the hands `HourHand` and `MinuteHand`. A whole hour points the minute hand at 12. Check that the hands aren't mirrored: seen from the front, 2:00 is up and to the right.
- Work in your own Studio window, opened without `-Room`. Hang the clock on floor one's back wall between the staff door and the machine, with its middle at (-6.3, 6, -30) facing the elevator, to judge it in place. Never save the place from there.

Check graphics levels 1 and 21, close up and from the elevator. Then leave the window in Edit with the clock in place.

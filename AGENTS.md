# Going Down

Solo Roblox incremental for players who like a mystery. Follow BRIEF.md's test and order of work. Its “Leave out” list is firm.

## Verification

- One test: `luau tests/runtime.test.luau`. Everything: `pwsh -File scripts/verify.ps1`.
- For bugs, reproduce with a failing test first. Never weaken, skip or delete tests to pass. Flag suspect expectations.
- Run affected tests while working and the full check before finishing. Report results and gaps.
- Don't run simulations unless the user asks (user, 26 December 2026). The full check leaves out `tests/pacing.test.luau`, which is one; `-Simulate` adds it. Report it as not run.
- Run one Studio Play pass per feature for errors. The user judges feel and appearance in Play.
- **Can a player tell?** Before handing over a scene, effect or view, list what the player must notice at each key moment. Look for exactly that in pictures from the real player camera, in a normal run and from a second player position. Write what a stranger would see. If they couldn't tell, fix it first.
- Motion can't be judged from stills. Say so, and name the one or two movements the user should judge.

## Working together

- Keep each change to one purpose. No subagents, except as described under Assets and models and under Sound and lighting.
- Keep each thread on its topic (user, 26 December 2026). When the conversation turns to separate work, save what was decided, commit it, start a new top-level T3 thread in its own worktree with what it needs to know, give the user the link, and return to the topic. A quick question or a small note doesn't need one.
- Explain Roblox concepts briefly as they arise. Agree on larger changes and edge cases, then show failing tests before implementation.
- The user designs this game; you interview. Before building a room, feature or prop, settle what is theirs: main mechanics, who appears and how they are filmed, names, room size and overall look. First ask if they have a picture or reference in mind. Then one question at a time: two or three contrasting options with a weak point each, your pick and why, and pictures when it is about looks. Follow up on vague answers.
- Decide placement, small props, timings, minor sounds (Astra picks these) and small technical choices yourself, and list them in the handover.
- BRIEF.md separates what the user decided from proposals. Apart from those small choices, never build a proposal, or fill a gap that changes what the player sees or does, without a yes.
- After each answer, move what was agreed to BRIEF.md's decided list (LATER.md for anything past the first build), with every detail the user gave about it, including in earlier messages. Reread it before building and tick off each detail in the handover.
- Settle a thread you started, such as an Astra one, once its result is checked and you need nothing more from it (user, 26 December 2026). Settle only threads you started.
- Before building a rule, such as what a reset keeps, show the user a short list of what the player will see, one line for each thing, and wait for their yes (user, 27 December 2026). For example: "Bulbs: still glowing, amount 1, boost on, list visible right away."
- Show work early and stop for feedback: layout first, then light and look, then feel.
- **Cutscenes:** settle the shots together as one storyboard with seconds per shot and a picture of every shot beside its text, so the user never has to imagine one (user, 27 December 2026): a frame from the real room and camera where it exists, otherwise a sketch. For a scene over about 10 seconds, also show those pictures as a rough video at their real length before building it (user, 27 December 2026). Animate in Blender, then show a video. Question any shot that is under two seconds, moves the camera more than once, or shows nothing new.
- Inspect the Studio scene before editing it. The world lives in a private place on Roblox (Going Down, place ID 122839479902519), never in this repo: open it from Roblox, save it there after each finished piece, and don't create .rbxl files here. Its Version History is the backup. Rojo only maps scripts.

## Threads and Studio windows

Several threads can work at once. Each has its own worktree and its own Studio window, so the user can test one while the others work.

1. **Worktree:** T3 starts new threads in one. If yours is in the main folder and another thread is active, move with `t3_worktree_handoff` before editing.
2. **Window:** when you first need Studio, run `pwsh -File scripts/studio-window.ps1 open`. Find the new `studio_id` with `list_roblox_studios`, then use the script's `name` action with a title the user will recognize, such as "Elevator repair". Use only that window; `list` finds it again. Never play, edit, save or close another thread's window.
3. **Scripts:** copy them from your worktree into your window in Edit, and check that they match.
4. **Room:** only one thread at a time changes the room; name its window with `-Room` as soon as it opens. A window opened for scripts has an aging copy of the room, so never turn it into the room window; open a fresh one. If the script refuses, tell the user which window has the room. Only that window saves the place.
5. **Handing over a test:** stop Play and leave the window in Edit, ready for the user to press Play. If the feature comes later than the opening, set the number attribute `TestCoins` on Workspace: Play then skips the opening and starts with that many coins. Add `TestFloor` (2, 3 or 4) to start on that floor, or 0 for the lobby after a first win with `TestTokens` tokens and those coins, and `TestKeys` for floor three's keys. `TestFloor` 4 with `TestBadges` 5, `TestBoss` and `TestEnding` starts just before the Night Guard is beaten. `TestAway` alone starts as a returning player with the sweeper, gone for that many minutes. When coins aren't enough to reach a new milestone, extend this start as part of building it. The playtest panel (P in Play, started with the Playtest button in Plugins) jumps to the same kinds of moments and takes notes; add a jump to `src/shared/Moments.luau` for each new floor. After the user has tested, read their notes with `pwsh -File scripts/playtest-notes.ps1`. End your message with the window's name and what to try. Leave the window alone until the user replies.
6. **Finishing, once the user approves:** commit, merge the latest `floor-one-opus` into your branch, run the full check, and push the result to `floor-one-opus`; new threads start from there. Then get it into the place:
   - Room window: copy in the merged scripts, remove every `Test…` attribute, play once from the real beginning, and save.
   - Any other window: its room may be out of date, so never save it. If no room window is open, open a fresh one with `-Room` and do the same there. Otherwise leave it to that thread and tell the user.

## Usage

- Run `pwsh -File scripts/usage.ps1` before launching threads, and look at the week as well as the 5-hour window. Ask the user only if it fails. Run one high-effort Astra thread at a time, and start none above about 80%.
- Start only as many Claude threads as can finish in the usage window: about three big ones in a fresh window (six until 3 January 2027).
- Save results to files as they appear. After a stop of over an hour, continue a long thread in a new one that reads those files, unless it was nearly done.

## Tools on this computer

- **Blender:** `C:/Program Files/Blender Foundation/Blender 5.3/blender.exe` (not on the PATH).
- **ffmpeg:** not installed; it comes with a Python package, in a cache folder that can change. Get its path with `uv run --no-project --with imageio-ffmpeg python -c "import imageio_ffmpeg as f; print(f.get_ffmpeg_exe())"`.
- **Python with images:** `uv run --no-project --with pillow --with numpy python`.
- Restore a minimized Studio window before capturing it.

## Assets and models

### Where assets go

Assets live outside every project, in `C:/Users/easce/Projects/Roblox/Assets/<project>/<asset>/` (user, 26 December 2026). `<project>` is the game's own folder: this one is `GoingDown`, so the punch clock is in `Assets/GoingDown/punch-clock/`. Never put one game's assets in another's folder.

- That covers models, textures, sounds, pictures and exports, and what makes them: the brief, the approved picture and the build script. Work on them there, not in a worktree.
- Never commit or push them. `/assets/` is ignored in the repo; don't force anything in.
- Upload to Roblox from there. It is the one folder to approve under Studio's MCP Permissions.
- All threads share it and it has no history: change only your own asset's folder, and don't delete or overwrite another's.

### Making a model

Models that are important or used in many places are made in Blender, by a separate thread with Astra, then sent to Studio (user, 26 December 2026). Don't build them from Studio parts. Simple one-off props you build yourself in Studio. Animations made in Blender are Astra's too. If Astra is not available, see Astra's fallback.

1. Settle the look with the user first. Then write `brief.md` in the asset's folder, with the approved picture beside it. `Assets/GoingDown/punch-clock/brief.md` is an example. Before it goes to another thread, tell the user in two or three lines what will be made and how, such as "a normal Roblox avatar in a uniform".
2. Start the thread with `t3_thread_launch`: the newest Astra model, its own worktree from `origin/floor-one-opus`, and `notifyOnCompletion` so its result comes back to you. Give it the full path of the asset's folder, to read the brief and save everything there. Choose the reasoning level by difficulty: medium for a prop, high for anything that moves or that a character holds, higher only for something like a boss.
3. The Astra thread works only in Blender, without a window, from a script that builds everything. It hands back the script, the `.blend`, a `.glb` and pictures. It never opens Studio.
4. Check the result against the brief yourself and send corrections to that thread. Then show the user the pictures and the `.blend`, and wait for their yes to the look. Uploading models made for this game needs no separate yes (user, 26 December 2026), but an upload is permanent, so upload each version once.
5. The thread with the room window uploads the `.glb`, following Studio's `rbx-import-asset` skill, and checks its size, turn and colors there. The user gives the final yes in Play.

## Sound and lighting

Astra is in charge of both, because that model can hear and make audio (user, 26 December 2026). If Astra is not available, see Astra's fallback. Other threads don't choose final sounds or light a scene: they use stand-ins and call Astra in once the timing or the layout has settled.

1. Settle the mood with the user, tell them what will be made as under Making a model, step 1, then push the work it needs. The brief says what happens on screen and when, in seconds, and how it should feel, and lists the stand-ins. A thread on something else keeps its own topic and waits for the result.
2. Start the thread as under Making a model, step 2: medium reasoning for a few sounds, high for a scene or a room's light.
3. **Sound:** Astra listens to each sound before handing it over, alone and in order with the others. It may make sounds or take ones that are free to use on Roblox, and `src/client/Sounds.luau` stays the one list of them.
   - **Never print a sound file into the chat**, as base64 or any other text (user, 28 December 2026: a thread did this and used up the whole limit three times). Printed text isn't hearing, and it fills the thread's memory, so the thread forgets and starts over. Listen only through a tool that really takes audio. Without one, measure the files in a script that prints a few lines, and say that nobody has listened.
   - **Hand over first:** send the files as soon as they are made and measured, then check further. After a restart or a compaction, look at what is already in the folder before doing anything again.
   - Put both rules in every sound brief. Don't ask for "listen to every file whole".
4. **Lighting:** light made by a script is changed in the Astra thread's own Studio window. Light saved in the room follows the rule of one room window.
5. Check the result in Play, then point the user to what to hear or look at. They give the final yes.

## Astra's fallback

When Astra is not available, for example past its usage limit, the newest Opus model does whatever is Astra's: models, animations, lighting and sound (user, 26 December 2026). It works in the same way, in a separate thread, and takes over unfinished work from the Astra thread's folder or worktree. Opus can't hear, so it says which sounds nobody has listened to.

## Rules for new code

- Keep costs and timings in one table. Keep economy logic testable without Studio.
- The server validates pickups and spending.
- Any save can fail, a player can leave, or a server can stop at any moment. Make sure nobody loses anything or gets it twice when that happens.
- Before using an engine feature, read Roblox's [list of recent changes](https://create.roblox.com/docs/best-practices.json) (Studio's connection has it too) and the page it names. If it isn't listed, look it up in the official docs.

## Reviews and releases

- Before each playtest, and for changes to saves or anything players pay for, suggest one fresh review by the tool that didn't write the code. One is enough. The request is in `C:/Users/easce/Projects/Improvement&Research/notes/reviewing-ai-code.md`. Check each finding against the code and LATER.md before fixing it: some reported faults are the user's choices, such as how dark floor three is.
- Reviews miss what you only see or hear, such as a sound from another floor or something left on screen in a scene. Name those in what the user should try.
- Once the game is public: when an update changes what is saved, restart the old servers as you release it. They keep running the old code and save without the new fields.

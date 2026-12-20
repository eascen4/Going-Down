# Going Down

Solo Roblox incremental for players who like a mystery. Follow BRIEF.md's test and order of work. Its “Leave out” list is firm.

## Verification

- One test: `luau tests/runtime.test.luau`. Everything: `pwsh -File scripts/verify.ps1`.
- For bugs, reproduce with a failing test first. Never weaken, skip or delete tests to pass. Flag suspect expectations.
- Run affected tests while working and the full check before finishing. Report results and gaps.
- Check pacing with a small simulation outside Studio. Run one Studio Play pass per feature for errors. The user judges feel and appearance in Play.

## Working together

- Keep each change to one purpose. No subagents.
- Explain Roblox concepts briefly as they arise. Agree on larger changes and edge cases, then show failing tests before implementation.
- The user designs this game; you interview. Before building a room, feature or prop, settle it with them: one question at a time, two or three contrasting options with a weak point each, your pick and why, and pictures when it is about looks. Follow up on vague answers.
- BRIEF.md separates what the user decided from proposals. Never build a proposal, or fill a gap that changes what the player sees or does, without a yes. Small technical choices are yours; mention them.
- After each answer, update BRIEF.md (LATER.md for anything past the first build): move what was agreed to the decided list. Then ask the next question or build.
- Show work early and stop for feedback: layout first, then light and look, then feel.
- Inspect the Studio scene before editing it. The world lives in a private place on Roblox (Going Down, place ID 122839479902519), never in this repo: open it from Roblox, save it there after each finished piece, and don't create .rbxl files here. Its Version History is the backup. Rojo only maps scripts.

## Rules for new code

- Keep costs and timings in one table. Keep economy logic testable without Studio.
- The server validates pickups and spending.

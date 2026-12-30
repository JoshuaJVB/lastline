# State and known issues

What's unfinished, unproven or broken, one line each, newest first. Remove a line when it's fixed and shown working.
A system isn't "done" here until it has been shown working on more than the one case it was built for.
Checked 2026-12-30 against the code at 80de223; lines marked "(from notes, not checked)" come from the local NOTES.md only.

## Broken
- `--test=sectors`: the check "mouse far out in front: nothing" fails, and did before 80de223 (from notes, not checked).

## Unproven (built, never shown working in the running game)
- Cliff wall layouts are generated, but only partly: `tools/siting.py` works the trenches, guns, wire and strongpoints out of the ground with the same rules and numbers for all three positions; what is given by hand per place is each area's box (`AREAS`), which other openings count as held (`SHUT`), the order (spur planned round the breach), and the ground itself (`tools/scarp.py`: big forms placed by hand).
- `tools/siting.py` has only ever been run on one ground (the cliff wall). Its `front` area needs `_scratch/front_land.bin` from `tests/dump_land.gd`, which is not on disk now: never shown on a second map.
- The game does not plan the cliff wall at run time: it reads the stored `scarp/plan.json` (committed with `siting.py` in 010046c); whether it still matches the current `siting.py` was not re-run.
- The front's layout (`front/defence.gd`) is NOT decided by the ground: it is one fixed pattern (5 full-width lines 42-76 m apart, fixed gun counts per line, strongpoints 3 on line 3 and 4 on line 5) whose exact course bends to each land by sight-line cost.
- Cliff wall canyon: men on the rim see bugs but 69-100 % had their heads down at 2:50; its strongpoints stand back from the lip and see little of the floor (from notes, not checked).
- Battle results come from one or two seeds each; the same seed does not repeat a battle, so any single comparison may be noise (from notes).
- Frame rate never measured on a free graphics card since the merges of 2026-12-26 (from notes, not checked).
- Why the whole left of the front looked dead by 3:10 (user, 2026-12-26): cause never checked (from notes, not checked).

## Unfinished
- Cliff wall: no supply runs, reserves or quick reaction force, no positions further back, no Warriors (`scarp/scarp.gd` header: "No Warriors"). Each needs the user's go.
- Hive steering of the whole front: the four-step plan was removed (76b9c65); local reactions carried by synapse are only an idea, not agreed (from notes).
- Carnifex/lascannon test field (`trial/`, button on the front): Warriors rebuilt 2026-12-27, the user's look at it never recorded; carrying it to the whole front not started (from notes).
- Telling termagants and Warriors apart by eye from high up: wished for, mock-ups not made (from notes, not checked).
- Guard morale exists but the user does not feel it; big retreat and commissars never planned (from notes).
- Marines (`--squad`, `scripts/`) are parked, not maintained.

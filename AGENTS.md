# Instructions for AI coding agents

You are working on Last Line, a Godot 4.7.2 prototype: a GPU swarm of Tyranids against Imperial Guard trench lines. Nobody commands the battle; it runs itself.
`NOTES.md` (local only, git-ignored) is the working log: decisions, measured results, what each step changed. Read the newest sections first.

## Finding things
- Search `docs/map/INDEX.md` before grepping: every code file and the first sentence of its header. Generated: never edit it by hand.
- Known broken, unproven and unfinished things: `docs/map/STATE.md`. Read it before saying anything works.
- Places: `front/` = the main battle (`scenes/front.tscn`, opens on launch); `scarp/` = the cliff wall (`scenes/scarp.tscn`, `Scarp extends Front`);
  `trial/` = the carnifex/lascannon test field; `lab/` = the old side-by-side trench test; `scripts/` = the first version and the parked marines (`--squad`).
- The swarm lives in `shaders/horde.glsl` (+ `front/horde.gd`). The men: `front/garrison.gd`. Shots, shells, mortars: `front/battle.gd`.
- Layouts: the front's comes from `front/defence.gd` (a fixed pattern of 5 lines fitted to each land); the cliff wall's from `tools/siting.py` -> `scarp/plan.json`, dug by `front/siting.gd`.
- Ground: `front/land.gd` (front), `tools/scarp.py` -> `scarp/scarp.bin` (cliff wall). Models: `art/*.py` (Blender, by script).
- A number in NOTES.md or a header may be old. The code is the authority.

## Before you edit
- Read the file's header comment: what it is for, where its numbers come from, how to test it. Give new or changed code files one (the commit hook checks).
- Change the shared system, never a per-map or per-place copy. A wrong layout is fixed in the method for every area, never by hand on one map.
- Gameplay numbers are ours (the headers say so); weapon stats for later are in NOTES.md. Say which numbers you changed and why.
- Changing `shaders/tide.glsl`: run `sh tools/import.sh` after, or the game keeps the old compiled one.
- Changing `scarp/scarp.bin` (ground) means re-running `python tools/siting.py` so `scarp/plan.json` matches it.
- No binding rules docs exist yet. `RESEARCH_HORDE.md` and `reports/` (local only) are research, not rules.

## Never
- Put names, e-mail addresses, home-folder paths or quotes of the user in code, commit messages, pictures or tracked docs: `origin` is a PUBLIC repo.
- Push old history, `NOTES.md`, `RESEARCH_HORDE.md`, `BRIEF_VISUALS.md`, `reports/` or `research_notes/` to `origin`; never commit models or sounds taken from other games.
- Change colours or looks nobody asked for. Show variants and let the user pick.
- Give the hive a general that picks one target: the user wants the whole line overrun sooner or later (check with `--test=overrun` over 7-9 minutes).
- Call a layout "decided by the Guard" unless the planner produced it from the ground; say which inputs were given by hand.
- Add features in a row without the user's look at each; get their go before a new system.

## Checking your work
- Play: `play.cmd` (front at 1600x900; the buttons bottom right open the cliff wall and the test field). The user only watches and scrolls: anything meant for them must show without hotkeys.
- Automated runs, muted and never taking focus: `sh tools/run_windowed.sh _scratch/<name>.log res://scenes/<front|scarp|trial|lab>.tscn -- --test=<name> [args]`.
  `--test=<name>` loads `tests/<name>.gd` into that scene (front.gd, lab.gd, trial.gd, main.gd). Each test's header lists its own args.
- Front: `overrun` (line each of 12 sectors holds every 30 s, `--secs=`), `fight` (whole battle in numbers), `cover` (is the bugs' waiting ground hidden from the men),
  `exposed` (bugs massing in view of the guns), `spells` (how long men stay down), `pace` / `fps` / `slow` (speed), `front_keys` / `sectors` (real key and mouse input).
- Cliff wall: `scarp_fight --until= --seed=` (who holds what every 20 s), `scarp_ways` (which way up the swarm takes), `scarp_eyes` (who has a target), `scarp_look` (pictures).
- Test field: `trial`, `plans`, `foresee`; batches `sh tools/trial_places.sh`, `sh tools/plans.sh`. Whole UI by real clicks: `--test=buttons`.
- Planner study pictures: `python tools/siting.py <breach|spur|canyon>` -> `_scratch/siting_<area>.jpg`.
- The same seed does not give the same battle twice: run more than one before calling a difference real. Check `tasklist` for another game on the card before timing speed.
- A headless or numbers-only run can't show visual bugs, stutter or feel. Say so if that is all you ran.
- `python ~/.claude/skills/project-map/scripts/project_map.py check .` before handing over; push to `origin` after every commit (standing rule in NOTES.md).

class_name Ploy extends RefCounted
## One attack in five steps, staged by hand to see whether it looks clever from above: a lull, probes that pull back, a hard attack that draws the reserves in,
## a strike by two branches at the sector next door, and through the gap into the trenches on either side. The hive chooses nothing here but which
## of two sectors is weaker; the bugs, the guns and the losses are real. The other two branches carry on as always. All numbers are ours.

const FIRST_AT := 55.0           # s into the battle
const AGAIN := 75.0              # s of ordinary battle between two of them
const LULL := 34.0
const PROBES := [0.0, 9.0, 34.0] # s into the step: on the side to be drained, on the far side, on the sector it is really about
const PROBE := 32.0              # s one takes, in and out: the shader turns them round at TURN
const PARTY := 900.0             # bugs in one
const PROBING := 60.0
const DRAIN := 40.0              # s before the strike sets off: its first wave is at the trench by then
const RUNS := 7.6                # m/s, as in the shader
const WAITS := 44.0              # s the charge has to break the line once it is there
const POUR := 45.0               # s they turn sideways
const WIDE := 34.0               # m to either side
const PAIRS := [[1, 2], [2, 3], [0, 1]]
enum {IDLE, QUIET, PROBES_, DRAINS, STRIKES, THROUGH}

var h: Overmind
var stage := IDLE
var t := 0.0                     # s into this step
var next := FIRST_AT
var count := 0
var sector := -1                 # the one it is about
var side := -1                   # next door, where the reserves are drawn in
var a := -1                      # the branch on that side: probes, drains, then strikes too
var c := -1
var line := 0                    # held there when it began
var gap := Vector2.ZERO
var dry := false                 # tests: only goes through the times, orders nothing
var done: Array = []             # tests: of each step that began: when, which, sector, side
var far := 255.0                 # m the farther of the two has to come: both are timed by it, so that they arrive together
var _sent := 0

func _init(hive: Overmind) -> void: h = hive
func holds(n: int) -> bool: return not dry and stage != IDLE and (n == a or n == c)

## Until its bugs are nearly at the trench a branch lies low: its gun Warriors do not step up to shoot. Without them it falls apart.
func hush(r: Overmind.Branch) -> bool: return holds(r.n) and (stage < DRAINS or (stage == DRAINS and r.rush <= 0.0) or (stage == STRIKES and t < far / RUNS + 2.0))

func step(dt: float) -> void:
	t += dt
	match stage:
		IDLE: if h.clock >= next: _begin()
		QUIET: if t > LULL: _to(PROBES_)
		PROBES_:
			if _sent < 3 and t >= PROBES[_sent]:
				var k: int = [side, sector * 2 - side, sector][_sent]; var r := h.branches[c if _sent == 1 else a]; _sent += 1
				if k >= 0 and k < Garrison.SECS: _order(r, k, 4.0, clampf(PARTY / maxf(r.waiting * 0.2, 1.0), 0.02, 0.6), PROBE); if not dry: h.b.tell_hive("probe", k)
			if t > PROBING: _to(DRAINS); _order(h.branches[a], side, 7.0, Overmind.STRETCH, Overmind.RUSH + Overmind.LATER, true)
		DRAINS:
			if t > DRAIN: _to(STRIKES); far = clampf(maxf(h.branches[a].place.distance_to(gap), h.branches[c].place.distance_to(gap)) + 75.0, 230.0, 430.0); for n: int in [a, c]: _order(h.branches[n], sector, 5.0, WIDE, far / RUNS + Overmind.LATER + WAITS, true)
		STRIKES:
			if h.men.held[sector] > line: _to(THROUGH); if not dry: h.b.tell_hive("through", sector); for n: int in [a, c]: _pour(h.branches[n])
			elif t > far / RUNS + Overmind.LATER + WAITS: _end()
		THROUGH: if t > POUR: _end()

## A sector between two branches, not on its last line yet, and next to it one of the same.
func _begin() -> void:
	var p: Array = PAIRS[count % PAIRS.size()]; var x := (h.branches[p[0]].home + h.branches[p[1]].home) * 0.5; var k := Garrison.sec_of(x - 5.0); var best := -1; var few := 1e9
	for e: int in [k, k + 1]:
		var o := e - 1 if e == k else e + 1; if maxi(h.men.held[e], h.men.held[o]) >= Garrison.LAST - 1: continue
		var n := h.men.men_of(h.men.held[e], e).size() + 0.5 * float(e > k); if n < few: few = n; best = e
	count += 1; if best < 0: next = h.clock + 15.0; return
	sector = best; side = best - 1 if best == k else best + 1; a = p[0] if best == k else p[1]; c = p[1] if best == k else p[0]; line = h.men.held[sector]; _sent = 0
	_to(QUIET); if not dry: h.b.tell_hive("quiet", mini(sector, side))

func _to(s: int) -> void:
	stage = s; t = 0.0; done.append([h.clock, s, sector, side])
	if s == STRIKES: line = h.men.held[sector]
	gap = Vector2(Garrison.mid(sector), h.b.plan.z_at(mini(line, Garrison.LAST), Garrison.mid(sector)))

func _end() -> void: stage = IDLE; next = h.clock + AGAIN; done.append([h.clock, IDLE, sector, side])

func _order(r: Overmind.Branch, k: int, mode: float, w: float, secs: float, all := false) -> void:
	if dry: return
	var x := Garrison.mid(k); r.aim = Vector4(x, h.b.hold_z(x), mode, w); r.long = secs; r.rush = secs; r.since = -secs * 0.6
	if all: for u in h.broods: if u.branch == r.n and u.kind != Overmind.GUN and u.mode == Overmind.WAIT and h.living(u) > 0: h.send_at(u, r, (far / RUNS if mode == 5.0 else Overmind.FIRST) + Overmind.BEHIND + Overmind.LATER)

func _pour(r: Overmind.Branch) -> void: if not dry: r.aim = Vector4(gap.x, gap.y, 6.0, WIDE); r.long += POUR; r.rush = POUR

class_name FixedMind extends Mind
## TEST ONLY. Plays one plan written down beforehand instead of deciding, to see what leading could win on this ground at all.
## A step: go = where the Warriors walk, bugs = nobody, "hold" / "all" / "las", beasts = "hold" / "all" / "las" / "let go", over = seconds, or "las" when it is silent (or late), led = that many bugs gathered (or late)

var order := []
var at := 0
var aims := ""
var trace := []

const FAR := Vector2(0, -412)    # out of the machine guns' reach (210 m)
func near() -> Vector2:          # the place within 110 m of the trench that is seen least
	var best := Vector2(0, -276); var least := 1e9
	for x in range(-45, 46, 3): for z in range(-290, -225, 3):
		var p := Vector2(x, z); var s := 0.0; for t in watch.threats: s += _tall[t.n][_c(p)] * 1.0 + _low[t.n][_c(p)]
		s += p.distance_to(Vector2(0, -260)) * 0.01; if s < least: least = s; best = p
	return best

func plan_for(nm: String) -> Array:
	var n := near()
	match nm:
		"charge": return [{"go": n, "bugs": "all", "beasts": "all", "secs": 999}]                             # at once, all of it, the Warriors behind
		"screen": return [{"go": n, "bugs": "all", "beasts": "hold", "secs": 25}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]      # small ones first, to draw the fire
		"far": return [{"go": FAR, "bugs": "hold", "beasts": "hold", "led": 1500, "secs": 60}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]      # gather out of reach, then everything
		"near": return [{"go": n, "bugs": "hold", "beasts": "hold", "arrive": true, "led": 1500, "secs": 90}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]      # gather close by, as the mind does
		"las_first": return [{"go": n, "bugs": "las", "beasts": "las", "silent": 8, "secs": 90}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]
		"las_beasts": return [{"go": n, "bugs": "all", "beasts": "las", "silent": 8, "secs": 90}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]      # carnifexes at the lascannon while the bugs go for everything
		"las_bugs": return [{"go": FAR, "bugs": "las", "beasts": "hold", "silent": 8, "secs": 75}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]      # small ones rush it, carnifexes stay out of sight till it is silent
		"split0": return [{"go": n, "bugs": "all", "beasts": "split", "who": 0, "secs": 999}]      # one carnifex at the lascannon, the other at the men
		"split1": return [{"go": n, "bugs": "all", "beasts": "split", "who": 1, "secs": 999}]
		"far_las": return [{"go": FAR, "bugs": "hold", "beasts": "hold", "led": 1500, "secs": 60}, {"go": n, "bugs": "all", "beasts": "las", "silent": 8, "secs": 90}, {"go": n, "bugs": "all", "beasts": "all", "secs": 999}]
	push_error("no such plan " + nm); return []

func all_out() -> bool: return at < order.size() and order[at].beasts in ["all", "split"]
func tell() -> String: return "fixed plan"

func step(dt: float) -> void:
	clock += dt; since += dt; var hz := f.horde; hz.nodes[0] = Vector4(); hz.going[0] = 0.0; hz.want[0] = Vector4()
	if f.leaders() == 0: return
	var s: Dictionary = order[at]; var to: Vector2 = s.go; var e := to - pos; var there := e.length() < 2.0
	if not there and f.middle().distance_to(pos) < 9.0: pos += e.normalized() * PACE * dt
	hz.nodes[0] = Vector4(pos.x, pos.y, REACH, 1); var las_up := watch.threats.size() > 8 and here(8)
	if s.bugs != aims: aims = s.bugs; _from_ = clock
	if s.bugs == "all" or (s.bugs == "las" and not las_up): hz.going[0] = clock - _from_ + 0.01; hz.want[0] = Vector4(0, TrialLand.TRENCH, 0, 0)
	elif s.bugs == "las": var l := watch.threats[8].pos; hz.going[0] = clock - _from_ + 0.01; hz.want[0] = Vector4(l.x, l.z, 8, 5.0)
	for b in f.bodies: if b.kind == 3 and b.alive:
		if s.beasts == "hold": b.waits = true; continue
		if b.waits: b.waits = false; b.goal = -1; b.look = 0.0
		if s.beasts == "las" and las_up: b.goal = 8
		if s.beasts == "split" and las_up: b.goal = 8 if b.slot == s.who else -1
	if (s.has("silent") and not las_up) or (s.has("led") and led() >= s.led and (there or not s.has("arrive"))) or since > s.secs: trace.append([snappedf(clock, 0.1), at, led()]); at = mini(at + 1, order.size() - 1); since = 0.0
var _from_ := 0.0

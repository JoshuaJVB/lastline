class_name Holdings extends RefCounted
## Where the Guard has dug in on the cliff wall, and why there:
##   the breach  two trenches cliff to cliff, one half way up the old slide, one behind its lip
##   the spur    two short trenches across the headland against whoever climbs its tip, and one along its edge that fires over the front of the breach
##   the canyon  one trench bent round the place where the canyon opens, so that all of it fires at whoever steps out, and one behind
## Trenches are bent lines; the enemy is on the left hand of whoever walks along the list of points. Shapes, places and numbers are ours.

enum {BREACH, SPUR, CANYON}
const NAMES := ["Breach", "Spur", "Canyon"]
const DEEP := 1.5                # m, as the front's
const STEP := 0.75               # the men stand this far above the bottom, as the front's
const SECTION := 42.0            # m of trench one officer has

class Post:
	var at: Vector3; var out: float; var sec: Section; var along: float; var gun := -1; var man: RefCounted = null
class Gun:
	var n: int; var pos: Vector3; var face: float; var post: Post
class Section:
	var n: int; var trench: Ditch; var posts: Array[Post] = []; var cells := PackedInt32Array(); var mid := Vector3.ZERO; var born := 0; var over := 0.0; var lost := false; var stays := false; var bugs := 0; var alive := 0
class Ditch:
	var name: String; var place: int; var pts: PackedVector2Array; var out: PackedVector2Array; var next: Ditch; var men: int; var guns: int; var secs: Array[Section] = []; var way := PackedVector2Array()      # way: what they go by when they leave it

var land: ScarpLand
var trenches: Array[Ditch] = []
var secs: Array[Section] = []
var guns: Array[Gun] = []
var mortars: Array[Vector3] = []
var field: Array[Vector3] = []

func plan(l: ScarpLand) -> void:
	land = l
	var b1 := _trench("lower trench", BREACH, [[-93, -36], [-70, -46], [-35, -44], [0, -50], [35, -42], [70, -46], [104, -38], [128, -40]], 112, 13)
	var b2 := _trench("upper trench", BREACH, [[-100, 22], [-60, 30], [-15, 25], [30, 32], [75, 27], [120, 22]], 56, 8)
	var s1 := _trench("tip trench", SPUR, [[-184, -274], [-170, -281], [-157, -282], [-146, -277]], 22, 3)
	var s2 := _trench("cross trench", SPUR, [[-217, -196], [-200, -204], [-180, -203], [-160, -200]], 24, 4)
	var rim: Array = []      # along the edge, wherever that is
	for z in range(-262, -92, 6): rim.append([_edge(z) - 4.8, z])
	for t in 3: for k in range(1, rim.size() - 1): rim[k][0] = minf(rim[k][0], (rim[k - 1][0] + rim[k + 1][0]) * 0.5) if t == 0 else (rim[k - 1][0] + rim[k][0] * 2.0 + rim[k + 1][0]) * 0.25
	var s3 := _trench("edge trench", SPUR, rim, 62, 9)
	var c1 := _trench("ring trench", CANYON, [[264, 160], [244, 175], [213, 192], [203, 214], [210, 246], [232, 268], [260, 264], [281, 246]], 84, 9)
	var c2 := _trench("rear trench", CANYON, [[190, 306], [215, 322], [248, 326], [282, 312]], 26, 4)
	b1.next = b2; s1.next = s2; c1.next = c2; s1.way = PackedVector2Array([Vector2(-172, -240)]); s2.next = b2; s2.way = PackedVector2Array([Vector2(-185, -120), Vector2(-150, -30)]); s3.next = b2; s3.way = s2.way
	for t in trenches: _dig(t)
	for t in trenches: _man(t)
	for p: Vector2 in [Vector2(-62, 66), Vector2(-24, 62), Vector2(36, 66), Vector2(84, 62), Vector2(-196, -148), Vector2(-206, -128), Vector2(222, 352), Vector2(250, 356)]: _pit(p, 3.4); mortars.append(Vector3(p.x, land.ground(p.x, p.y), p.y))
	for p: Vector2 in [Vector2(-52, 150), Vector2(-34, 154), Vector2(-16, 154), Vector2(2, 150), Vector2(40, 152), Vector2(58, 156), Vector2(76, 156), Vector2(94, 152)]: _pit(p, 3.6); field.append(Vector3(p.x, land.ground(p.x, p.y), p.y))
	_clear()

func _edge(z: float) -> float:
	for x in range(-100, -190, -1): if land.ground(x, z) > land.ground(-178, z) - 5.0: return x
	return -150.0

func _trench(name_: String, place: int, raw: Array, men: int, guns_: int) -> Ditch:
	var t := Ditch.new(); t.name = name_; t.place = place; t.men = men; t.guns = guns_; trenches.append(t)
	var c := Curve2D.new(); for k in raw.size(): var a := Vector2(raw[maxi(k - 1, 0)][0], raw[maxi(k - 1, 0)][1]); var b := Vector2(raw[mini(k + 1, raw.size() - 1)][0], raw[mini(k + 1, raw.size() - 1)][1]); var h := (b - a) / 6.0; c.add_point(Vector2(raw[k][0], raw[k][1]), -h, h)
	c.bake_interval = 0.5; var n := int(c.get_baked_length() / 2.0); for i in n + 1: t.pts.append(c.sample_baked(c.get_baked_length() * i / n))
	for i in t.pts.size(): var d := (t.pts[mini(i + 1, n)] - t.pts[maxi(i - 1, 0)]).normalized(); t.out.append(Vector2(d.y, -d.x))
	return t

## Down 1.5 m, the earth thrown up in front; hummocks close before it are taken off so that they can see over it. Cells of rock face beside it stay as they are.
func _dig(t: Ditch) -> void:
	var W := Land.W; var n := t.pts.size(); var base := PackedFloat32Array(); for p in t.pts: base.append(_calm(p, 3))
	for turn in 14: var old := base.duplicate(); for i in range(1, n - 1): base[i] = (old[i - 1] + old[i] * 2.0 + old[i + 1]) * 0.25
	var near := {}
	for i in n: for dj in range(-9, 10): for di in range(-9, 10): near[Vector2i(int(roundf(t.pts[i].x)) + di, int(roundf(t.pts[i].y)) + dj)] = true
	for c: Vector2i in near:
		var p := Vector2(c); var least := 1e9; var off := 0.0; var y := 0.0
		for i in n - 1:
			var a := t.pts[i]; if absf(a.x - p.x) > 11.0 or absf(a.y - p.y) > 11.0: continue
			var e := t.pts[i + 1] - a; var s := clampf((p - a).dot(e) / e.length_squared(), 0.0, 1.0); var q := a + e * s; var d := p.distance_to(q)
			if d < least: least = d; off = d * signf((p - q).dot(t.out[i].lerp(t.out[i + 1], s))); y = lerpf(base[i], base[i + 1], s)
		var k := (c.y + 500) * W + c.x + 450; if least > 9.5 or c.x < -449 or c.x > 448: continue
		var h := land.height[k]; var sheer := h < y - 5.0
		if least < 1.6: land.height[k] = y - DEEP; land.dug[k] = 255; continue
		if sheer: continue
		if off > 0.0 and off < 4.2: land.height[k] = y + 0.5; land.dug[k] = 150
		elif off > 0.0: land.height[k] = lerpf(minf(h, y + 0.35), h, smoothstep(7.0, 9.5, off)); land.dug[k] = int(90.0 * smoothstep(8.0, 4.2, off))
		elif off > -3.2: land.height[k] = y + 0.3; land.dug[k] = 130
		else: land.height[k] = lerpf(y + 0.3, h, smoothstep(-3.2, -8.5, off)) if h > y - 2.0 else h; land.dug[k] = int(70.0 * smoothstep(-7.0, -3.2, off))

func _calm(p: Vector2, r: int) -> float:
	var s := 0.0; var c := 0; for j in range(-r, r + 1): for i in range(-r, r + 1): var h := land.ground(p.x + i, p.y + j); if absf(h - land.ground(p.x, p.y)) < 4.0: s += h; c += 1
	return s / c

func _pit(p: Vector2, r: float) -> void:
	var y := _calm(p, 4) - 0.9; var m := int(r) + 4
	for j in range(-m, m + 1): for i in range(-m, m + 1):
		var d := Vector2(i, j).length(); var k := (int(p.y) + j + 500) * Land.W + int(p.x) + i + 450; if d > r + 3.0: continue
		land.height[k] = y if d < r else (y + 1.5 if d < r + 1.6 else lerpf(y + 1.5, land.height[k], (d - r - 1.6) / 1.4)); land.dug[k] = maxi(land.dug[k], 255 if d < r else 140)

func _man(t: Ditch) -> void:
	var n := t.pts.size() - 1; var count := maxi(1, roundi(n * 2.0 / SECTION)); var first := secs.size()
	for s in count: var e := Section.new(); e.n = secs.size(); e.trench = t; secs.append(e); t.secs.append(e)
	var places: Array[float] = []; for g in t.guns: places.append((g + 0.5) * n / t.guns)      # guns evenly along it, a man every 1.9 m between them
	for f in places:
		var g := Gun.new(); g.n = guns.size(); var p := _at(t, f); var o := _out(t, f); var q := p + o * 1.9; g.face = atan2(o.x, -o.y); g.pos = Vector3(q.x, land.ground(p.x + o.x * 2.6, p.y + o.y * 2.6) + Defence.EYE, q.y); guns.append(g); g.post = _post(t, f, secs[first + mini(int(f / n * count), count - 1)]); g.post.gun = g.n
	var at := 0.6
	while at < n - 0.4:
		if places.all(func(f: float) -> bool: return absf(f - at) > 0.75): _post(t, at, secs[first + mini(int(at / n * count), count - 1)])
		at += 0.95
	for s in t.secs:
		s.posts.sort_custom(func(a: Post, b: Post) -> bool: return a.along < b.along); s.mid = s.posts[s.posts.size() / 2].at; var have := {}
		for p in s.posts: for j in [-6, 0, 6]: for i in [-6, 0, 6]: have[int((p.at.z + j + 500) / 8) * Horde.CW + int((p.at.x + i + 450) / 8)] = true
		for c: int in have: s.cells.append(c)

func _at(t: Ditch, f: float) -> Vector2: var i := clampi(int(f), 0, t.pts.size() - 2); return t.pts[i].lerp(t.pts[i + 1], f - i)
func _out(t: Ditch, f: float) -> Vector2: var i := clampi(int(f), 0, t.pts.size() - 2); return t.out[i].lerp(t.out[i + 1], f - i).normalized()
func _post(t: Ditch, f: float, s: Section) -> Post:
	var p := _at(t, f); var o := _out(t, f); var q := p + o * 0.7; var x := Post.new(); x.at = Vector3(q.x, land.ground(p.x, p.y) + STEP, q.y); x.out = atan2(o.x, -o.y); x.sec = s; x.along = f; s.posts.append(x); return x

## No trees in their way, no rocks in the trenches.
func _clear() -> void:
	var keep: Array[Vector3] = []; for p in land.trees: if _far(Vector2(p.x, p.z), 55.0): keep.append(p)
	land.trees = keep; var r := PackedFloat32Array()
	for k in land.rocks.size() / 3: var p := Vector2(land.rocks[k * 3], land.rocks[k * 3 + 1]); if _far(p, 6.0 + land.rocks[k * 3 + 2]): r.append_array([p.x, p.y, land.rocks[k * 3 + 2]]) 
	land.rocks = r
func _far(p: Vector2, d: float) -> bool:
	for t in trenches: for i in range(0, t.pts.size(), 3): if p.distance_to(t.pts[i]) < d: return false
	for m in mortars + field: if Vector2(m.x, m.z).distance_to(p) < minf(d, 9.0): return false
	return true

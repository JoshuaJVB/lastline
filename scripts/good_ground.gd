class_name GoodGround extends RefCounted
## Finds where a squad would stand near a point: gate, trench, crater rim, or open ground.
## "Backs to a wall" was tried and measured: no better than open ground, so it is not offered.
## plan() returns { name, slots (left to right as they face), faces, centre }.

const GAP := 2.4                # m between marines; under LOCK in tide.glsl, so the line is solid
var field: Field
var tide: Tide

func _init(f: Field, t: Tide) -> void: field = f; tide = t

static func right_of(face: Vector2) -> Vector2: return Vector2(-face.y, face.x)

## Where the swarm is thickest and nearest, seen from p. North if nothing is close.
func threat(p: Vector2) -> Vector2:
	var c := Tide.cell(p.x, p.y); var sum := Vector2.ZERO
	for j in range(maxi(c.y - 9, 0), mini(c.y + 10, Tide.CH)):
		for i in range(maxi(c.x - 9, 0), mini(c.x + 10, Tide.CW)):
			var n := tide.coarse[j * Tide.CW + i]
			if n > 0:
				var d := Vector2(i * 8.0 - 446.0, j * 8.0 - 496.0) - p; var l := maxf(d.length(), 6.0); sum += d / l * n / (l * l)
	return sum.normalized() if sum.length() > 0.05 else Vector2(0, -1)

func plan(p: Vector2, n: int, face := Vector2.ZERO, free := false) -> Dictionary:
	p = p.clamp(Vector2(-386, -460), Vector2(386, 210))
	if not free:
		for g: float in Field.GATES:
			if absf(p.x - g) < 7.0 and absf(p.y - 160.0) < 6.0: return _gate(g, n, face)
		for l in 2:
			if absf(p.y - field.line_z(l, p.x)) < 2.6: return _trench(l, p.x, n, face)
		var r := _rim(p, n, face)
		if not r.is_empty(): return r
	return _line("", p, n, face if face != Vector2.ZERO else threat(p))

func _line(name: String, c: Vector2, n: int, f: Vector2) -> Dictionary:
	var out := {"name": name, "slots": [], "faces": [], "centre": c}
	for i in n:
		out.slots.append(field.open_spot(c + right_of(f) * (i - (n - 1) * 0.5) * GAP)); out.faces.append(f)
	return out

func _gate(g: float, n: int, face: Vector2) -> Dictionary:
	var out := {"name": "Gate", "slots": [], "faces": [], "centre": Vector2(g, 160)}
	var f := Vector2(0, 1) if face.y > 0.1 else Vector2(0, -1); var gap := minf(2.5, 7.5 / maxf(n - 1, 1))
	for i in n: out.slots.append(Vector2(g, 160) + right_of(f) * (i - (n - 1) * 0.5) * gap); out.faces.append(f)
	return out

func _trench(l: int, x: float, n: int, face: Vector2) -> Dictionary:
	var out := {"name": "Trench", "slots": [], "faces": [], "centre": Vector2(x, field.line_z(l, x))}
	var f := Vector2(0, 1) if face.y > 0.1 else Vector2(0, -1)
	x = clampf(x, -380, 380)
	for i in n:
		var sx := x + right_of(f).x * (i - (n - 1) * 0.5) * GAP
		out.slots.append(Vector2(sx, field.line_z(l, sx))); out.faces.append(f)
	return out

func _rim(p: Vector2, n: int, face: Vector2) -> Dictionary:
	var best := {}; var bd := 3.2
	for c: Vector3 in field.craters:
		var o := p - Vector2(c.x, c.y); var d := absf(o.length() - c.z * 1.28)
		if d >= bd: continue
		if face != Vector2.ZERO: o = face          # pulled: the stretch of rim that looks that way
		var a0 := o.angle(); var rr := c.z * 1.28; var out := {"name": "Crater rim", "slots": [], "faces": [], "centre": Vector2(c.x, c.y) + o.normalized() * rr}
		var drop := 0.0; var ok := true
		for i in n:
			var a := a0 + (i - (n - 1) * 0.5) * GAP / rr       # +angle runs left to right for someone facing out
			var f := Vector2.from_angle(a); var s := Vector2(c.x, c.y) + f * rr
			drop += field.ground(s.x, s.y) - field.ground(s.x + f.x * c.z * 0.55, s.y + f.y * c.z * 0.55)
			if field.blocked(s): ok = false
			out.slots.append(s); out.faces.append(f)
		if not ok or drop / n < 0.7: continue                     # flattened by a later shell or a trench: not worth taking
		best = out; bd = d
	return best

class_name Field extends Node3D
## The ground and the fortifications: heights, which cells block the tide, walls, bunkers, skyline.
## North (-Z) is the enemy. Three lines, 16 sectors of 50 m each.

const W := 900
const H := 720
const ORG := Vector2(-450, -500)
const GW := 450
const GH := 360
const SECTORS := 16
const LINE_Z := [0.0, 80.0, 160.0]
const GATES := [-275.0, -75.0, 125.0, 325.0]
const GATE_HALF := 5.0       # 10 m: four marines shoulder to shoulder nearly fill it
const WALL_H := 7.0

var height := PackedFloat32Array()
var flags := PackedInt32Array()
var nav := AStarGrid2D.new()   # the squad walks on the same 2 m cells the tide does
var craters: Array[Vector3] = []   # x, z, radius of the ones big enough to hold
var mats: Dictionary = {}
var towers: Array = []         # x of a gate tower, its two boxes; hidden when they block the view of the squad
var arches: Array = []         # the beam over each gate; hidden while commanding under it
var walls: Array = []          # per sector: Array of MeshInstance3D
var _seg_cells: Array = []     # per section: PackedInt32Array

func line_z(line: int, x: float) -> float:
	if line == 2: return LINE_Z[2]
	return LINE_Z[line] + 9.0 * sin(x * 0.021 + line * 2.0) + 3.5 * (absf(fposmod(x * 0.05, 2.0) - 1.0) * 2.0 - 1.0)

func ground(x: float, z: float) -> float:
	var q := Vector2(clampf(x + 450.0, 0, W - 2), clampf(z + 500.0, 0, H - 2))
	var i := int(q.x); var j := int(q.y); var f := q.x - i; var g := q.y - j; var k := j * W + i
	return lerpf(lerpf(height[k], height[k + 1], f), lerpf(height[k + W], height[k + W + 1], f), g)

func build(rng: RandomNumberGenerator) -> void:
	_heights(rng)
	_ground_mesh()
	_flags()
	_forts(rng)
	_skyline(rng)

func _heights(rng: RandomNumberGenerator) -> void:
	height.resize(W * H)
	var mask := PackedFloat32Array(); mask.resize(W * H)
	var no := FastNoiseLite.new(); no.seed = 7; no.frequency = 0.008; no.fractal_octaves = 4
	for j in H:
		var z := j - 500.0
		for i in W:
			var x := i - 450.0
			var h := no.get_noise_2d(x, z) * 7.0
			if z > 120.0: h *= clampf((150.0 - z) / 30.0, 0.0, 1.0)
			var e := absf(x) - 385.0
			if e > 0.0: h += minf(e * 0.9, 45.0) * (0.75 + 0.5 * no.get_noise_2d(x * 3.0, z * 3.0))
			height[j * W + i] = h
	for c in 420:      # shell craters, thickest in front of line 1
		var cx := rng.randf_range(-390, 390)
		var cz := rng.randf_range(-430, 145)
		var r := rng.randf_range(2.5, 8.5)
		var rim := 0.10
		if r >= 5.0: rim = 0.21; craters.append(Vector3(cx, cz, r))     # big shells throw up a rim worth standing on
		var r2 := int(r * 1.6)
		for dj in range(-r2, r2 + 1):
			for di in range(-r2, r2 + 1):
				var i := int(cx + 450) + di; var j := int(cz + 500) + dj
				if i < 0 or j < 0 or i >= W or j >= H: continue
				var d := sqrt(di * di + dj * dj) / r
				if d > 1.6: continue
				height[j * W + i] += (-0.32 * r * (1.0 - d * d) if d < 1.0 else rim * r * sin((d - 1.0) / 0.6 * PI))
				mask[j * W + i] = minf(mask[j * W + i], -(1.2 - d) if d < 1.2 else 0.0)
	for l in 2:         # trench: 2 m deep, 3 m wide, with a parapet facing the enemy
		for i in range(50, W - 50):
			var x := i - 450.0; var lz := line_z(l, x)
			var base := height[clampi(int(lz + 500), 0, H - 1) * W + i]
			for dj in range(-6, 6):
				var j := int(lz + 500.0) + dj
				var dz := j - 500.0 - lz
				var k := j * W + i
				if absf(dz) < 1.6: height[k] = base - 1.5; mask[k] = 0.55
				elif dz < 0 and dz > -4.2: height[k] = maxf(height[k], base + 0.75); mask[k] = 1.0
				elif dz > 0 and dz < 3.0: height[k] = lerpf(height[k], base + 0.3, 0.7); mask[k] = 0.5
	var rg := PackedFloat32Array(); rg.resize(W * H * 2)
	for k in W * H: rg[k * 2] = height[k]; rg[k * 2 + 1] = mask[k]
	var img := Image.create_from_data(W, H, false, Image.FORMAT_RGF, rg.to_byte_array())
	var m := Shapes.mat("res://shaders/ground.gdshader")
	m.set_shader_parameter("hm", ImageTexture.create_from_image(img))
	mats.ground = m

func _ground_mesh() -> void:
	var pm := PlaneMesh.new(); pm.size = Vector2(W - 2, H - 2); pm.subdivide_width = W - 3; pm.subdivide_depth = H - 3
	pm.material = mats.ground
	pm.custom_aabb = AABB(Vector3(-450, -20, -360), Vector3(900, 100, 720))
	var mi := MeshInstance3D.new(); mi.mesh = pm; mi.position = Vector3(0, 0, -140)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var far := MeshInstance3D.new(); var fp := PlaneMesh.new(); fp.size = Vector2(6000, 6000); far.mesh = fp
	far.position.y = -9.0; far.material_override = _m(Color(0.10, 0.08, 0.065)); add_child(far)

func _m(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m

func _flags() -> void:
	flags.resize(GW * GH)
	for s in 48: _seg_cells.append(PackedInt32Array())
	for j in GH:
		for i in GW:
			var x := i * 2.0 - 449.0; var z := j * 2.0 - 499.0; var k := j * GW + i
			if absf(x) > 396.0: flags[k] = 1; continue
			var sec := clampi(int((x + 400.0) / 50.0), 0, 15)
			for l in 2:
				if absf(z - line_z(l, x)) < 3.0:
					_seg_cells[l * SECTORS + sec].append(k); flags[k] = 2
			if absf(z - LINE_Z[2]) < 3.0:
				var gate := false
				for g: float in GATES:
					if absf(x - g) < GATE_HALF: gate = true
				_seg_cells[32 + sec].append(k)
				flags[k] = 2 if gate else 1

	for s in 32:              # bunkers are solid
		var bx := -400.0 + (s % SECTORS + 0.5) * 50.0; var bz := line_z(s / SECTORS, bx) + 5.5
		for j in range(int((bz + 497.0) / 2.0), int((bz + 503.0) / 2.0) + 1):
			for i in range(int((bx + 445.0) / 2.0), int((bx + 455.0) / 2.0) + 1):
				if absf(i * 2.0 - 449.0 - bx) < 5.0 and absf(j * 2.0 - 499.0 - bz) < 3.0 and flags[j * GW + i] == 0: flags[j * GW + i] = 1
	nav.region = Rect2i(0, 0, GW, GH); nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; nav.update()
	for k in GW * GH:
		if flags[k] == 1: nav.set_point_solid(Vector2i(k % GW, k / GW))

## Where a marine's boots are: trenches have a firing step, so he can see over the parapet.
func footing(x: float, z: float) -> float:
	var h := ground(x, z)
	for l in 2: h += 1.2 * smoothstep(1.9, 1.2, absf(z - line_z(l, x)))
	return h

func in_trench(x: float, z: float) -> bool:
	return absf(z - line_z(0, x)) < 1.5 or absf(z - line_z(1, x)) < 1.5

func open_section(id: int) -> void:
	for k in _seg_cells[id]: flags[k] = 0; nav.set_point_solid(Vector2i(k % GW, k / GW), false)

func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x + 450.0) / 2.0), 0, GW - 1), clampi(int((p.y + 500.0) / 2.0), 0, GH - 1))

func blocked(p: Vector2) -> bool:
	var c := cell_of(p); return flags[c.y * GW + c.x] == 1

func walkable_line(a: Vector2, b: Vector2) -> bool:
	var n := maxi(int(a.distance_to(b)), 1); var side := (b - a).normalized().orthogonal() * 0.9
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if blocked(p) or blocked(p + side) or blocked(p - side): return false
	return true

func open_spot(p: Vector2) -> Vector2:
	if not blocked(p): return p
	for r in range(1, 30):
		for a in 16:
			var q := p + Vector2.from_angle(a * TAU / 16.0) * r
			if not blocked(q): return q
	return p

func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if walkable_line(a, b): out.append(b); return out
	for id in nav.get_id_path(cell_of(a), cell_of(b), true): out.append(Vector2(id) * 2.0 + Vector2(-449, -499))
	if not out.is_empty(): out[-1] = b
	return out

## Always along the weighted grid, even where a straight line would do.
func route_quiet(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id in nav.get_id_path(cell_of(a), cell_of(b), true): out.append(Vector2(id) * 2.0 + Vector2(-449, -499))
	return out

func _box(pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b; mi.material_override = m
	mi.position = pos; add_child(mi); return mi

func _forts(rng: RandomNumberGenerator) -> void:
	var stone := _m(Color(0.23, 0.215, 0.20)); var dark := _m(Color(0.12, 0.115, 0.11)); var brass := _m(Color(0.40, 0.28, 0.12), 0.5)
	for s in SECTORS:
		var parts: Array = []
		var x := -400.0 + s * 50.0
		var cuts: Array = [[x, x + 50.0]]
		for g: float in GATES:
			var out: Array = []
			for c in cuts:
				if g + GATE_HALF <= c[0] or g - GATE_HALF >= c[1]: out.append(c); continue
				if g - GATE_HALF > c[0]: out.append([c[0], g - GATE_HALF])
				if g + GATE_HALF < c[1]: out.append([g + GATE_HALF, c[1]])
			cuts = out
		for c in cuts:
			var w: float = c[1] - c[0]; var mx: float = (c[0] + c[1]) * 0.5
			parts.append(_box(Vector3(mx, WALL_H * 0.5 - 1.0, LINE_Z[2]), Vector3(w, WALL_H + 2.0, 5.0), stone))
			var n := int(w / 5.0)
			for i in n:
				parts.append(_box(Vector3(c[0] + (i + 0.5) * w / n, WALL_H + 0.45, LINE_Z[2] - 2.1), Vector3(2.4, 1.0, 0.7), dark))
				parts.append(_box(Vector3(c[0] + (i + 0.5) * w / n, WALL_H * 0.5 - 1.0, LINE_Z[2] - 2.8), Vector3(1.2, WALL_H + 1.0, 0.8), dark))
		walls.append(parts)
	for g: float in GATES:
		for sg: float in [-1.0, 1.0]:
			var tx := g + sg * (GATE_HALF + 3.0)
			towers.append([tx, _box(Vector3(tx, 7.0, LINE_Z[2]), Vector3(6, 18, 8), stone), _box(Vector3(tx, 16.6, LINE_Z[2]), Vector3(7, 1.2, 9), dark)])
		arches.append([g, _box(Vector3(g, 13.0, LINE_Z[2]), Vector3(14, 3, 5), stone), _box(Vector3(g, 13.2, LINE_Z[2] - 2.8), Vector3(5, 2.2, 0.4), brass)])
	for l in 2:
		for s in SECTORS:          # a gun bunker in every sector
			var bx := -400.0 + (s + 0.5) * 50.0; var bz := line_z(l, bx) + 5.5; var y := ground(bx, bz)
			_box(Vector3(bx, y + 0.9, bz), Vector3(9, 3.4, 5), stone)
			_box(Vector3(bx, y + 2.8, bz), Vector3(10, 0.6, 6), dark)
			_box(Vector3(bx, y + 1.7, bz - 2.55), Vector3(6, 0.5, 0.2), _m(Color(0.01, 0.01, 0.01)))
	for i in 260:                # tank traps and stakes in no-man's-land
		var p := Vector3(rng.randf_range(-385, 385), 0, 0); var l := i % 2
		p.z = line_z(l, p.x) - rng.randf_range(12, 26); p.y = ground(p.x, p.z) + 0.6
		for a in 2:
			var b := _box(p, Vector3(0.25, 3.0, 0.25), dark)
			b.rotation = Vector3(0.9 * (1 if a == 0 else -1), rng.randf() * TAU, 0.5)

func _skyline(rng: RandomNumberGenerator) -> void:
	var m := _m(Color(0.055, 0.05, 0.05))
	var glow := StandardMaterial3D.new(); glow.emission_enabled = true; glow.emission = Color(1.0, 0.55, 0.2); glow.emission_energy_multiplier = 1.6; glow.albedo_color = Color.BLACK
	for i in 120:                # the city everyone here is dying for
		var a := rng.randf_range(-1.0, 1.0); var d := rng.randf_range(420, 1000)
		var p := Vector3(a * 900.0, 0, d); var c := 1.0 - absf(a)
		var hh := rng.randf_range(30, 90) + 260.0 * c * c * rng.randf()
		var w := rng.randf_range(18, 55)
		_box(p + Vector3(0, hh * 0.5 - 9, 0), Vector3(w, hh, w), m)
		_box(p + Vector3(0, hh - 9 + hh * 0.18, 0), Vector3(w * 0.4, hh * 0.4, w * 0.4), m)
		for k in 2:
			_box(p + Vector3(rng.randf_range(-0.35, 0.35) * w, rng.randf_range(0.2, 0.8) * hh, -w * 0.5 - 0.3), Vector3(1.5, rng.randf_range(2, 9), 0.4), glow)
	for i in 14:                 # gun batteries behind the wall
		var gx := -370.0 + i * 57.0
		_box(Vector3(gx, 1.5, 205), Vector3(7, 3, 8), m)
		var b := _box(Vector3(gx, 5, 201), Vector3(1.2, 1.2, 12), m); b.rotation.x = 0.65

func collapse_wall(sector: int, rng: RandomNumberGenerator) -> void:
	for p: MeshInstance3D in walls[sector]:
		var tw := create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		var t := rng.randf_range(0.9, 2.2)
		tw.tween_property(p, "position:y", p.position.y - WALL_H - rng.randf_range(-0.6, 0.6), t)
		tw.tween_property(p, "rotation", Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05)), t)

class_name Land extends Field
## Natural ground, made before anyone digs: rolling land, a low ridge across it, a river that enters at one edge and leaves at the other,
## a side stream that joins it, woods, shell craters. Nothing here knows about the defence. North (-Z) is the enemy. Shapes and sizes are ours.

const NORTH := -150.0       # z the ridge runs along. The front lies on the slope before it, among the gullies; everything south of z 100 is open country for now
const DEEP := 1440           # m from the enemy's edge (z -500) to the Guard's rear (z 940): Field's own 720 is for the older scenes
const ROWS := 720            # the same in 2 m cells
const BED := 5.0             # m, half the width of the river bed
var seed_ := 1
var bed_kind := PackedFloat32Array()    # >0 river stones, <0 forest floor
var mask := PackedFloat32Array()        # dug earth, for the shader
var wood := PackedByteArray()           # per 2 m cell: trees there
var stream: Array[Vector3] = []         # the side stream, from its mouth up
var trees: Array[Vector3] = []
var _a := PackedFloat32Array()

func ground(x: float, z: float) -> float:
	var q := Vector2(clampf(x + 450.0, 0, W - 2), clampf(z + 500.0, 0, DEEP - 2))
	var i := int(q.x); var j := int(q.y); var f := q.x - i; var g := q.y - j; var k := j * W + i
	return lerpf(lerpf(height[k], height[k + 1], f), lerpf(height[k + W], height[k + W + 1], f), g)
func cell_of(p: Vector2) -> Vector2i: return Vector2i(clampi(int((p.x + 450.0) / 2.0), 0, GW - 1), clampi(int((p.y + 500.0) / 2.0), 0, ROWS - 1))

## In squares, so that what is behind the camera costs nothing.
func _ground_mesh() -> void:
	var pm := PlaneMesh.new(); pm.size = Vector2(150, 144); pm.subdivide_width = 149; pm.subdivide_depth = 143; pm.material = mats.ground; pm.custom_aabb = AABB(Vector3(-75, -25, -72), Vector3(150, 90, 144))
	for j in 10: for i in 6:
		var mi := MeshInstance3D.new(); mi.mesh = pm; mi.position = Vector3(i * 150.0 - 375.0, 0, j * 144.0 - 428.0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	var far := MeshInstance3D.new(); var fp := PlaneMesh.new(); fp.size = Vector2(6000, 6000); far.mesh = fp; far.position.y = -30.0; far.material_override = _m(Color(0.10, 0.08, 0.065)); add_child(far)

## Middle of the river at a given z. One value for every z, so it cannot stop half way.
func river_x(z: float) -> float:
	return _a[0] + _a[1] * sin(z * 0.0125 + _a[2]) + _a[3] * sin(z * 0.031 + _a[4])
## Height of its bed: falls all the way from the Guard's rear to the enemy's side.
func river_y(z: float) -> float: return -3.0 + (z - 220.0) * 0.011
func river_off(x: float, z: float) -> float:
	var s := river_x(z + 1.0) - river_x(z - 1.0); return absf(x - river_x(z)) / sqrt(1.0 + s * s * 0.25)
func in_bed(x: float, z: float) -> bool: return river_off(x, z) < BED + 1.0

func make(s: int) -> void:
	seed_ = s; var r := RandomNumberGenerator.new(); r.seed = 1000 + s
	_a = PackedFloat32Array([r.randf_range(-70, 70), r.randf_range(18, 38), r.randf() * TAU, r.randf_range(6, 12), r.randf() * TAU])
	height.resize(W * DEEP); bed_kind.resize(W * DEEP); mask.resize(W * DEEP); flags.resize(GW * ROWS); wood.resize(GW * ROWS)
	var no := FastNoiseLite.new(); no.seed = s * 13; no.frequency = 0.006; no.fractal_octaves = 4
	var rz := r.randf_range(-12, 14); var rt := r.randf_range(-0.09, 0.09); var rp := r.randf() * TAU; var tall := r.randf_range(9, 14)
	var r2 := RandomNumberGenerator.new(); r2.seed = 7000 + s; var tall2 := r2.randf_range(9, 14); var rt2 := r2.randf_range(-0.07, 0.07); var rp2 := r2.randf() * TAU      # a second ridge far behind: where a next position would go
	for j in DEEP:
		var z := j - 500.0; var cx := river_x(z); var by := river_y(z); var sl := river_x(z + 1.0) - river_x(z - 1.0); var sq := 1.0 / sqrt(1.0 + sl * sl * 0.25)
		for i in W:
			var x := i - 450.0; var q := (z - NORTH - rz - x * rt - 14.0 * sin(x * 0.017 + rp)) / 48.0
			var n := no.get_noise_2d(x, z); var q2 := (z - 430.0 - x * rt2 - 16.0 * sin(x * 0.014 + rp2)) / 55.0
			var land := 3.0 + (z - 220.0) * 0.011 + n * 13.0 + tall * exp(-q * q) * (0.85 + n * 0.5) + tall2 * exp(-q2 * q2) * (0.85 + n * 0.5)
			var d := absf(x - cx) * sq + n * 5.0 * smoothstep(8.0, 25.0, absf(x - cx) * sq)
			var v := by + 2.8 * smoothstep(BED, BED + 3.5, d) + maxf(d - BED - 3.5, 0.0) * 0.13 + pow(maxf(d - 30.0, 0.0), 2.0) * 0.004     # bed, bank, valley side
			var t := clampf(0.5 + (v - land) / 6.0, 0.0, 1.0)
			height[j * W + i] = lerpf(v, land, t) - 1.5 * t * (1.0 - t)      # the lower of the two, blended
			bed_kind[j * W + i] = smoothstep(BED + 1.5, BED - 1.0, d)
	_side_stream(r)
	_gullies(r)
	for c in 190: _crater(r, r.randf_range(-435, 435), NORTH + r.randf_range(-270, -45), r.randf_range(2.5, 7.0))
	for c in 70: _crater(r, r.randf_range(-435, 435), NORTH + r.randf_range(-30, 290), r.randf_range(2.0, 4.5))     # long shots behind the front
	for c in 45: _crater(r2, r2.randf_range(-435, 435), r2.randf_range(140, 900), r2.randf_range(2.0, 4.0))
	_woods(r, no, 15, NORTH - 190.0, NORTH + 260.0); _woods(r2, no, 16, 180.0, 870.0)

## Cuts back from the river into the higher land, rising until it runs out at the top.
func _side_stream(r: RandomNumberGenerator) -> void:
	var z := NORTH + r.randf_range(-115, -80); var x := river_x(z); var dir := 1.0 if x < 0.0 else -1.0; var y := river_y(z); var ph := r.randf() * TAU
	for k in 34:
		stream.append(Vector3(x, y, z)); var a := 0.45 * sin(k * 0.33 + ph) + 0.35
		x += dir * 5.0 * cos(a); z += 5.0 * sin(a) * 0.8; y += 0.13 if k < 20 else 0.28
	for k in stream.size() - 1:
		var a := stream[k]; var b := stream[k + 1]
		for s in 5:
			var p := a.lerp(b, s / 5.0); var i0 := int(p.x + 450.0); var j0 := int(p.z + 500.0)
			for dj in range(-14, 15):
				for di in range(-14, 15):
					var i := i0 + di; var j := j0 + dj
					if i < 0 or j < 0 or i >= W or j >= DEEP: continue
					var d := Vector2(i - 450.0 - p.x, j - 500.0 - p.z).length(); var q := j * W + i
					height[q] = minf(height[q], p.y + 2.2 * smoothstep(1.8, 4.5, d) + maxf(d - 4.5, 0.0) * 0.32)
					bed_kind[q] = maxf(bed_kind[q], 0.8 * smoothstep(2.6, 1.2, d))

## Rain has cut the slope that falls away towards the enemy: dry gullies start below the ridge and wind down to the north, each with a branch or two.
## They were there before the war. They are also the swarm's way in.
func _gullies(r: RandomNumberGenerator) -> void:
	var x := -400.0 + r.randf() * 50.0
	while x < 410.0:
		var z := NORTH + r.randf_range(-45.0, 5.0)
		if river_off(x, z - 60.0) > 45.0:
			var main := _wash(r, x, z, 0.0, 300.0, r.randf_range(3.6, 4.8)); var side := 1.0 if r.randf() < 0.5 else -1.0
			for b in 2 + r.randi() % 2:                 # branches come in from the side, along the slope
				var p: Vector3 = main[mini(int(r.randf_range(8.0, 22.0)) + b * 7, main.size() - 1)]; _wash(r, p.x, p.z, side * r.randf_range(1.15, 1.5), r.randf_range(35.0, 60.0), 3.4, p.y); side = -side
		x += r.randf_range(75.0, 115.0)

## heading: 0 = downhill, to the north. A branch (from given) is walked from its mouth upwards.
func _wash(r: RandomNumberGenerator, x: float, z: float, heading: float, far: float, deep: float, from := 999.0) -> Array[Vector3]:
	var way: Array[Vector3] = []; var y := from; var ph := r.randf() * TAU; var wl := r.randf_range(0.075, 0.11); var s := 0.0
	while s < far and z > -488.0 and absf(x) < 440.0:
		var g := ground(x, z)
		if from > 900.0: y = minf(y - 0.02, g - deep * smoothstep(0.0, 30.0, s))
		else: y = maxf(y + 0.05, g - deep * smoothstep(far, far * 0.6, s))
		if river_off(x, z) < BED + 6.0: break
		way.append(Vector3(x, y, z)); var a := heading + (0.95 if from > 900.0 else 0.35) * sin(s * wl + ph); x += 3.0 * sin(a); z -= 3.0 * cos(a); s += 3.0
	for k in way.size() - 1:
		for t: float in [0.0, 0.5]:
			var p := way[k].lerp(way[k + 1], t); var i0 := int(p.x + 450.0); var j0 := int(p.z + 500.0)
			for j in range(maxi(j0 - 9, 0), mini(j0 + 10, DEEP)): for i in range(maxi(i0 - 9, 0), mini(i0 + 10, W)):
				var d := Vector2(i - 450.0 - p.x, j - 500.0 - p.z).length(); var q := j * W + i
				if d < 9.0: height[q] = minf(height[q], p.y + 4.6 * smoothstep(2.0, 5.6, d) + maxf(d - 5.6, 0.0) * 1.4); mask[q] = minf(mask[q], -0.35 * smoothstep(4.0, 1.0, d))
	return way

func _crater(_r: RandomNumberGenerator, cx: float, cz: float, r: float) -> void:
	if in_bed(cx, cz): return
	var r2 := int(r * 1.6)
	for dj in range(-r2, r2 + 1):
		for di in range(-r2, r2 + 1):
			var k := (int(cz + 500.0) + dj) * W + int(cx + 450.0) + di; var d := sqrt(di * di + dj * dj) / r
			if d > 1.6: continue
			height[k] += (-0.30 * r * (1.0 - d * d) if d < 1.0 else 0.10 * r * sin((d - 1.0) / 0.6 * PI)); mask[k] = minf(mask[k], -(1.1 - d) if d < 1.1 else 0.0)

func _woods(r: RandomNumberGenerator, no: FastNoiseLite, most: int, from: float, to: float) -> void:
	var spots: Array[Vector3] = []
	for k in 160:
		if spots.size() >= most: break
		var p := Vector3(r.randf_range(-390, 390), r.randf_range(26, 46), r.randf_range(from, to))
		if river_off(p.x, p.z) < p.y * 0.8: continue
		var ok := true
		for q in spots: ok = ok and Vector2(p.x - q.x, p.z - q.z).length() > p.y + q.y
		if ok: spots.append(p)
	for p in spots:
		for j in range(int((p.z - 60 + 500) / 2), int((p.z + 60 + 500) / 2)):
			for i in range(int((p.x - 60 + 450) / 2), int((p.x + 60 + 450) / 2)):
				var x := i * 2.0 - 449.0; var z := j * 2.0 - 499.0; var d := Vector2(x - p.x, z - p.z).length() / p.y + no.get_noise_2d(x * 4.0, z * 4.0) * 0.7
				if d < 1.0 and river_off(x, z) > BED + 4.0:
					wood[j * GW + i] = 1
					for a in 2: for b in 2: bed_kind[(j * 2 + a) * W + i * 2 + b] = -1.0
					if r.randf() < 0.20: trees.append(Vector3(x + r.randf_range(-0.9, 0.9), 0, z + r.randf_range(-0.9, 0.9)))

func in_wood(x: float, z: float) -> bool: return wood[clampi(int((z + 500.0) / 2.0), 0, ROWS - 1) * GW + clampi(int((x + 450.0) / 2.0), 0, GW - 1)] == 1

## Can someone at a see b? Ground stops it; so do 14 m of trees.
func sees(a: Vector3, b: Vector3) -> bool:
	var l := Vector2(b.x - a.x, b.z - a.z).length(); var n := int(l / 2.5); var leaf := 0.0
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		if height[int(p.z + 500.5) * W + int(p.x + 450.5)] > p.y: return false
		if wood[int((p.z + 500.0) * 0.5) * GW + int((p.x + 450.0) * 0.5)] == 1:
			leaf += 2.5
			if leaf > 14.0: return false
	return true

func show_ground() -> void:
	var rg := PackedFloat32Array(); rg.resize(W * DEEP * 3)
	for k in W * DEEP: rg[k * 3] = height[k]; rg[k * 3 + 1] = mask[k]; rg[k * 3 + 2] = bed_kind[k]
	mats.ground = Shapes.mat("res://shaders/land.gdshader")
	mats.ground.set_shader_parameter("hm", ImageTexture.create_from_image(Image.create_from_data(W, DEEP, false, Image.FORMAT_RGBF, rg.to_byte_array())))
	_ground_mesh()

## For ground with more to it than woods (scarp/).
func settle() -> void: pass
func dug_by(_p: Defence) -> void: pass

## Trees, once the Guard has cut what stood in its way.
func show_trees() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Shapes.box(st, Vector3(0, 2.2, 0), Vector3(0.45, 4.8, 0.45), Color(0.10, 0.075, 0.055))
	for q: Array in [[4.6, 3.6, 0.3], [6.6, 2.7, 0.9], [8.3, 1.6, 0.1]]: Shapes._octa(st, Vector3(0, q[0], 0), Vector3(q[1] * 0.62, 1.7, q[1] * 0.62), q[2], Color(0.075, 0.085, 0.05))
	st.generate_normals(); _many(st.commit(), trees, 0.75, 1.3)

func _many(mesh: Mesh, at: Array[Vector3], lo: float, hi: float) -> void:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = false; m.roughness = 0.95
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = at.size()
	for i in at.size():
		var f := fposmod(i * 0.618, 1.0); var p := at[i]; p.y = ground(p.x, p.z) - 0.15
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, f * TAU).scaled(Vector3.ONE * lerpf(lo, hi, fposmod(i * 0.377, 1.0))), p))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; add_child(mi)

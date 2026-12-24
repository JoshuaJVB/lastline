class_name LabField extends Field
## Two copies of the same piece of front, side by side: no-man's-land with craters, two old zigzag ditches, one trench each.
## u = metres from the middle of a side. Everything is made from u and z, so left and right are the same to the centimetre.

const CX := [-112.0, 112.0]     # 224 m apart: a whole number of 2 m and 8 m cells, so the grids match too
const HALF := 76.0
const DITCH := [-38.0, 34.0]
const NESTS := [-46.0, 0.0, 46.0]
const NEST_H := 2.3             # height of a machine gun above the ground before the trench
var pits: Array[Vector3] = []   # u, z, radius

static func side_of(x: float) -> int: return 0 if x < 0.0 else 1

func line_z(_line: int, x: float) -> float:
	return 5.0 * sin((x - CX[side_of(x)]) * 0.035)

func ditch_u(d: int, z: float) -> float:
	var k := fposmod(z / 30.0 + d * 0.5, 2.0); return DITCH[d] + 11.0 * (absf(k - 1.0) * 2.0 - 1.0)

func lane_z(u: float) -> float: return -46.0 + 5.0 * sin(u * 0.045 + 1.0)

func build(rng: RandomNumberGenerator) -> void:
	_heights(rng); _ground_mesh(); _flags(); _forts(rng)

func _heights(rng: RandomNumberGenerator) -> void:
	height.resize(W * H); var mask := PackedFloat32Array(); mask.resize(W * H)
	var no := FastNoiseLite.new(); no.seed = 7; no.frequency = 0.011; no.fractal_octaves = 3
	for c in 58: pits.append(Vector3(rng.randf_range(-72, 72), rng.randf_range(-175, -14), rng.randf_range(3.0, 8.5)))
	for j in range(150, 620):
		var z := j - 500.0
		for i in range(180, 720):
			var x := i - 450.0; var u: float = x - CX[side_of(x)]; var k := j * W + i
			var h := no.get_noise_2d(u, z) * 2.2; var m := 0.0; var cut := 0.0; var bank := 0.0
			var lz := line_z(0, x); var dz := z - lz
			if z > -178.0 and dz < -16.0:      # ditches: near 3 m deep, open to the sky, hidden from the guns except where they point at them
				for d in 2:
					var e := absf(u - ditch_u(d, z))
					if e < 7.5:
						cut = maxf(cut, 2.8 * smoothstep(5.0, 2.8, e)); bank = maxf(bank, 0.55 * smoothstep(1.3, 0.0, absf(e - 6.0)))
				var l := z - lane_z(u)          # the sunken lane: runs across the whole front, its bank towards the trench
				cut = maxf(cut, 3.0 * smoothstep(5.5, 3.2, absf(l))); bank = maxf(bank, 0.7 * smoothstep(1.6, 0.0, absf(l - 6.6)))
				h += bank * (1.0 - minf(cut, 1.0)) - cut; m = minf(m, -0.25 * cut)
			if absf(u) > HALF: h += minf((absf(u) - HALF) * 1.1, 7.0)
			height[k] = h; mask[k] = m
	for s in 2:
		for p in pits:
			var r2 := int(p.z * 1.6)
			for dj in range(-r2, r2 + 1):
				for di in range(-r2, r2 + 1):
					var i := int(p.x + CX[s] + 450.0) + di; var j := int(p.y + 500.0) + dj; var d := sqrt(di * di + dj * dj) / p.z
					if d > 1.6 or j < 0: continue
					height[j * W + i] += (-0.32 * p.z * (1.0 - d * d) if d < 1.0 else 0.10 * p.z * sin((d - 1.0) / 0.6 * PI))
					mask[j * W + i] = minf(mask[j * W + i], -(1.2 - d) if d < 1.2 else 0.0)
	for i in range(180, 720):
		var x := i - 450.0; var lz := line_z(0, x); var base := height[int(lz + 500) * W + i]
		if absf(x - CX[side_of(x)]) > HALF: continue
		for dj in range(-6, 6):
			var j := int(lz + 500.0) + dj; var dz := j - 500.0 - lz; var k := j * W + i
			if absf(dz) < 1.6: height[k] = base - 1.5; mask[k] = 0.55
			elif dz < 0 and dz > -4.2: height[k] = maxf(height[k], base + 0.6); mask[k] = 1.0
			elif dz > 0 and dz < 3.0: height[k] = lerpf(height[k], base + 0.3, 0.7); mask[k] = 0.5
	var rg := PackedFloat32Array(); rg.resize(W * H * 2)
	for k in W * H: rg[k * 2] = height[k]; rg[k * 2 + 1] = mask[k]
	var m := Shapes.mat("res://shaders/ground.gdshader")
	m.set_shader_parameter("hm", ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_RGF, rg.to_byte_array())))
	mats.ground = m

func _flags() -> void:
	flags.resize(GW * GH)
	for j in GH:
		for i in GW:
			var x := i * 2.0 - 449.0
			if absf(x - CX[side_of(x)]) > HALF: flags[j * GW + i] = 1
	nav.region = Rect2i(0, 0, GW, GH); nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; nav.update()
	for k in GW * GH:
		if flags[k] == 1: nav.set_point_solid(Vector2i(k % GW, k / GW))

func _forts(_rng: RandomNumberGenerator) -> void:
	var bag := _m(Color(0.30, 0.25, 0.17)); var iron := _m(Color(0.10, 0.10, 0.10))
	for s in 2:
		for u: float in NESTS:          # sandbagged machine gun nests on the parapet
			var x: float = CX[s] + u; var z := line_z(0, x) + 0.6; var y := ground(x, z + 4.0)
			for a: float in [-0.9, -0.3, 0.3, 0.9]:
				var b := _box(Vector3(x + sin(a) * 2.5, y + 0.9, z - cos(a) * 2.2), Vector3(1.6, 1.9, 0.8), bag); b.rotation.y = -a
		for i in 26:                    # stakes and wire, for scale
			var u := -72.0 + i * 5.8; var x: float = CX[s] + u; var z := line_z(0, x) - 13.0; var y := ground(x, z)
			var b := _box(Vector3(x, y + 0.6, z), Vector3(0.12, 2.2, 0.12), iron); b.rotation.z = 0.5 if i % 2 else -0.5

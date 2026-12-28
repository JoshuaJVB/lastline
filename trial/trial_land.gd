class_name TrialLand extends Land
## The ground of the test field: 100 m of trench, a low swell across the field 70 m out with one gap in it (small bugs vanish behind it, a carnifex does not), two gullies
## that wind down to the enemy, a cross gully behind the swell, and a spur in the middle, so that what can be seen from the left of the trench is not what can be seen from the right. Shapes and sizes are ours.

const HALF := 60.0               # m the field is wide to either side; the trench has men along 50 of them
const TRENCH := -180.0
const FROM := -485               # z the shaped ground runs from and to; the rest is flat
const TO := -80
const GAP := 14.0
const DITCH := [-31.0, 30.0]

func trench(x: float) -> float: return TRENCH + 4.0 * sin(x * 0.045)
func ditch_x(d: int, z: float) -> float: return DITCH[d] + 11.0 * sin(z * 0.042 + d * 2.1) + 4.0 * sin(z * 0.11 + d)
func cross_z(x: float) -> float: return TRENCH - 96.0 + 9.0 * sin(x * 0.05 + 1.0)

func make(s: int) -> void:
	seed_ = s; var r := RandomNumberGenerator.new(); r.seed = 400 + s
	height.resize(W * DEEP); bed_kind.resize(W * DEEP); mask.resize(W * DEEP); flags.resize(GW * ROWS); wood.resize(GW * ROWS)
	var no := FastNoiseLite.new(); no.seed = s * 13; no.frequency = 0.013; no.fractal_octaves = 3
	for z in range(FROM, TO):
		for x in range(-150, 151):
			var out := trench(x) - z      # m before the trench
			var h := no.get_noise_2d(x, z) * 3.0 + 5.5 * smoothstep(-22.0, -58.0, out) + 9.0 * smoothstep(HALF + 3.0, HALF + 34.0, absf(x))
			var hill := 3.4 * exp(-pow((x - 3.0) / 8.0, 2.0)) * smoothstep(16.0, 34.0, out) * smoothstep(84.0, 70.0, out)      # the spur
			var swell := 2.9 * exp(-pow((out - 72.0 - 9.0 * sin(x * 0.055 + 0.8)) / 13.0, 2.0)) * (1.0 - 0.9 * exp(-pow((x - GAP) / 8.0, 2.0)))      # across the whole field, but for one gap
			h += maxf(hill, swell) + 1.8 * exp(-pow((out - 158.0 + 10.0 * sin(x * 0.05)) / 16.0, 2.0)) * (1.0 - 0.8 * exp(-pow((x + 14.0) / 10.0, 2.0)))
			var cut := 0.0
			for d in 2: cut = maxf(cut, smoothstep(7.0, 3.6, absf(x - ditch_x(d, z))) * smoothstep(20.0, 42.0, out))
			cut = maxf(cut, smoothstep(5.5, 2.8, absf(z - cross_z(x))) * smoothstep(HALF + 2.0, HALF - 6.0, absf(x)))
			var k := (z + 500) * W + x + 450; height[k] = h - 4.2 * cut; mask[k] = -0.35 * cut
	for c in 46: _pit(r.randf_range(-HALF, HALF), r.randf_range(-430.0, TRENCH - 14.0), r.randf_range(2.5, 6.5))
	for c in 8: _pit(r.randf_range(-HALF, HALF), r.randf_range(TRENCH + 12.0, -90.0), r.randf_range(2.0, 4.0))
	for x in range(-54, 55):
		var lz := trench(x); var base := height[int(lz + 500.0) * W + x + 450]
		for dj in range(-6, 6):
			var j := int(lz + 500.0) + dj; var dz := j - 500.0 - lz; var k := j * W + x + 450
			if absf(dz) < 1.6: height[k] = base - 1.5; mask[k] = 0.55
			elif dz < 0 and dz > -4.2: height[k] = maxf(height[k], base + 0.5); mask[k] = 1.0
			elif dz > 0 and dz < 3.0: height[k] = lerpf(height[k], base + 0.3, 0.7); mask[k] = 0.5
	nav.region = Rect2i(cell_of(Vector2(-HALF + 3, 0)).x, 8, int(HALF) - 3, 200); nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS; nav.update()

func _pit(cx: float, cz: float, r: float) -> void:
	var n := int(r * 1.6)
	for dj in range(-n, n + 1):
		for di in range(-n, n + 1):
			var k := (int(cz + 500.0) + dj) * W + int(cx + 450.0) + di; var d := sqrt(di * di + dj * dj) / r
			if d > 1.6: continue
			height[k] += (-0.30 * r * (1.0 - d * d) if d < 1.0 else 0.10 * r * sin((d - 1.0) / 0.6 * PI)); mask[k] = minf(mask[k], -(1.1 - d) if d < 1.1 else 0.0)

class_name Figures
## The men and the bugs as low-triangle shapes. Same size, origin and facing as the plain ones in scripts/shapes.gd:
## a man is 1.8 m and looks to -Z, a bug looks to +Z. All shapes are ours.

# parts of a man (UV.x), as in shaders/man.gdshader; UV.y: legs 0 thigh 1 shin 2 boot; coat 0 waist .. 1 hem
enum {BODY, LEG_L, LEG_R, ARMS, COAT, HEAD, GUN}
enum {CLOTH, METAL, LEATHER, LENS, SKIN}       # UV2.x

const MEN := {
	"line": {"coat": Color(0.103, 0.103, 0.089), "trim": Color(0.062, 0.062, 0.055), "helmet": Color(0.072, 0.077, 0.070), "mask": Color(0.096, 0.089, 0.074), "strap": Color(0.048, 0.031, 0.017), "hem": 0.36, "flare": 1.0, "heavy": false, "big": 1.0},
	"grenadier": {"coat": Color(0.034, 0.044, 0.066), "trim": Color(0.036, 0.038, 0.043), "helmet": Color(0.130, 0.122, 0.103), "mask": Color(0.173, 0.158, 0.130), "strap": Color(0.043, 0.029, 0.019), "hem": 0.58, "flare": 0.92, "heavy": true, "big": 1.05},
	"bold": {"coat": Color(0.144, 0.118, 0.074), "trim": Color(0.082, 0.062, 0.038), "helmet": Color(0.065, 0.074, 0.055), "mask": Color(0.149, 0.130, 0.096), "strap": Color(0.038, 0.024, 0.014), "hem": 0.40, "flare": 1.28, "heavy": false, "big": 1.22},
}

static func man(kind: String) -> Forge:
	var o: Dictionary = MEN[kind]; var f := Forge.new(); var bold := kind == "bold"; var heavy: bool = o.heavy; var big: float = o.big
	var n := 6 if bold else 8
	for s: float in [-1.0, 1.0]:                                  # legs: breeches, puttees, boots
		var id := LEG_L if s < 0.0 else LEG_R; var x := 0.115 * s
		f.part(id, 0).made(CLOTH, o.trim).loft([[Vector3(x, 0.88, 0), 0.115, 0.13], [Vector3(x, 0.43, -0.01), 0.085, 0.095]], 5, true, 0)
		f.part(id, 1).made(CLOTH, o.coat.lerp(o.strap, 0.35)).loft([[Vector3(x, 0.47, -0.01), 0.088, 0.095], [Vector3(x, 0.10, 0.015), 0.068, 0.075]], 5, true, 0)
		f.part(id, 2).made(LEATHER, Color(0.035, 0.03, 0.025)).loft([[Vector3(x, 0.06, 0.09), 0.075, 0.085], [Vector3(x, 0.055, -0.08), 0.08, 0.075], [Vector3(x, 0.035, -0.19), 0.06, 0.045]], 4)
	# greatcoat: skirt from the belt down, then chest
	var fl: float = o.flare; var hem: float = o.hem
	f.part(COAT).made(CLOTH, o.coat).loft([[Vector3(0, 1.0, 0.0), 0.20, 0.145, 0.0], [Vector3(0, (1.0 + hem) * 0.5, 0.01), 0.25 * fl, 0.20 * fl, 0.5], [Vector3(0, hem, 0.025), 0.31 * fl, 0.265 * fl, 1.0]], n, true, 0)
	f.part(COAT).made(CLOTH, o.trim)                              # the opening in front, dark
	var ym := (1.0 + hem) * 0.5; var cut := [Vector3(0, 0.96, -0.150), Vector3(-0.03, ym, 0.0 - 0.186 * fl), Vector3(0.03, ym, 0.0 - 0.186 * fl), Vector3(-0.075, hem + 0.005, 0.015 - 0.255 * fl), Vector3(0.075, hem + 0.005, 0.015 - 0.255 * fl)]
	f.tri([cut[0], cut[1], cut[2]], Vector3.FORWARD, [], [0.0, 0.5, 0.5]); f.tri([cut[1], cut[3], cut[4]], Vector3.FORWARD, [], [0.5, 1.0, 1.0]); f.tri([cut[1], cut[4], cut[2]], Vector3.FORWARD, [], [0.5, 1.0, 0.5])
	f.part(BODY).made(CLOTH, o.coat).loft([[Vector3(0, 0.98, 0), 0.205, 0.15], [Vector3(0, 1.22, 0), 0.235, 0.17], [Vector3(0, 1.44, 0.01), 0.20, 0.13], [Vector3(0, 1.52, 0.02), 0.09, 0.08]], n, true, 0)
	f.made(LEATHER, o.strap).loft([[Vector3(0, 0.965, 0), 0.222, 0.166], [Vector3(0, 1.03, 0), 0.222, 0.166]], n, false, 0)
	for s: float in [-1.0, 1.0]: f.box(Vector3(0.13 * s, 0.97, -0.165), Vector3(0.10, 0.12, 0.07))      # pouches
	# collar turned up
	f.made(CLOTH, o.trim).loft([[Vector3(0, 1.45, 0.01), 0.15, 0.13], [Vector3(0, 1.56, 0.025), 0.12, 0.115]], 6, false, 0)
	# pack, bedroll over it
	f.made(LEATHER, o.strap.lerp(o.coat, 0.4)); f.box(Vector3(0, 1.23, 0.255), Vector3(0.34, 0.40, 0.20), 0.92)
	f.made(CLOTH, o.coat.lerp(Color(0.33, 0.29, 0.21), 0.55)).loft([[Vector3(-0.24, 1.475, 0.245), 0.075, 0.075], [Vector3(0.24, 1.475, 0.245), 0.075, 0.075]], 6, true)
	f.made(METAL, o.helmet * 0.8); f.box(Vector3(0.19, 1.0, 0.20), Vector3(0.11, 0.17, 0.10))                 # canteen
	if heavy:                                                      # armour over the coat, trench plates
		f.made(METAL, o.helmet).loft([[Vector3(0, 1.08, -0.075), 0.20, 0.125], [Vector3(0, 1.27, -0.09), 0.225, 0.135], [Vector3(0, 1.43, -0.06), 0.17, 0.10]], 6, false, 3, 0.0)
		f.made(METAL, o.helmet * 0.85); f.box(Vector3(0, 0.90, -0.20), Vector3(0.24, 0.14, 0.05), 1.2)
	# mask box on the chest and the hose up to it
	f.made(METAL, o.helmet * 0.7); f.box(Vector3(0.0, 1.20, -0.215 if heavy else -0.19), Vector3(0.17, 0.17, 0.10))
	var z0 := -0.27 if heavy else -0.24
	f.made(LEATHER, o.mask * 0.45).loft([[Vector3(0.02, 1.26, z0), 0.035, 0.035], [Vector3(0.05, 1.42, z0 - 0.035), 0.035, 0.035], [Vector3(0.0, 1.565, -0.185), 0.035, 0.035]], 4, true, 0)
	# shoulders
	for s: float in [-1.0, 1.0]:
		var w := 1.35 if heavy else (1.2 if bold else 1.0)
		f.made(METAL if heavy or bold else CLOTH, o.helmet if heavy or bold else o.coat).loft([[Vector3(0.17 * s, 1.475, 0.01), 0.10 * w, 0.115 * w], [Vector3(0.29 * s, 1.41, 0.0), 0.10 * w, 0.12 * w], [Vector3(0.33 * s, 1.30, 0.0), 0.05 * w, 0.10 * w]], 6 if heavy else 5, not heavy, 1)
	# head: mask with round eyes, canister, helmet with a brim down over the neck and a ridge along the top
	f.part(HEAD).made(SKIN, o.mask).loft([[Vector3(0, 1.49, -0.03), 0.075, 0.08], [Vector3(0, 1.59, -0.04), 0.095, 0.115], [Vector3(0, 1.72, -0.025), 0.10, 0.115]], 6, true, 0)
	f.made(METAL, o.mask * 0.4).loft([[Vector3(0, 1.575, -0.13), 0.045, 0.045], [Vector3(0, 1.56, -0.21), 0.05, 0.05]], 6, false, 2)
	for s: float in [-1.0, 1.0]: f.made(LENS, Color(0.62, 0.50, 0.24)).loft([[Vector3(0.048 * s, 1.655, -0.125), 0.036, 0.036], [Vector3(0.05 * s, 1.655, -0.163), 0.031, 0.031]], 6, false, 2)
	var h := big; var top := 1.695
	f.made(METAL, o.helmet).loft([[Vector3(0, top - 0.055 * h, 0.02), 0.205 * h, 0.225 * h], [Vector3(0, top - 0.005, 0.005), 0.150 * h, 0.172 * h], [Vector3(0, top + 0.075 * h, 0.005), 0.130 * h, 0.150 * h], [Vector3(0, top + 0.13 * h, 0.01), 0.06 * h, 0.08 * h]], 8, true, 2)
	if not bold: f.made(METAL, o.helmet * 1.15).loft([[Vector3(0, top + 0.05 * h, -0.165 * h), 0.016, 0.02], [Vector3(0, top + 0.155 * h, -0.02), 0.022, 0.03], [Vector3(0, top + 0.05 * h, 0.175 * h), 0.016, 0.02]], 4)
	# arms and the lasgun, held at the shoulder; the shader lowers the whole group
	f.part(ARMS)
	for a: Array in [[Vector3(0.27, 1.40, 0.0), Vector3(0.30, 1.16, -0.13), Vector3(0.12, 1.29, -0.27)], [Vector3(-0.27, 1.40, 0.0), Vector3(-0.20, 1.17, -0.30), Vector3(0.05, 1.31, -0.60)]]:
		f.made(CLOTH, o.coat).loft([[a[0], 0.075, 0.08], [a[1], 0.068, 0.07], [a[2], 0.055, 0.055]], 5, true, 0)
		f.made(LEATHER, o.strap); f.box(a[2], Vector3(0.09, 0.09, 0.11))
	f.part(GUN).made(LEATHER, Color(0.12, 0.07, 0.035)).loft([[Vector3(0.09, 1.33, 0.03), 0.03, 0.09], [Vector3(0.09, 1.37, -0.26), 0.03, 0.055]], 4)
	f.made(METAL, Color(0.05, 0.05, 0.055)); f.box(Vector3(0.09, 1.38, -0.44), Vector3(0.06, 0.11, 0.40)); f.box(Vector3(0.09, 1.28, -0.40), Vector3(0.045, 0.14, 0.09))
	f.loft([[Vector3(0.09, 1.395, -0.62), 0.024, 0.024], [Vector3(0.09, 1.395, -1.02), 0.02, 0.02]], 4, false, 2)
	f.made(METAL, Color(0.42, 0.42, 0.44)).loft([[Vector3(0.09, 1.365, -0.94), 0.010, 0.026], [Vector3(0.09, 1.37, -1.27), 0.0, 0.0]], 4, false, 0)
	return f

# --- the bugs. Parts: 0 trunk, 1..4 legs (left front, right front, left hind, right hind; UV.y 0 thigh 1 shin 2 foot), 5 left scythe, 6 right, 7 head, 8 jaw, 9 tail (UV.y along it), 10 small arms
enum {TRUNK, SCY_L = 5, SCY_R, SKULL, JAW, TAIL, HANDS}
enum {FLESH, SHELL, BONE, EYE, MAW}

## Joints seen from the side (forward, up): hip, knee, hock, toe of the front and hind pair. Front pair all zero = it has none.
const BUGS := {
	"runner": {"rig": [Vector2(), Vector2(), Vector2(), Vector2(), Vector2(-0.22, 0.90), Vector2(0.14, 0.66), Vector2(-0.24, 0.36), Vector2(0.02, 0.0)], "reach": 0.52, "shoulder": Vector2(0.42, 1.20), "neck": Vector2(0.62, 1.14), "lift": 0.93,
		"shell": Color(0.071, 0.014, 0.034), "edge": Color(0.223, 0.087, 0.093), "flesh": Color(0.223, 0.167, 0.133), "bone": Color(0.372, 0.310, 0.223)},
	"stalker": {"rig": [Vector2(0.34, 0.80), Vector2(0.66, 0.98), Vector2(0.62, 0.40), Vector2(0.74, 0.0), Vector2(-0.38, 0.80), Vector2(-0.10, 0.98), Vector2(-0.52, 0.42), Vector2(-0.40, 0.0)], "reach": 0.42, "shoulder": Vector2(0.55, 1.05), "neck": Vector2(0.72, 0.92), "lift": 0.80,
		"shell": Color(0.025, 0.021, 0.034), "edge": Color(0.105, 0.074, 0.143), "flesh": Color(0.161, 0.053, 0.046), "bone": Color(0.310, 0.273, 0.223)},
	"reaper": {"rig": [Vector2(), Vector2(), Vector2(), Vector2(), Vector2(-0.12, 0.92), Vector2(0.20, 0.62), Vector2(-0.18, 0.36), Vector2(0.06, 0.0)], "reach": 0.48, "shoulder": Vector2(0.22, 1.42), "neck": Vector2(0.36, 1.50), "lift": 0.95,
		"shell": Color(0.105, 0.022, 0.017), "edge": Color(0.260, 0.124, 0.062), "flesh": Color(0.310, 0.273, 0.211), "bone": Color(0.053, 0.040, 0.043)},
}

static func bug(kind: String, far := 0) -> Forge:
	var f := Forge.new(); var o: Dictionary = BUGS[kind]; var rig: Array = o.rig
	for q in 4:                                                     # legs
		var pair := q / 2; var s := -1.0 if q % 2 == 0 else 1.0; var h: Vector2 = rig[pair * 4]; if h == Vector2(): continue
		var wide: Array = [0.17, 0.42, 0.44, 0.46] if kind == "stalker" else [0.13, 0.23, 0.21, 0.21]; var j := []
		for k in 4: var r: Vector2 = rig[pair * 4 + k]; j.append(Vector3(wide[k] * s, r.y, r.x))
		if far == 2:
			f.part(q + 1, 0).made(FLESH).tri([j[0] + Vector3(0, 0.05, 0.10), j[0] - Vector3(0, 0, 0.12), j[1]], Vector3(s, 0, 0)); f.part(q + 1, 1).tri([j[1] + Vector3(0, 0.05, 0), j[2] - Vector3(0, 0, 0.04), j[2] + Vector3(0, 0, 0.05)], Vector3(s, 0, 0)); f.part(q + 1, 2).tri([j[2] - Vector3(0, 0, 0.04), j[2] + Vector3(0, 0, 0.05), j[3]], Vector3(s, 0, 0)); continue
		var n := 4 if far == 0 else 3
		if far == 1: f.part(q + 1, 2).made(BONE).tri([j[2] - Vector3(0, 0, 0.05), j[2] + Vector3(0, 0.03, 0.05), j[3] + Vector3(0, 0, 0.10)], Vector3(s, 0, 0))
		f.part(q + 1, 0).made(SHELL if kind == "stalker" else FLESH).loft([[j[0], 0.115, 0.20], [j[1], 0.065, 0.075]], n, false, 0)
		f.part(q + 1, 1).made(FLESH).loft([[j[1] + (j[1] - j[2]) * 0.12, 0.068, 0.085], [j[2], 0.042, 0.05]], n, false, 0)
		if far == 0: f.part(q + 1, 2).made(BONE).loft([[j[2] + (j[2] - j[3]) * 0.15, 0.04, 0.05], [j[3] + Vector3(0, 0.03, 0), 0.03, 0.03], [j[3] + Vector3(0, 0, 0.16), 0.0, 0.0]], n, false, 0)
	match kind:
		"runner": _runner(f, far)
		"stalker": _stalker(f, far)
		"reaper": _reaper(f, far)
	return f

## A scythe: upper arm to the elbow, then a blade through the given points, flat and sharp on the inside.
static func _scythe(f: Forge, id: int, s: float, far: int, pts: Array, fat := 1.0) -> void:
	var p := pts.map(func(v: Vector3) -> Vector3: return Vector3(v.x * s, v.y, v.z)); f.part(id)
	if far == 2:
		f.made(BONE).tri([p[1], p[2], p[-1]], Vector3(s, 0.3, 0)); f.made(FLESH).tri([p[0], p[1], p[1] + Vector3(0, -0.10, 0.08)], Vector3(s, 0, 0)); return
	if far == 1:
		var d := Vector3(0, -0.09, 0.05) * fat; f.made(FLESH).tri([p[0], p[1], p[1] + d], Vector3(s, 0, 0)); f.tri([p[0], p[1] + d, p[0] + Vector3(0, -0.12, 0)], Vector3(s, 0, 0))
		var low: Vector3 = p[3] + Vector3(0, -0.10, -0.10) * fat; f.made(BONE).tri([p[1] + d, p[2], low], Vector3(s, 0.3, 0)); f.tri([p[2], p[3], low], Vector3(s, 0.3, 0)); f.tri([low, p[3], p[-1]], Vector3(s, 0.3, 0)); return
	f.made(FLESH).loft([[p[0], 0.075 * fat, 0.085 * fat], [p[1], 0.05 * fat, 0.055 * fat]], 4 if far == 0 else 3, false, 0)
	var r := [[p[1], 0.05 * fat, 0.055 * fat]]; for i in range(2, p.size() - 1): r.append([p[i], 0.035 * fat, 0.105 * fat * (1.0 - 0.25 * (i - 2))])
	r.append([p[-1], 0.0, 0.0]); f.made(BONE).loft(r, 4 if far == 0 else 3, false, 0, 0.0)

static func _head(f: Forge, far: int, at: Vector3, long: float, big: float, crest: float) -> void:
	f.part(SKULL)
	if far == 2:
		f.made(SHELL).tri([at + Vector3(-0.15 * big, 0.02, 0.05), at + Vector3(0.15 * big, 0.02, 0.05), at + Vector3(0, -0.10, long)], Vector3.UP); f.tri([at + Vector3(-0.13 * big, 0.02, 0.1), at + Vector3(0.13 * big, 0.02, 0.1), at + Vector3(0, 0.22, -crest)], Vector3.UP); return
	f.made(FLESH).loft([[at + Vector3(0, 0, -0.02), 0.10 * big, 0.10 * big], [at + Vector3(0, 0.03, long * 0.35), 0.135 * big, 0.11 * big], [at + Vector3(0, -0.06, long), 0.05 * big, 0.045 * big]], 6 if far == 0 else 4, false, 2)
	# crest: a long plate from the brow back over the neck
	f.made(SHELL, Color.WHITE, 1.0); var brow := at + Vector3(0, 0.02, long * 0.88); var back := at + Vector3(0, 0.20 + crest * 0.25, -crest)
	for s: float in [-1.0, 1.0]:
		var side := at + Vector3(0.20 * big * s, 0.05, long * 0.22); var ridge := at + Vector3(0, 0.17 * big, long * 0.30)
		f.tri([brow, side, ridge], Vector3(s, 1.5, 0.2)); f.tri([ridge, side, back], Vector3(s, 1.5, 0)); if far == 0: f.tri([side, back, at + Vector3(0, 0.02, -0.02)], Vector3(s, -1, -0.5))
		if far == 0:
			f.made(EYE).tri([at + Vector3(0.115 * big * s, 0.06, long * 0.42), at + Vector3(0.075 * big * s, 0.005, long * 0.72), at + Vector3(0.115 * big * s, 0.0, long * 0.48)], Vector3(s, 0.2, 0.5))
			f.made(BONE); for t in 3: var z := long * (0.62 + 0.15 * t); var w := lerpf(0.10, 0.045, t / 2.0) * big; f.tri([at + Vector3(w * s, -0.05, z - 0.03), at + Vector3(w * s, -0.055, z + 0.035), at + Vector3(w * s * 0.9, -0.15, z + 0.02)], Vector3(s, 0, 0))
			f.made(SHELL)
	f.part(JAW).made(MAW); var j := at + Vector3(0, -0.10, long * 0.22)
	if far == 1: f.tri([j + Vector3(-0.08 * big, 0, 0), j + Vector3(0.08 * big, 0, 0), j + Vector3(0, -0.13, long * 0.60)], Vector3.UP); return
	f.loft([[j, 0.085 * big, 0.04], [j + Vector3(0, -0.13, long * 0.60), 0.035 * big, 0.025]], 4 if far == 0 else 3, false, 2)
	if far == 0: f.made(BONE); for s: float in [-1.0, 1.0]: f.tri([j + Vector3(0.04 * s, -0.10, long * 0.48), j + Vector3(0.035 * s, -0.12, long * 0.60), j + Vector3(0.035 * s, 0.01, long * 0.58)], Vector3(s, 0, 0))

static func _tail(f: Forge, far: int, pts: Array, r: float, tip: bool) -> void:
	f.part(TAIL).made(FLESH)
	if far == 2: f.tri([pts[0] + Vector3(-r, 0.02, 0), pts[0] + Vector3(r, 0.02, 0), pts[-1]], Vector3.UP, [], [0.0, 0.0, 1.0]); return
	if far == 1: var e := [pts[0] + Vector3(-r, 0, 0), pts[0] + Vector3(r, 0, 0), pts[1] + Vector3(r * 0.6, 0, 0), pts[1] + Vector3(-r * 0.6, 0, 0)]; f.tri([e[0], e[1], e[2]], Vector3.UP, [], [0.0, 0.0, 0.5]); f.tri([e[0], e[2], e[3]], Vector3.UP, [], [0.0, 0.5, 0.5]); f.tri([e[3], e[2], pts[-1]], Vector3.UP, [], [0.5, 0.5, 1.0]); return
	var rings := []; for i in pts.size(): var a := float(i) / (pts.size() - 1); rings.append([pts[i], r * (1.0 - a), r * (1.0 - a), a])
	f.loft(rings, 4 if far == 0 else 3, false, 0)
	if tip and far == 0: f.part(TAIL, 1.0).made(BONE); var root: Vector3 = pts[-1].lerp(pts[-2], 0.45); for s: float in [-1.0, 1.0]: f.tri([root, pts[-1] + Vector3(0.10 * s, 0.03, 0.02), pts[-1] + Vector3(0, 0.10, -0.24)], Vector3(s * 0.2, 1, 0), [], [0.85, 1.0, 1.0])

static func _plates(f: Forge, far: int, list: Array) -> void:     # [front, back, half width, drop, height]
	f.part(TRUNK).made(SHELL)
	for p: Array in list: f.plate(p[0], p[1], p[2], p[3], p[4])

## Low and stretched out, head first, talons ahead of it.
static func _runner(f: Forge, far: int) -> void:
	f.part(TRUNK).made(FLESH); var sp := [[Vector3(0, 0.88, -0.45), 0.08, 0.09], [Vector3(0, 0.93, -0.22), 0.16, 0.17], [Vector3(0, 0.96, 0.08), 0.125, 0.15], [Vector3(0, 1.07, 0.38), 0.20, 0.215], [Vector3(0, 1.15, 0.66), 0.09, 0.10]]
	if far < 2: f.loft(sp if far == 0 else [sp[0], sp[2], sp[3], sp[4]], 6 if far == 0 else 4, false, 0)
	if far == 2: f.made(SHELL).plate(Vector3(0, 1.20, 0.72), Vector3(0, 1.0, -0.60), 0.27, 0.22, 0.20); f.made(FLESH).tri([Vector3(0.2, 1.0, 0.35), Vector3(-0.2, 1.0, 0.35), Vector3(0, 0.78, -0.3)], Vector3.DOWN)
	elif far == 1: _plates(f, far, [[Vector3(0, 1.22, 0.70), Vector3(0, 1.36, -0.02), 0.30, 0.16, 0.11], [Vector3(0, 1.14, 0.18), Vector3(0, 1.22, -0.52), 0.25, 0.18, 0.08]])
	else: _plates(f, far, [[Vector3(0, 1.22, 0.72), Vector3(0, 1.44, 0.14), 0.31, 0.17, 0.10], [Vector3(0, 1.20, 0.36), Vector3(0, 1.36, -0.16), 0.27, 0.19, 0.07], [Vector3(0, 1.12, 0.06), Vector3(0, 1.25, -0.42), 0.23, 0.17, 0.06], [Vector3(0, 1.05, -0.22), Vector3(0, 1.08, -0.72), 0.17, 0.13, 0.05]])
	_head(f, far, Vector3(0, 1.17, 0.66), 0.56, 1.0, 0.30)
	for s: float in [-1.0, 1.0]:
		_scythe(f, SCY_L if s < 0.0 else SCY_R, s, far, [Vector3(0.19, 1.22, 0.42), Vector3(0.44, 1.56, 0.28), Vector3(0.45, 1.62, 0.66), Vector3(0.40, 1.42, 1.06), Vector3(0.30, 0.96, 1.36)])
		if far == 0: f.part(HANDS).made(FLESH).loft([[Vector3(0.15 * s, 0.98, 0.46), 0.045, 0.05], [Vector3(0.27 * s, 0.76, 0.60), 0.035, 0.035]], 3, false, 0); f.made(BONE).loft([[Vector3(0.27 * s, 0.76, 0.60), 0.035, 0.04], [Vector3(0.15 * s, 0.66, 0.94), 0.0, 0.0]], 3, false, 0)
	_tail(f, far, [Vector3(0, 0.90, -0.42), Vector3(0, 0.80, -0.82), Vector3(0, 0.86, -1.22), Vector3(0, 1.02, -1.62)] if far == 0 else [Vector3(0, 0.90, -0.42), Vector3(0, 0.80, -0.95), Vector3(0, 1.02, -1.62)], 0.11, true)

## Six limbs, broad and low: four spread legs, a wide hood of plates, short thick talons in front of a wide head.
static func _stalker(f: Forge, far: int) -> void:
	f.part(TRUNK).made(FLESH); var sp := [[Vector3(0, 0.74, -0.78), 0.07, 0.07], [Vector3(0, 0.78, -0.42), 0.24, 0.19], [Vector3(0, 0.80, 0.10), 0.19, 0.17], [Vector3(0, 0.88, 0.48), 0.25, 0.20], [Vector3(0, 0.92, 0.76), 0.12, 0.11]]
	if far < 2: f.loft(sp if far == 0 else [sp[0], sp[1], sp[3], sp[4]], 6 if far == 0 else 4, false, 0)
	if far == 2: f.made(SHELL).plate(Vector3(0, 1.0, 0.85), Vector3(0, 0.95, -0.85), 0.42, 0.22, 0.24); f.made(FLESH).tri([Vector3(0.24, 0.8, 0.5), Vector3(-0.24, 0.8, 0.5), Vector3(0, 0.62, -0.5)], Vector3.DOWN)
	elif far == 1: _plates(f, far, [[Vector3(0, 1.02, 0.86), Vector3(0, 1.26, 0.0), 0.44, 0.20, 0.16], [Vector3(0, 1.02, 0.12), Vector3(0, 0.98, -0.86), 0.36, 0.20, 0.13]])
	else: _plates(f, far, [[Vector3(0, 1.02, 0.88), Vector3(0, 1.30, 0.16), 0.46, 0.21, 0.13], [Vector3(0, 1.08, 0.38), Vector3(0, 1.22, -0.18), 0.40, 0.21, 0.09], [Vector3(0, 1.02, 0.02), Vector3(0, 1.10, -0.54), 0.36, 0.20, 0.08], [Vector3(0, 0.95, -0.34), Vector3(0, 0.92, -0.98), 0.26, 0.17, 0.07]])
	_head(f, far, Vector3(0, 0.93, 0.74), 0.50, 1.25, 0.18)
	for s: float in [-1.0, 1.0]:
		_scythe(f, SCY_L if s < 0.0 else SCY_R, s, far, [Vector3(0.24, 1.02, 0.56), Vector3(0.52, 1.34, 0.62), Vector3(0.50, 1.32, 0.98), Vector3(0.40, 1.04, 1.28), Vector3(0.26, 0.60, 1.42)], 1.3)
		if far == 0: f.part(TRUNK).made(BONE); for k in 3: f.tri([Vector3((0.36 - k * 0.04) * s, 0.94 - k * 0.03, 0.34 - k * 0.40), Vector3((0.30 - k * 0.04) * s, 1.02 - k * 0.03, 0.10 - k * 0.40), Vector3((0.60 - k * 0.05) * s, 1.12 - k * 0.04, 0.0 - k * 0.42)], Vector3(s, 1, 0))
	_tail(f, far, [Vector3(0, 0.76, -0.72), Vector3(0, 0.72, -1.08), Vector3(0, 0.84, -1.45)], 0.09, false)

## Upright, arched over, very long talons held high like a mantis; pale body, dark blades.
static func _reaper(f: Forge, far: int) -> void:
	f.part(TRUNK).made(FLESH); var sp := [[Vector3(0, 0.84, -0.30), 0.08, 0.09], [Vector3(0, 0.95, -0.12), 0.14, 0.15], [Vector3(0, 1.16, -0.02), 0.095, 0.115], [Vector3(0, 1.40, 0.10), 0.19, 0.19], [Vector3(0, 1.52, 0.36), 0.08, 0.09]]
	if far < 2: f.loft(sp if far == 0 else [sp[0], sp[2], sp[3], sp[4]], 6 if far == 0 else 4, false, 0)
	if far == 2: f.made(SHELL).plate(Vector3(0, 1.62, 0.42), Vector3(0, 0.98, -0.62), 0.28, 0.10, 0.26); f.made(FLESH).tri([Vector3(0.17, 1.35, 0.22), Vector3(-0.17, 1.35, 0.22), Vector3(0, 0.80, -0.05)], Vector3(0, 0, 1))
	elif far == 1: _plates(f, far, [[Vector3(0, 1.60, 0.42), Vector3(0, 1.78, -0.34), 0.31, 0.16, 0.12], [Vector3(0, 1.50, -0.02), Vector3(0, 1.20, -0.64), 0.23, 0.12, 0.10]])
	else: _plates(f, far, [[Vector3(0, 1.60, 0.44), Vector3(0, 1.88, -0.22), 0.32, 0.18, 0.09], [Vector3(0, 1.58, 0.12), Vector3(0, 1.62, -0.44), 0.27, 0.17, 0.09], [Vector3(0, 1.40, -0.08), Vector3(0, 1.32, -0.56), 0.21, 0.13, 0.08], [Vector3(0, 1.16, -0.16), Vector3(0, 1.02, -0.60), 0.16, 0.10, 0.06]])
	_head(f, far, Vector3(0, 1.50, 0.34), 0.50, 0.95, 0.46)
	for s: float in [-1.0, 1.0]:
		_scythe(f, SCY_L if s < 0.0 else SCY_R, s, far, [Vector3(0.19, 1.46, 0.18), Vector3(0.50, 1.88, 0.14), Vector3(0.52, 1.96, 0.60), Vector3(0.46, 1.70, 1.06), Vector3(0.34, 1.14, 1.34)], 1.05)
		if far == 0: f.part(HANDS).made(FLESH).loft([[Vector3(0.13 * s, 1.20, 0.18), 0.04, 0.045], [Vector3(0.27 * s, 0.96, 0.34), 0.03, 0.03]], 3, false, 0); f.made(BONE).loft([[Vector3(0.27 * s, 0.96, 0.34), 0.03, 0.035], [Vector3(0.13 * s, 0.90, 0.72), 0.0, 0.0]], 3, false, 0)
	_tail(f, far, [Vector3(0, 0.86, -0.28), Vector3(0, 0.62, -0.66), Vector3(0, 0.50, -1.10), Vector3(0, 0.62, -1.50)] if far == 0 else [Vector3(0, 0.86, -0.28), Vector3(0, 0.54, -0.85), Vector3(0, 0.62, -1.50)], 0.10, true)

static func bug_material(kind: String, m: ShaderMaterial) -> void:
	var o: Dictionary = BUGS[kind]; m.shader = load("res://shaders/bug.gdshader")
	m.set_shader_parameter("rig", PackedVector2Array(o.rig)); for k in ["reach", "shoulder", "neck", "lift"]: m.set_shader_parameter(k, o[k])
	for k in ["shell", "edge", "flesh", "bone"]: m.set_shader_parameter(k + "_col", Vector3(o[k].r, o[k].g, o[k].b))

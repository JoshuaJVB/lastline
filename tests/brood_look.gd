extends "res://tests/posts.gd"
## Broods at work, as the player sees them and from close: a gun brood shooting, fighters going in, fighters in a trench.  --test=brood_look -> _scratch/post_brood_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; var h := f.hive; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); var todo := ["gun", "charge", "trench"]; f.rate = 3
	while todo.size() > 0 and f.clock < 260.0:
		await get_tree().process_frame
		for s in h.beasts:
			if not s.alive: continue
			var n := ""; var off := f.hold_z(s.pos.x) - s.pos.y
			if s.kind == Overmind.GUN and f.clock - s.shot < 0.12 and s.left == 1: n = "gun"
			elif s.charge and s.struck < 0.0 and off < 45.0 and off > 12.0 and f.clock > 40.0 and h.living(h.broods[s.brood]) > 1: n = "charge"
			elif s.charge and f.clock - s.struck < 0.15 and s.kills > 0: n = "trench"
			if n == "" or not n in todo: continue
			todo.erase(n); f.paused = true; var p := Vector3(s.pos.x, s.y, s.pos.y); print("LOOK %s at %.1f s, brood %d, %d m before the line, %d kills" % [n, f.clock, s.brood, off, s.kills])
			var e := Vector3(9, 5, -13) if n == "gun" else Vector3(-8, 5, 12); e.y = maxf(land_y(p + e) + 3.0 - p.y, 4.0)
			await shot("brood_%s_near" % n, p + Vector3(0, 1.6, 0), e); await shot("brood_%s_high" % n, p, Vector3(0, 45, 45)); f.paused = false; break
	get_tree().quit()
func land_y(p: Vector3) -> float: return m.land.ground(p.x, p.z)

extends "res://tests/posts.gd"
## The Warriors in the battle, from the front and from the player's height: --test=lead [--at=20] -> _scratch/post_lead_<n>_near|high.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; while f.clock < float(m.arg("at", "20")): await get_tree().process_frame
	f.paused = true; for c in [m.info, m.help, m.news, m.strip]: c.visible = false
	cam = Camera3D.new(); cam.fov = 45; cam.near = 0.1; cam.far = 2000; add_child(cam); cam.make_current(); var l: Looks = f.find_children("*", "Looks", true, false)[0]
	for a in l.leaders._all:
		var w: Dictionary = a.w; var p: Vector3 = a.n.position; var g := m.land.ground(w.pos.x, w.pos.y); print("LEAD %d alive %s at %s, feet %.2f m from the ground, old one shown %s, model %.2f m from its place, faces %s" % [w.q, w.alive, w.pos, p.y - g, w.body.visible, Vector2(p.x, p.z).distance_to(w.pos), a.n.basis.z])
		var o: Vector3 = Basis(Vector3.UP, 0.5) * a.n.basis.z.normalized() * 8.5; o.y = maxf(m.land.ground(p.x + o.x, p.z + o.z) + 2.6 - p.y - 1.8, 1.5)
		await shot("lead_%d_near" % w.q, p + Vector3(0, 1.8, 0), o); await shot("lead_%d_high" % w.q, p, Vector3(0, 28, 34))
	get_tree().quit()

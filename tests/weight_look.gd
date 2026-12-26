extends "res://tests/posts.gd"
## The whole front from where the player's camera starts, no text on it.  --test=weight_look --at=45,100,150 -> _scratch/post_weight_*.jpg
func _ready() -> void:
	m = get_parent(); var f := m.fight; for c in [m.info, m.help, m.strip, m.news]: c.visible = false
	m.add_child((load("res://tests/weight.gd") as GDScript).new())
	for t: String in m.arg("at", "50,100,150,200,250").split(","):
		while f.clock < float(t): await get_tree().process_frame
		f.paused = true; for i in 4: await get_tree().process_frame
		var im := get_viewport().get_texture().get_image(); im.save_jpg("res://_scratch/post_weight_%s_%s.jpg" % [m.arg("tag", "a"), t], 0.9); f.paused = false

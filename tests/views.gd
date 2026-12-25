extends Node
## Four pictures of a battle under way: the whole position, the front from low down, the country behind, the foot of a supply trench.  --at=75
func _ready() -> void:
	var m: Front = get_parent(); while m.fight.clock < float(m.arg("at", "75")): await get_tree().process_frame
	m.fight.paused = true; m.show_view(0); m.info.visible = false; m.help.visible = false; m.news.visible = false; m.strip.visible = false
	for v: Array in [["whole", Vector3(0, 0, -150), 430.0], ["front", m.fight.hottest() + Vector3(0, 0, -25), 120.0], ["rear", Vector3(0, 0, 330), 700.0], ["supply", Vector3(m.plan.links[8][-1].x, 0, m.plan.links[8][-1].y - 25.0), 130.0]]:
		m.cam.set_tactical(true); m.cam.focus = v[1]; m.cam.dist = v[2]
		for i in 40: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("res://_scratch/v_%s.jpg" % v[0], 0.85)
	get_tree().quit()

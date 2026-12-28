class_name Scarp extends Front
## The cliff wall. Three positions, the breach, the spur and the canyon, each laid out for its own ground by the same planner (tools/siting.py, Siting) and held by the same
## men as the front (Garrison). They are not joined; where one can see before another they help with fire. No Warriors: the ground leads the swarm. Numbers are ours.

var rise := 4.0                  # so many more bugs a second with every second
var start := 1200.0              # a second, on three openings of together 380 m; the front has 1880 on 880 m
var clock: float:
	get: return fight.clock if fight else 0.0
var horde: Horde:
	get: return fight.horde if fight else null

func _new_land() -> Land: return ScarpLand.new()
func _new_plan() -> Defence: var p := Siting.new(); p.file = "res://scarp/plan.json"; p.only = arg("only", ""); return p
func _new_strip() -> Strip: return Roll.new(fight)
func _doors() -> Array: return []
func _rules(b: Battle) -> void: b.led = false; b.what = "wall"; start = float(arg("inflow", str(start))); rise = float(arg("rise", str(rise))); b.inflow = start; number = int(arg("seed", "1"))

func overview() -> void: _look(Vector3(40, 10, -60), 560.0, PI)      # from the enemy's side the wall shows its face
func _look(at: Vector3, far: float, turn: float) -> void: cam.set_tactical(true); cam.focus = at; cam.dist = far; cam.turn = turn

func _battle() -> void:
	super(); fight.horde.darts.material_override.set_shader_parameter("thin", 80.0)      # m: beyond it their shots shrink with distance, for this camera goes much further out than the front's
	help.visible = false; var row := HBoxContainer.new(); row.position = Vector2(16, 14); ui.add_child(row); info.position.y += 40.0; news.position.y += strip.custom_minimum_size.y - 90.0
	for to: Array in [["The whole wall", overview], ["The breach", _look.bind(Vector3(0, 28, 20), 330.0, PI)], ["The spur", _look.bind(Vector3(-190, 30, -120), 330.0, PI)], ["The canyon", _look.bind(Vector3(290, 30, 40), 360.0, PI)], ["Where the fighting is worst", func() -> void: _look(fight.hottest(), 130.0, PI)], ["Back to the front", _open.bind("res://scenes/front.tscn")]]:
		var b := Button.new(); b.text = to[0]; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 15); b.pressed.connect(to[1]); row.add_child(b)

func _process(_d: float) -> void:
	if fight == null: return
	fight.inflow = start + rise * fight.clock; var m := fight.men
	info.text = "%d:%02d\nGuardsmen  %d     fallen  %d     wounded  %d\nSquads shaken  %d     running  %d\nMachine guns empty  %d     low  %d\nBugs  %d     killed  %d\nGot past  %d" % [int(clock) / 60, int(clock) % 60, m.strength(), m.lost_men, m.wounded(), m.shaky(), m.running(), m.short(0.001), m.short(0.25), horde.alive(), horde.killed(), horde.leaked()]
	news.text = "\n".join(fight.news)

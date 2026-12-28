class_name Scarp extends Front
## The cliff wall. The Guard works out its own position there, by the same rules as on the front (Defence), and holds it with the same men (Garrison);
## it is only told which opening to hold. So far the breach. No Warriors: the ground leads the swarm. Numbers are ours.

var rise := 2.5                  # so many more bugs a second with every second
var start := 700.0               # a second, on one opening of 220 m; the front has 1880 on 880 m
var clock: float:
	get: return fight.clock if fight else 0.0
var horde: Horde:
	get: return fight.horde if fight else null

func _new_land() -> Land: return ScarpLand.new()
func _doors() -> Array: return []

## The breach: from cliff to cliff, 220 m. A quarter of the front's width, so a quarter of what stands there, and more strongpoints.
func _wants(p: Defence) -> void:
	p.HALF = 110.0; p.FRONT = Vector2(-72, -34); p.DEEPEST = 140.0      # the front trench half way up the slide, the last line 170 m behind its lip
	p.GUNS = [6, 5, 4, 1, 0]; p.FORTS = [[2, 1], [Defence.LINES - 1, 2]]; p.SECS = 4; p.TUBES = 4; p.BATTERIES = 1; p.WARD = 2; p.SUPPLY = 2; p.APART = 170.0
func _rules(b: Battle) -> void: b.led = false; b.what = "breach"; start = float(arg("inflow", str(start))); rise = float(arg("rise", str(rise))); b.inflow = start; number = int(arg("seed", "1"))

func overview() -> void: _look(Vector3(0, 10, -60), 330.0, PI)      # from the enemy's side the wall shows its face
func _look(at: Vector3, far: float, turn: float) -> void: cam.set_tactical(true); cam.focus = at; cam.dist = far; cam.turn = turn

func _battle() -> void:
	super(); fight.horde.darts.material_override.set_shader_parameter("thin", 80.0)      # m: beyond it their shots shrink with distance, for this camera goes much further out than the front's
	help.visible = false; var row := HBoxContainer.new(); row.position = Vector2(16, 14); ui.add_child(row); info.position.y += 40.0
	for to: Array in [["The whole breach", overview], ["The front trench", _look.bind(Vector3(0, 28, -60), 150.0, PI + 0.3)], ["From behind", _look.bind(Vector3(0, 30, -20), 170.0, 0.15)], ["Strongpoints and depots", _look.bind(Vector3(0, 33, 95), 210.0, 0.0)], ["Back to the front", _open.bind("res://scenes/front.tscn")]]:
		var b := Button.new(); b.text = to[0]; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 15); b.pressed.connect(to[1]); row.add_child(b)

func _process(_d: float) -> void:
	if fight == null: return
	fight.inflow = start + rise * fight.clock; var m := fight.men
	info.text = "%d:%02d\nGuardsmen  %d     fallen  %d     wounded  %d\nSquads shaken  %d     running  %d\nMachine guns empty  %d     low  %d\nBugs  %d     killed  %d\nGot past  %d" % [int(clock) / 60, int(clock) % 60, m.strength(), m.lost_men, m.wounded(), m.shaky(), m.running(), m.short(0.001), m.short(0.25), horde.alive(), horde.killed(), horde.leaked()]
	news.text = "\n".join(fight.news)

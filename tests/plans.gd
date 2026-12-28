extends Node
## TEST ONLY: --plan=name plays a fixed plan (tests/fixed_mind.gd) in the test field; --plan=none leaves it leaderless.
func _ready() -> void:
	var m: Trial = get_parent(); var p := m.arg("plan", "none")
	if p != "none": var k := FixedMind.new(); k.setup(m, m.round_); k.order = k.plan_for(p); m.mind = k; print("PLAN ", p, " near ", k.near())
	m.add_child.call_deferred((load("res://tests/trial.gd") as GDScript).new())

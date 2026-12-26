extends Node
## What the termagants do: how many there are, how many stand and shoot, whom they hit, how often men duck.  --secs=150 [--gants=0.22 --aims=0.05]
var m: Front
var next := 20.0
func _ready() -> void: m = get_parent(); m.fight.visible = false; m.land.visible = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
func _process(_d: float) -> void:
	var f := m.fight; var h := f.horde; if f.clock < next: return
	next += 20.0; var low := range(Garrison.MAX).filter(func(i: int) -> bool: return f.men.state[i] == Garrison.POST and f.men.ducks[i] > f.clock).size()
	print("GANTS %3d | bugs %d termagants %d standing %d shots %d | hit %d fell %d ducked %d low now %d | men %d dead %d held %s shaken %d ran %d" % [f.clock, h.alive(), h.gants_alive(), h.gants_standing(), h.gants_shots(), Array(h.pelt()).reduce(func(a, b): return a + b, 0), f.men.did["shot by termagants"], f.men.did["ducked"], low, f.men.strength(), f.men.lost_men, "".join(Array(f.men.held).map(func(x): return str(x))), f.men.shaky(), f.men.running()])
	if f.clock >= float(m.arg("secs", "150")): print("GANTS land %d deaths by gun, rifle, shell (led after): %s | warriors %s" % [Front.number, h.why(), f.hive.did]); get_tree().quit()

extends SceneTree
## Writes the front's ground (before anyone digs) for tools/siting.py: godot --headless -s tests/dump_land.gd
func _init() -> void:
	var l: Node3D = (load("res://front/land.gd") as GDScript).new(); l.make(1); var f := FileAccess.open("res://_scratch/front_land.bin", FileAccess.WRITE); f.store_buffer((l.height as PackedFloat32Array).to_byte_array()); f.store_buffer(l.wood); f.close(); print("DUMP ", l.height.size(), " ", l.wood.size()); quit()

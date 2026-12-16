extends SceneTree
## Dumps the high-res rig parts of one class to PNG + meta.json for tools/bake_rig_poses.py.
## usage: godot --headless --path . -s res://tools/dump_rig_parts.gd -- melee /tmp/rig_parts
func _init():
	var args := OS.get_cmdline_user_args()
	var role: String = args[0] if args.size() > 0 else "melee"
	var out: String = args[1] if args.size() > 1 else "/tmp/rig_parts"
	DirAccess.make_dir_recursive_absolute(out)
	var meta := {}
	for row in 4:
		for mk in [1,2,3]:
			var key := "%s_%d_%d" % [role, row, mk]
			var f: Resource = load("res://assets/units/rig/%s.res" % key)
			var m := {"sockets":{}, "origins":{}, "rise": f.get_meta("rise")}
			for slot in ["head","chest","left_arm","right_arm","legs"]:
				var t: Texture2D = f.get_meta(slot)
				t.get_image().save_png(out + "/%s_%s.png" % [key, slot])
				var s: Vector2 = f.get_meta("sockets")[slot]
				var o: Vector2 = f.get_meta("origins")[slot]
				m.sockets[slot] = [s.x, s.y]
				m.origins[slot] = [o.x, o.y]
			meta[key] = m
	var fa := FileAccess.open(out + "/meta.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  "))
	fa.close()
	print("dumped")
	quit()

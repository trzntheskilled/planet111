extends SceneTree
const Kit = preload("res://scripts/ui/pilot_kit.gd")

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	for role in Kit.CLASS_NAMES:
		var id: String = "tera_" + Kit.CLASS_NAMES[role].to_lower()
		assert(Kit.role(Kit.starter(id)) == role)
	var pc = scene.pilot_creator
	pc.open()
	await process_frame
	var original: Dictionary = pc._pilot()["look"].duplicate(true)
	var initial := Kit.role(original)
	for role in Kit.ROLES:
		pc.look_box.find_child("role_" + role, true, false).pressed.emit()
		await process_frame
		assert(Kit.role(pc._pilot()["look"]) == role)
		for face in Kit.faces_for(role):
			var look := {"face":face, "background":"hangar"}
			var base := Kit.compose(look).get_image()
			for key in ["hair", "skin", "extras"]:
				var changed := look.duplicate()
				changed[key] = {"hair":"jade", "skin":"s4", "extras":["scar"]}[key]
				assert(Kit.compose(changed).get_image().get_data() != base.get_data())
		print(role, " portraits verified")
	pc.look_box.find_child("role_" + initial, true, false).pressed.emit()
	await process_frame
	assert(pc._pilot()["look"] == original)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(pc.roster))
	assert(saved["pilots"][0]["look"] == original)
	print("PILOT CLASS TESTS PASSED")
	quit()

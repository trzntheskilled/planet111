extends SceneTree
## Hangar UI tests (v0.13.0) with REAL mouse clicks. Needs a window:
##   godot --path . -s res://tests/run_hangar_ui_tests.gd

const Storage = preload("res://scripts/front_end/storage.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


func press(b: Control) -> void:
	# Scroll the button into view first, like a player would.
	var n: Node = b.get_parent()
	while n != null:
		if n is ScrollContainer:
			(n as ScrollContainer).ensure_control_visible(b)
			await process_frame
			await process_frame
			break
		n = n.get_parent()
	var pos: Vector2 = root.get_final_transform() * b.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)
		await process_frame
	await process_frame


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_hangar_ui"
	PilotRoster.clear_saved()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await press(main.menu_root.hangar_btn)
	var h = main.hangar
	check(h.visible and not main.menu_root.visible, "menu button opens the Hangar")
	var wi: int = 0
	for i in (h.roster["pilots"] as Array).size():
		if h.class_of(h.roster["pilots"][i]) == "assault":
			wi = i
	await press(h.buttons["pilot:%d" % wi])
	check(h.sel == wi, "click a pilot")
	check(not h.buttons.has("item:rifle:rifle_gatling") and not h.buttons.has("item:shield:shield_buckler"), "only the class's weapons are offered")
	await press(h.buttons["item:rifle:rifle_shotgun"])
	check(str(h.loadout_of(h._pilot())["rifle"]) == "rifle_shotgun", "click an item to equip it")
	await press(h.buttons["piece:shield"])
	await press(h.buttons["swatch:6"])
	check(h.paint_of(h._pilot()).has("shield"), "click a piece, then a colour, to paint it")
	await press(h.buttons["scheme:night_ops"])
	check(h.paint_of(h._pilot()).has("primary"), "click a colour scheme for the pilot's mech")
	await press(h.buttons["mode:units"])
	check(h.mode == "units" and h.buttons.has("unit:tera_droid_a"), "UNIT COLOURS tab lists the unit types")
	await press(h.buttons["unit:tera_droid_a"])
	await press(h.buttons["scheme:arctic"])
	check(h.unit_schemes.has("tera_droid_a"), "click a scheme for a unit type")
	await press(h.buttons["mode:pilots"])
	await press(h.buttons["save"])
	var saved: Dictionary = PilotRoster.load_saved()
	check(not saved.is_empty() and str(saved["pilots"][wi]["loadout"]["rifle"]) == "rifle_shotgun", "SAVE HANGAR click saves")
	await press(h.buttons["back"])
	check(main.menu_root.visible and not h.visible, "Back returns to the menu")
	PilotRoster.clear_saved()
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

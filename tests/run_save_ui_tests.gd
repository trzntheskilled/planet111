extends SceneTree
## Save & Resume UI tests (v0.11.0) with REAL mouse clicks. Needs a window:
##   godot --path . -s res://tests/run_save_ui_tests.gd
## Saves go to user://test_save_ui/ and are deleted afterwards.

const Storage = preload("res://scripts/front_end/storage.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


func click(canvas_pos: Vector2) -> void:
	var pos: Vector2 = root.get_final_transform() * canvas_pos
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)
		await process_frame


func press(b: Control) -> void:
	await click(b.get_global_rect().get_center())
	await process_frame


func _wipe() -> void:
	var d := DirAccess.open(Storage.path("saves"))
	if d != null:
		for f in d.get_files():
			d.remove(f)


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_save_ui"
	_wipe()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var menu = main.menu_root
	check(menu.continue_btn.disabled, "no saves yet: CONTINUE is disabled")

	# Start Pass & Play by click: the first turn auto-saves.
	var hotseat: Button = null
	for b in menu.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Pass & Play"):
			hotseat = b
	menu.show_new_battle()   # menu v1: play buttons live on the NEW BATTLE page
	await process_frame
	await press(hotseat)
	check(main.game != null and SaveGame.has_save(SaveGame.AUTO), "a new battle auto-saves its first turn")
	await press(main.handoff_btn)
	var g = main.game
	await press(main.end_turn_btn)
	check(int(SaveGame.info(SaveGame.AUTO).get("turn", 0)) == g.turn, "auto-save rewritten at the next turn")
	await press(main.handoff_btn)

	# Manual save by clicks: Save -> SAVE HERE on slot 1.
	await press(main.save_btn)
	check(main.save_panel.visible, "Save button opens the save panel")
	check(not main.save_panel.buttons.has("save:auto"), "the auto-save slot cannot be overwritten by hand")
	await press(main.save_panel.buttons["save:slot_1"])
	check(SaveGame.has_save("slot_1"), "SAVE HERE writes slot 1")
	var snap: String = g.snapshot()
	await press(main.save_panel.buttons["close"])
	check(not main.save_panel.visible, "Close hides the panel")

	# Change the battle, then load slot 1 back from the in-battle panel.
	await press(main.end_turn_btn)
	check(main.game.snapshot() != snap, "battle moved on")
	await press(main.handoff_btn)
	await press(main.save_btn)
	await press(main.save_panel.buttons["load:slot_1"])
	check(main.game.snapshot() == snap, "LOAD restores the saved battle exactly")
	check(main.handoff.visible, "a loaded Pass & Play battle starts behind the hand-off screen")
	await press(main.handoff_btn)

	# Back to the menu: CONTINUE resumes the newest save.
	var menu_btn: Button = null
	for b in main.battle_root.find_children("*", "Button", true, false):
		if (b as Button).text == "Menu":
			menu_btn = b
	await press(menu_btn)
	check(menu.visible and not menu.continue_btn.disabled, "menu offers CONTINUE")
	var auto_snap_turn: int = int(SaveGame.info(SaveGame.latest_slot()).get("turn", -1))
	await press(menu.continue_btn)
	check(main.game != null and main.game.turn == auto_snap_turn and main.handoff.visible, "CONTINUE opens the newest save")
	await press(main.handoff_btn)
	await press(menu_btn)

	# Load from the main menu: load only, no SAVE HERE buttons.
	await press(menu.load_btn)
	check(main.save_panel.visible and not main.save_panel.buttons.has("save:slot_1"), "menu Load panel is load-only")
	await press(main.save_panel.buttons["load:slot_1"])
	check(main.game != null and main.game.snapshot() == snap, "menu LOAD opens slot 1")

	_wipe()
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

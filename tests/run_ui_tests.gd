extends SceneTree
## UI tests that send REAL mouse clicks through the window, the same path a player's mouse takes.
## Run from the project folder:
##   godot --path . -s res://tests/run_ui_tests.gd
## It needs a real window (no --headless), because the headless mode has no mouse picking.
## A window opens for a few seconds and closes by itself. Exit code 0 = all passed.

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


## pos is in game (canvas) coordinates; convert it to real window pixels, like a mouse would send,
## so the test also covers stretched windows and Windows display scaling.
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


func screen_pos(main: Node, cell: Vector2i) -> Vector2:
	return main.board.get_global_transform_with_canvas() * main.board.cell_center(cell)


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# Menu button by real click.
	var hotseat_btn: Button = null
	for b in main.menu_root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Pass & Play"):
			hotseat_btn = b
	await click(hotseat_btn.get_global_rect().get_center())
	check(main.game != null and main.handoff.visible, "menu click starts Pass & Play and shows the handoff screen")

	# Clicking the map area while the handoff screen is up must do nothing.
	await click(Vector2(300, 360))
	check(main.board.selected_uid == -1, "handoff screen blocks map clicks")
	await click(main.handoff_btn.get_global_rect().get_center())
	check(not main.handoff.visible, "handoff button dismisses the screen")
	await process_frame

	if main.game == null:
		print("\n%d UI checks passed, %d failed." % [passed, failed + 1])
		quit(1)
		return
	var cmd = null
	for u in main.game.units_of(0):
		if u.kind == "commander":
			cmd = u
	await click(screen_pos(main, cmd.cell))
	check(main.board.selected_uid == cmd.id, "clicking own commander selects it")
	check(not main.board.reach.is_empty(), "selected commander shows reachable hexes")

	if main.board.reach.is_empty():
		print("\n%d UI checks passed, %d failed." % [passed, failed])
		quit(1)
		return
	var dest: Vector2i = main.board.reach.keys()[0]
	await click(screen_pos(main, dest))
	check(cmd.cell == dest, "clicking a blue hex moves the commander")

	var enemy = null
	for u in main.game.units_of(1):
		enemy = u
	await click(screen_pos(main, enemy.cell))
	check(main.board.focus_cell == enemy.cell and main.board.selected_uid == -1, "clicking an enemy shows its info without selecting it")

	var home = main.game.node_by_id("earth_tera_start")
	await click(screen_pos(main, home.cell))
	var recruit_buttons: int = 0
	for b in main.actions_box.get_children():
		if b is Button:
			recruit_buttons += 1
	check(recruit_buttons > 0, "clicking an owned node lists recruit buttons")

	await click(main.end_turn_btn.get_global_rect().get_center())
	check(main.game.active == 1 and main.handoff.visible, "END TURN button passes to Player 2 with the handoff screen")

	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

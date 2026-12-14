extends SceneTree
## Battlefield camera UI tests (v0.10.1): bigger hexes by default, wheel zoom, drag to scroll,
## clicks still select after zooming and scrolling, and Ashwing's stage sizes.
## Needs a window (no --headless):  godot --path . -s res://tests/run_camera_ui_tests.gd

const Storage = preload("res://scripts/front_end/storage.gd")

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _button(btn: MouseButton, pressed: bool, p: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.position = _win(p)
	ev.global_position = ev.position
	root.push_input(ev)
	await process_frame


func _motion(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _win(p)
	ev.global_position = ev.position
	root.push_input(ev)
	await process_frame


func click(p: Vector2) -> void:
	await _motion(p)
	await _button(MOUSE_BUTTON_LEFT, true, p)
	await _button(MOUSE_BUTTON_LEFT, false, p)


func screen_pos(main: Node, cell: Vector2i) -> Vector2:
	return main.board.get_global_transform_with_canvas() * main.board.cell_center(cell)


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_ui_saves"   # auto-saves from these battles never touch real saves
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start("hotseat")
	await process_frame
	main._on_handoff_ready()
	await process_frame
	var g = main.game
	check(main.board.scale.x == 1.0, "battles open at 1x: terrain tiles 1:1, mechs at exact 2x (crisp pixels)")
	check(ProjectSettings.get_setting("display/window/stretch/scale_mode") == "integer", "the window only scales by whole numbers")
	check(main.board.position == main.board.position.round(), "the map sits on whole screen pixels")
	var shown: Vector2 = main.board.pixel_size() * main.board.scale.x
	check(shown.x > main.board_holder.size.x or shown.y > main.board_holder.size.y, "the zoomed map is bigger than the screen, so it scrolls")

	# The commander was brought into view at the start of the turn; a real click selects it.
	var cmd = null
	for u in g.units_of(0):
		if u.kind == "commander":
			cmd = u
	var holder: Rect2 = main.board_holder.get_global_rect()
	check(holder.has_point(screen_pos(main, cmd.cell)), "the commander starts on screen")
	await click(screen_pos(main, cmd.cell))
	check(main.board.selected_uid == cmd.id, "clicking the commander still selects it when zoomed")

	# Wheel zoom keeps the point under the mouse in place.
	var mid: Vector2 = holder.get_center()
	var s0: float = main.board.scale.x
	await _motion(mid)
	await _button(MOUSE_BUTTON_WHEEL_DOWN, true, mid)
	check(main.board.scale.x < s0, "mouse wheel down zooms out")
	await _button(MOUSE_BUTTON_WHEEL_UP, true, mid)
	await _button(MOUSE_BUTTON_WHEEL_UP, true, mid)
	check(main.board.scale.x > s0, "mouse wheel up zooms in")
	for i in 6:
		await _button(MOUSE_BUTTON_WHEEL_UP, true, mid)
	check(main.board_zoom == 2.0, "zoom stops at the 2x close-up")
	for i in 6:
		await _button(MOUSE_BUTTON_WHEEL_DOWN, true, mid)
	check(main.board_zoom == 0.5, "zoom stops at the 0.5x overview")
	check(main.board_zoom in [0.5, 1.0, 2.0], "only whole-number zoom levels are used")
	main.board_zoom = 1.0
	main._layout_board()

	# Left-drag scrolls the map and is not a click.
	var sel_before: int = main.board.selected_uid
	var pos0: Vector2 = main.board.position
	var a: Vector2 = mid
	var b: Vector2 = mid + Vector2(-160, -160)
	await _motion(a)
	await _button(MOUSE_BUTTON_LEFT, true, a)
	for k in 5:
		await _motion(a.lerp(b, (k + 1) / 5.0))
	await _button(MOUSE_BUTTON_LEFT, false, b)
	var moved: float = (main.board.position - pos0).length()
	check(moved > 20.0, "dragging scrolls the map (moved %.0f px)" % moved)
	check(main.board.selected_uid == sel_before, "a drag does not count as a click")
	# The map never scrolls past its edges.
	var bs: Vector2 = main.board.pixel_size() * main.board.scale.x
	var av: Vector2 = main.board_holder.size
	main.board_pan = Vector2(99999, 99999)
	main._layout_board()
	var ok1: bool = true
	var ok2: bool = true
	for i in 2:
		if bs[i] > av[i]:
			ok1 = ok1 and absf(main.board.position[i]) < 1.01
	main.board_pan = Vector2(-99999, -99999)
	main._layout_board()
	for i in 2:
		if bs[i] > av[i]:
			ok2 = ok2 and absf(main.board.position[i] - (av[i] - bs[i])) < 1.01
		else:
			ok2 = ok2 and absf(main.board.position[i] - (av[i] - bs[i]) * 0.5) < 1.01
	check(ok1, "scrolling stops at the map's top-left edge")
	check(ok2, "scrolling stops at the bottom-right edge; a side that fits stays centered")

	# The minimap scrolls the view to the picked hex.
	var far: Vector2i = g.hq_of(1).cell
	main._follow_cell(far, true)
	check(main.board_holder.get_global_rect().grow(-20).has_point(screen_pos(main, far)) or bs.x <= main.board_holder.size.x, "picking a far hex scrolls it into view")

	# Ashwing gets bigger with each stage, and Stage III outgrows a mech.
	var nat: Array = g.rules.kaiju_line("ashwing").get("stage_native", [])
	var sizes: Array = nat.map(func(n: Dictionary) -> int: return int(n["size"]) * int(n.get("scale", 1)))
	check(sizes.size() == 3 and sizes[0] < sizes[1] and sizes[1] < sizes[2], "Ashwing stage sizes grow: %s" % str(sizes))
	check(sizes == [96, 128, 160], "birds drawn 1:1 at their approved sizes: %s px" % str(sizes))
	# v0.14.10 readability: grid setting cycles immersive / normal / full and is remembered.
	var m0: String = main.board.grid_mode
	main.cycle_grid()
	var m1: String = main.board.grid_mode
	check(m1 != m0 and main.grid_btn.text == "Grid: " + m1.capitalize(), "Grid button cycles the mode (%s -> %s)" % [m0, m1])
	check(main.load_grid_mode() == m1, "grid mode is saved in settings")
	main.cycle_grid()
	main.cycle_grid()
	check(main.board.grid_mode == m0, "three presses come back round")
	check(main.board.zoom == main.board.scale.x, "board knows its zoom (grid hides at the overview)")
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

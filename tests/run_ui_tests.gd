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
	var before: String = main.scenario_btn.text
	await click(main.scenario_btn.get_global_rect().get_center())
	check(main.scenario_id == "twin_shores" and main.scenario_btn.text != before, "map button switches to Twin Shores")
	await click(main.scenario_btn.get_global_rect().get_center())
	check(main.scenario_id == "standard", "map button cycles back to the standard battle")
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

	# ---- Milestone B1: research panel and air production, by real clicks, as Player 2 (Kaiju).
	await click(main.handoff_btn.get_global_rect().get_center())
	await process_frame
	var g = main.game
	g.players[1].resource = 40
	await click(main.research_btn.get_global_rect().get_center())
	await process_frame
	var rbtn: Button = _find_button(main.actions_box, "Thermal Riding")
	check(rbtn != null and not rbtn.disabled, "Research panel lists Kaiju Wind basic research")
	if rbtn != null:
		await _scroll_into_view(rbtn)
		await click(rbtn.get_global_rect().get_center())
		await process_frame
	check("kaiju_wind_basic" in g.players[1].research, "clicking a research button researches it")
	check(g.players[1].resource == 36, "research cost paid once")
	await click(main.research_btn.get_global_rect().get_center())
	await process_frame
	check(not main.show_research, "Research button toggles the panel off")

	var wind = g.node_by_id("wind_southeast")
	wind.owner = 1
	var ks = null
	for u in g.units_of(1):
		if u.kind == "scout":
			ks = u
	ks.cell = wind.cell   # scout stands on the node: the air layer above it is still free
	main._refresh()
	await process_frame
	await click(screen_pos(main, wind.cell))
	await process_frame
	var fbtn: Button = _find_button(main.actions_box, "Skyscout")
	check(fbtn != null and not fbtn.disabled, "Wind node lists Skyscout for Kaiju")
	if fbtn != null:
		await _scroll_into_view(fbtn)
		await click(fbtn.get_global_rect().get_center())
		await process_frame
	var flier = g.unit_at(wind.cell, "air")
	check(flier != null, "clicking Skyscout produces an air unit on the node")
	main._clear_selection()
	await click(screen_pos(main, wind.cell))
	var first_sel: int = main.board.selected_uid
	await click(screen_pos(main, wind.cell))
	var second_sel: int = main.board.selected_uid
	check(flier != null and first_sel != second_sel and (first_sel == flier.id or second_sel == flier.id), "clicking a shared hex twice cycles between the flier and the scout")

	# Land button: put the Skyscout over a neutral node and land it by clicking.
	if flier != null:
		g.cmd_end_turn()
		await click(main.handoff_btn.get_global_rect().get_center())
		g.cmd_end_turn()
		main._after_turn_change()
		await click(main.handoff_btn.get_global_rect().get_center())
		await process_frame
		var target = g.node_by_id("fire_south")
		flier.cell = target.cell
		main._clear_selection()
		main._refresh()
		await process_frame
		await click(screen_pos(main, target.cell))
		if main.board.selected_uid != flier.id:
			await click(screen_pos(main, target.cell))
		var lbtn: Button = _find_button(main.actions_box, "Land here")
		check(lbtn != null and not lbtn.disabled, "selected Skyscout shows an enabled Land button")
		if lbtn != null:
			await _scroll_into_view(lbtn)
			await click(lbtn.get_global_rect().get_center())
			await process_frame
		check(flier.layer == "surface" and target.pending_unit == flier.id, "clicking Land lands it and starts the capture")

	# B2: upgrade a TERA mech in its HQ hangar by clicking.
	if g.active != 0:
		g.cmd_end_turn()
		main._after_turn_change()
		await click(main.handoff_btn.get_global_rect().get_center())
		await process_frame
	var tc = null
	for u in g.units_of(0):
		if u.kind == "commander":
			tc = u
	var hq = g.hq_of(0)
	var blocker = g.unit_at(hq.cell)
	if blocker != null and blocker != tc:
		blocker.cell = Vector2i(-50, -50)
	tc.cell = hq.cell
	tc.ap = tc.actions
	tc.moves_made = 0
	tc.attacks_made = 0
	g.players[0].resource = 40
	main._clear_selection()
	main._refresh()
	await process_frame
	await click(screen_pos(main, hq.cell))
	await process_frame
	var ubtn: Button = _find_button(main.actions_box, "Upgrade to Mk II")
	check(ubtn != null and ubtn.disabled, "Upgrade button shows but is disabled before research")
	check(g.cmd_research("tera_engineering_mk2")["ok"], "research Mk II Engineering")
	main._refresh()
	await process_frame
	ubtn = _find_button(main.actions_box, "Upgrade to Mk II")
	check(ubtn != null and not ubtn.disabled, "Upgrade button enabled on the HQ after research")
	if ubtn != null:
		await _scroll_into_view(ubtn)
		await click(ubtn.get_global_rect().get_center())
		await process_frame
	check(tc.status == "upgrading" and g.players[0].resource == 40 - 6 - 10, "clicking Upgrade sends the mech into the hangar and charges 10 EP")
	check(main.info_label.text.contains("IN THE HANGAR"), "panel shows the hangar status")

	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _find_button(box: Node, prefix: String) -> Button:
	for b in box.get_children():
		if b is Button and (b as Button).text.begins_with(prefix):
			return b
	return null


## The side panel scrolls. A player scrolls down to a button before clicking it; so does the test.
func _scroll_into_view(c: Control) -> void:
	var p: Node = c.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p != null:
		(p as ScrollContainer).ensure_control_visible(c)
	await process_frame
	await process_frame

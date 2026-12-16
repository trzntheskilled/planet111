extends SceneTree
## UI tests that send REAL mouse clicks through the window, the same path a player's mouse takes.
## Run from the project folder:
##   godot --path . -s res://tests/run_ui_tests.gd
## It needs a real window (no --headless), because the headless mode has no mouse picking.
## A window opens for a few seconds and closes by itself. Exit code 0 = all passed.

const Hex = preload("res://scripts/core/hex.gd")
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


func rclick(canvas_pos: Vector2) -> void:
	var pos: Vector2 = root.get_final_transform() * canvas_pos
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT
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
	Storage.root = "user://test_ui_saves"   # auto-saves from these battles never touch real saves
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# Menu button by real click.
	var hotseat_btn: Button = null
	for b in main.menu_root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Pass & Play"):
			hotseat_btn = b
	main.menu_root.show_new_battle()   # menu v1: play buttons live on the NEW BATTLE page
	await process_frame
	var before: String = main.scenario_btn.text
	await click(main.scenario_btn.get_global_rect().get_center())
	check(main.scenario_id == "twin_shores" and main.scenario_btn.text != before, "map button switches to Twin Shores")
	for i in 4:
		if main.scenario_id == "standard":
			break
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
	# This suite clicks hexes anywhere on the map, so it plays in the whole-map view
	# (zoom and scrolling have their own suite: run_camera_ui_tests.gd).
	main.board_zoom = 0.5
	main.board_pan = Vector2.ZERO
	main._layout_board()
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
	await process_frame
	check(main.card_label.text.contains("PILOT") and not main.action_btns["move"].disabled and main.action_btns["skill"].disabled, "selecting a mech fills the pilot card and the action bar (MOVE on, SKILL locked)")
	check(main.action_btns["move"].icon != null and main.action_btns["move"].icon.resource_path.ends_with("icon_move_normal.png") and main.action_btns["skill"].icon.resource_path.ends_with("icon_skill_disabled.png") and main.end_turn_btn.get_theme_stylebox("normal") is StyleBoxTexture, "HUD uses the approved UI kit pieces (icon tiles, gold END TURN)")
	var dest: Vector2i = main.board.reach.keys()[0]
	for c in main.board.reach.keys():
		if not main.popup.get_global_rect().has_point(main.get_viewport().get_canvas_transform().affine_inverse() * (root.get_final_transform() * screen_pos(main, c))) and not main.popup.get_global_rect().has_point(screen_pos(main, c)):
			dest = c
			break
	await click(screen_pos(main, dest))
	check(cmd.cell == dest, "clicking a blue hex moves the commander")

	var enemy = null
	for u in main.game.units_of(1):
		enemy = u
	await click(screen_pos(main, enemy.cell))
	check(main.board.focus_cell == enemy.cell and main.board.selected_uid == -1, "clicking an enemy shows its info without selecting it")

	var home = main.game.node_by_id("earth_tera_start")
	await rclick(screen_pos(main, home.cell))   # right-click on the board closes the enemy info popup
	await process_frame
	check(not main.popup.visible, "right-click on the board closes the popup")
	await click(screen_pos(main, home.cell))
	var recruit_buttons: int = 0
	for b in main.actions_box.get_children():
		if b is Button:
			recruit_buttons += 1
	check(recruit_buttons > 0 and main.popup.visible, "clicking an owned node opens the recruit popup")
	var res_before: int = main.game.players[0].resource
	var row: Button = _find_button(main.actions_box, "Recon Scout")
	if row == null:
		for b in main.actions_box.get_children():
			if b is Button and b.toggle_mode and b.text.contains("HP "):
				row = b
				break
	if row != null:
		await _scroll_into_view(row)
		await click(row.get_global_rect().get_center())
		await process_frame
	check(main.game.players[0].resource == res_before and main.recruit_pick != "", "picking a recruit row selects it without buying")
	var x_btn: Button = null
	for b in main.popup.find_children("*", "Button", true, false):
		if (b as Button).text == "X":
			x_btn = b
	await click(x_btn.get_global_rect().get_center())
	await process_frame
	check(not main.popup.visible, "the X button closes the popup")

	await click(main.end_turn_btn.get_global_rect().get_center())
	check(main.game.active == 1 and main.handoff.visible, "END TURN button passes to Player 2 with the handoff screen")

	# ---- Milestone B1: research panel and air production, by real clicks, as Player 2 (Kaiju).
	await click(main.handoff_btn.get_global_rect().get_center())
	await process_frame
	var g = main.game
	g.players[1].resource = 40
	await click(main.research_btn.get_global_rect().get_center())
	await process_frame
	check(main.research_tree.visible, "Research opens the skill tree")
	var rbtn: Button = main.research_tree.buttons.get("kaiju_wind_basic")
	check(rbtn != null and rbtn.text == "Thermal Riding", "skill tree shows Kaiju Wind basic research")
	var adv: Button = main.research_tree.buttons.get("kaiju_wind_advanced")
	if adv != null:
		await click(adv.get_global_rect().get_center())
		await process_frame
	check(main.research_tree.selected == "kaiju_wind_advanced" and main.research_tree.buy_btn.disabled, "a locked tech can be inspected but not bought")
	if rbtn != null:
		await click(rbtn.get_global_rect().get_center())
		await process_frame
	check(main.research_tree.selected == "kaiju_wind_basic" and not main.research_tree.buy_btn.disabled and g.players[1].research.is_empty(), "clicking a tech selects it without buying")
	await click(main.research_tree.buy_btn.get_global_rect().get_center())
	await process_frame
	check("kaiju_wind_basic" in g.players[1].research, "RESEARCH button researches the picked tech")
	check(g.players[1].resource == 36, "research cost paid once")
	await click(main.research_btn.get_global_rect().get_center())
	await process_frame
	check(not main.show_research and not main.research_tree.visible, "Research button toggles the tree off")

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
	# Creator 2026-12-15: your unit standing on your node is selected; the node sheet opens from
	# the small "Open node" button (or a double-click on the node).
	check(main.board.selected_uid == ks.id and main.node_btn.visible, "clicking your node with your unit on it selects the unit and shows Open node")
	await click(main.node_btn.get_global_rect().get_center())
	await process_frame
	# v0.14.22 broods rename the Kaiju Wind recruits; look the name up instead of hardcoding it.
	var sky_name: String = str(g.rules.support_stats("kaiju_wind_1").get("name", "Skyscout"))
	var fbtn: Button = _find_button(main.actions_box, sky_name)
	check(fbtn != null, "Wind node lists Skyscout for Kaiju")
	if fbtn != null:
		await _scroll_into_view(fbtn)
		await click(fbtn.get_global_rect().get_center())
		await process_frame
	var rec: Button = _find_button(main.actions_box, "RECRUIT " + sky_name)
	check(rec != null and not rec.disabled, "picking Skyscout enables its RECRUIT button")
	if rec != null:
		await _scroll_into_view(rec)
		await click(rec.get_global_rect().get_center())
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
		await click(main.action_btns["support"].get_global_rect().get_center())
		await process_frame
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
	await click(main.action_btns["support"].get_global_rect().get_center())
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
	check(main.card_label.text.contains("IN THE HANGAR"), "pilot card shows the hangar status")
	var roster_cards: int = main.roster_box.get_child_count()
	check(roster_cards == g.players[0].reserve.size(), "squad roster shows one card per commander")
	check(main.stats_label.text.contains("Crowns"), "top bar shows Crowns")

	# Attacks need CONFIRM; damage shows as a floating red number; HP is a number, not a bar.
	var ts = null
	for u in g.units_of(0):
		if u.kind == "scout":
			ts = u
	var victim = null
	for u in g.units_of(1):
		if u.layer == "surface" and u.kind != "commander":
			victim = u
	if ts != null and victim != null:
		var spot: Vector2i = Vector2i(-99, -99)
		for nb in Hex.neighbors(victim.cell):
			if g.in_bounds(nb) and g.unit_at(nb) == null and g.rules.can_enter("land", g.terrain_at(nb)):
				spot = nb
				break
		ts.cell = spot
		ts.ap = ts.actions
		ts.moves_made = 0
		ts.attacks_made = 0
		victim.hp = 99
		victim.max_hp = 99
		main._close_popup()
		await process_frame
		await click(screen_pos(main, ts.cell))
		await process_frame
		check(main.board.targets.has(victim.cell), "enemy shows as a red target")
		await click(screen_pos(main, victim.cell))
		await process_frame
		check(victim.hp == 99 and main.pending_attack.size() == 2 and main.confirm_btn.visible, "clicking a red hex only previews; CONFIRM appears")
		check(main.toast_label.text.begins_with("PREVIEW"), "bottom bar shows the damage preview")
		await click(main.confirm_btn.get_global_rect().get_center())
		await process_frame
		check(victim.hp < 99, "CONFIRM performs the attack")
		var red: bool = false
		for f in main.board.floaters:
			if str(f["text"]).begins_with("-"):
				red = true
		check(red, "a red floating damage number appears")
		await click(main.action_btns["radar"].get_global_rect().get_center())
		await process_frame
		check(main.show_radar and not main.board.threat.is_empty(), "RADAR shows the enemy threat zone")
		await click(main.action_btns["radar"].get_global_rect().get_center())
		await process_frame
		check(not main.show_radar and main.board.threat.is_empty(), "RADAR toggles off")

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

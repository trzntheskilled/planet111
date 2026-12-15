extends SceneTree
## Real-click tests for the main menu, Pilot Foundry and Map Builder.
##   godot --path . -s res://tests/run_front_end_ui_tests.gd
## Needs a window (no --headless). Saves go to user://test_front_end_ui/ and are deleted afterwards.

const Hex = preload("res://scripts/core/hex.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


func _win(canvas_pos: Vector2) -> Vector2:
	return root.get_final_transform() * canvas_pos


func click(canvas_pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var pos: Vector2 = _win(canvas_pos)
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	root.push_input(mv)
	await process_frame
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)
		await process_frame
	await process_frame


func drag(from: Vector2, to: Vector2) -> void:
	var a: Vector2 = _win(from)
	var b: Vector2 = _win(to)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = a
	down.global_position = a
	root.push_input(down)
	await process_frame
	for i in range(1, 9):
		var mv := InputEventMouseMotion.new()
		mv.position = a.lerp(b, i / 8.0)
		mv.global_position = mv.position
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(mv)
		await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = b
	up.global_position = b
	root.push_input(up)
	await process_frame


func type_text(text: String) -> void:
	for ch in text:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.unicode = ch.unicode_at(0)
		ev.keycode = KEY_NONE
		root.push_input(ev)
		await process_frame


func key(code: Key, ctrl: bool = false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.pressed = pressed
		ev.keycode = code
		ev.ctrl_pressed = ctrl
		root.push_input(ev)
		await process_frame


func find_button(parent: Node, prefix: String) -> Button:
	for b in parent.find_children("*", "Button", true, false):
		if (b as Button).visible and (b as Button).is_visible_in_tree() and (b as Button).text.begins_with(prefix):
			return b
	return null


func press(parent: Node, prefix: String) -> bool:
	var b: Button = find_button(parent, prefix)
	if b == null:
		printerr("    (no visible button starting with '%s')" % prefix)
		return false
	await click(b.get_global_rect().get_center())
	return true


func cell_pos(canvas: Control, c: Vector2i) -> Vector2:
	return canvas.get_global_transform_with_canvas() * canvas.cell_center(c)


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_front_end_ui"
	PilotRoster.clear_saved()
	for m in CustomMaps.list_saved():
		CustomMaps.delete(str(m["id"]))
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# ---------------- main menu
	check(find_button(main.menu_root, "NEW BATTLE") != null and find_button(main.menu_root, "MAP BUILDER") != null and find_button(main.menu_root, "HANGAR & PILOTS") != null, "menu v1 shows NEW BATTLE, HANGAR & PILOTS and MAP BUILDER")
	check(not main.menu_root.lab_row.visible, "Combat Lab buttons are hidden behind the developer toggle")
	await press(main.menu_root, "HOW TO PLAY")
	check(main.menu_root.howto.visible, "How to Play opens")
	await press(main.menu_root.howto, "Got it")
	check(not main.menu_root.howto.visible, "How to Play closes")

	# ---------------- pilot foundry
	await press(main.menu_root, "NEW BATTLE")
	check(main.menu_root.page_new.visible and find_button(main.menu_root, "Pass & Play") != null, "NEW BATTLE opens the setup page")
	await press(main.menu_root, "CREATE PILOTS")
	var pc = main.pilot_creator
	check(pc.visible and not main.menu_root.visible, "CREATE PILOTS opens the Pilot Foundry")
	check(pc.roster["pilots"].size() == 4, "starts from the Four Horsemen")
	await press(pc, "+ Add pilot")
	check(pc.roster["pilots"].size() == 5 and pc.sel == 4, "Add pilot adds and selects a fifth pilot")
	check(pc.save_btn.disabled, "7 DP roster cannot be saved (cap 6)")
	await press(pc, "Remove this pilot")
	check(pc.roster["pilots"].size() == 4 and not pc.save_btn.disabled, "Remove brings it back to a saveable 6 DP")

	# Rename the first pilot by clicking the callsign box and typing.
	await press(pc, "▶")
	check(pc.sel == 0, "clicking a roster row selects that pilot")
	await click(pc.callsign_edit.get_global_rect().get_center())
	await key(KEY_A, true)
	await key(KEY_BACKSPACE)
	await type_text("Kestrel")
	check(str(pc.roster["pilots"][0]["callsign"]) == "Kestrel", "typed callsign: " + str(pc.roster["pilots"][0]["callsign"]))
	var hair_before: String = str(pc.roster["pilots"][0]["look"]["hair"])
	var rows: Array = pc.look_box.get_children()
	var hair_row: Node = null
	for r in rows:
		if r.get_child_count() > 0 and str(r.get_child(0).name).begins_with("hair_"):
			hair_row = r
	var pick: Button = null
	for sw in hair_row.get_children():
		if not str(sw.name).ends_with("_" + hair_before):
			pick = sw
			break
	var pick_name: String = str(pick.name)
	await click(pick.get_global_rect().get_center())
	if OS.get_environment("FOUNDRY_SHOT") != "":
		await process_frame
		root.get_texture().get_image().save_png(OS.get_environment("FOUNDRY_SHOT"))
	check(str(pc.roster["pilots"][0]["look"]["hair"]) != hair_before and pick_name.ends_with("_" + str(pc.roster["pilots"][0]["look"]["hair"])), "clicking a hair swatch changes the portrait layer")
	var chassis_before: String = str(pc.roster["pilots"][0]["chassis"])
	await click((chassis_row(pc).get_child(3) as Button).get_global_rect().get_center())
	check(str(pc.roster["pilots"][0]["chassis"]) != chassis_before, "chassis arrow changes the chassis class")
	await click((chassis_row(pc).get_child(1) as Button).get_global_rect().get_center())
	check(str(pc.roster["pilots"][0]["chassis"]) == chassis_before, "and back")
	# Make pilot 2 the starter.
	await press(pc, "Bastion")
	await press(pc, "Start on the field")
	check(str(pc.roster["active"]) == str(pc.roster["pilots"][1]["id"]), "Start on the field picks the starting pilot")
	await press(pc, "SAVE ROSTER")
	check(not PilotRoster.load_saved().is_empty(), "SAVE ROSTER writes the roster")
	await press(pc, "Back")
	check(main.menu_root.visible and not pc.visible, "Back returns to the menu")
	var names: Array = []
	for card in main.menu_root.roster_row.get_children():
		names.append((card.get_child(1) as Label).text)
	check("Kestrel" in names, "menu roster shows the new callsign")

	# Battle uses the saved roster.
	await press(main.menu_root, "Play TERA vs computer")
	await process_frame
	check(main.game != null and main.game.players[0].preset_name == "Four Horsemen", "battle uses the saved roster")
	var starter = null
	for u in main.game.units_of(0):
		if u.kind == "commander":
			starter = u
	check(starter != null and starter.display_name == "Bastion", "the chosen starter is the commander on the field")
	check(main.game.players[0].slot(str(pc.roster["pilots"][0]["id"]))["state"] == "reserved", "Kestrel waits in reserve")
	await create_timer(1.2).timeout
	main._show_menu()
	await process_frame

	# ---------------- map builder
	await press(main.menu_root, "MAP BUILDER")
	var mb = main.map_builder
	check(mb.visible, "MAP BUILDER opens")
	await press(mb, "Blank map")
	check(mb.map["hq"].is_empty() and not mb.checked["ok"], "Blank map starts empty and not yet playable")
	var cv = mb.canvas
	await press(mb, "TERA HQ")
	await click(cell_pos(cv, Vector2i(1, 4)))
	await press(mb, "Kaiju HQ")
	await click(cell_pos(cv, Vector2i(10, 3)))
	check(mb.map["hq"].size() == 2, "two HQs placed by clicking")
	await press(mb, "Earth node")
	await click(find_button(mb.owner_row, ">").get_global_rect().get_center())   # owner: Player 1
	await click(cell_pos(cv, Vector2i(2, 6)))
	await click(find_button(mb.owner_row, ">").get_global_rect().get_center())   # owner: Player 2
	await click(cell_pos(cv, Vector2i(9, 1)))
	await click(find_button(mb.owner_row, ">").get_global_rect().get_center())   # owner: Neutral
	await press(mb, "Fire node")
	await click(cell_pos(cv, Vector2i(6, 4)))
	check(mb.map["nodes"].size() == 3, "three nodes placed")
	check(mb.checked["ok"], "map becomes playable: " + str(mb.checked["errors"]))
	check(mb.checked["map"]["starting_units"].size() == 4, "start spots filled in next to the HQs")
	# Drag-paint a forest strip.
	await press(mb, "Forest")
	await drag(cell_pos(cv, Vector2i(4, 1)), cell_pos(cv, Vector2i(7, 1)))
	var forest: int = 0
	for col in range(4, 8):
		if CustomMaps.terrain_at(mb.map, col, 1) == "forest":
			forest += 1
	check(forest == 4, "dragging paints every hex along the way (%d of 4)" % forest)
	await key(KEY_Z, true)
	check(CustomMaps.terrain_at(mb.map, 5, 1) == "plains", "Ctrl+Z undoes the stroke")
	# Right click erases the fire node.
	await click(cell_pos(cv, Vector2i(6, 4)), MOUSE_BUTTON_RIGHT)
	check(mb.map["nodes"].size() == 2, "right click erases a node")
	await key(KEY_Z, true)
	check(mb.map["nodes"].size() == 3, "undo brings it back")
	mb.name_edit.text = "Test Arena"
	await press(mb, "SAVE MAP")
	check(CustomMaps.list_saved().size() == 1, "SAVE MAP stores the map")
	await press(mb, "Play it: Pass & Play")
	await process_frame
	check(main.game != null and main.scenario_id == "custom:test_arena", "Play it starts a battle on the custom map")
	check(main.game.width == 12 and main.game.height == 8 and main.game.terrain_at(Hex.offset_to_axial(5, 1)) == "plains", "battle uses the built terrain")
	main._show_menu()
	await process_frame
	check(main.scenario_btn.text.contains("Test Arena"), "menu map button shows the custom map")

	PilotRoster.clear_saved()
	CustomMaps.delete("custom:test_arena")
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func chassis_row(pc: Node) -> Node:
	for c in pc.details_box.get_children():
		if c is HBoxContainer and c.get_child_count() > 3 and c.get_child(0) is Label and (c.get_child(0) as Label).text == "Chassis" and not c.is_queued_for_deletion():
			return c
	return null

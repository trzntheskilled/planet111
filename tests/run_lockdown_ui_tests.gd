extends SceneTree
## LOCKDOWN TEST on screen (v0.15-lab). Needs a window:
##   godot --path . -s res://tests/run_lockdown_ui_tests.gd
## LD_SHOT=/path/prefix writes screenshots (prefix_ring.png, prefix_node.png).

const Storage = preload("res://scripts/front_end/storage.gd")
const Hex = preload("res://scripts/core/hex.gd")
const MenuScreen = preload("res://scripts/front_end/menu_screen.gd")

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


func cmd_of(g: RefCounted, pi: int) -> RefCounted:
	for u in g.units_of(pi):
		if u.is_commander():
			return u
	return null


func shot(name: String) -> void:
	if OS.get_environment("LD_SHOT") != "":
		root.get_texture().get_image().save_png(OS.get_environment("LD_SHOT") + "_" + name + ".png")


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_lockdown_ui"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.autosave_enabled = false
	var mr := main.menu_root as MenuScreen
	check(mr.lockdown_btns.has("ai_kaiju") and mr.lockdown_btns.has("hotseat"), "NEW BATTLE has the LOCKDOWN TEST buttons")
	mr.show_new_battle()
	await process_frame
	mr.lockdown_btns["ai_kaiju"].pressed.emit()
	await process_frame
	var g = main.game
	check(main.lockdown != null and g.v2.has("node_cap"), "the lockdown test starts with the test economy")
	var tc = cmd_of(g, 0)
	var kc = cmd_of(g, 1)
	# Stage a fight on open ground in the middle of the map.
	var center: Vector2i = Hex.offset_to_axial(6, 3)
	for u in g.units.values():
		if u != tc and u != kc and Hex.distance(u.cell, center) <= 4:
			g.units.erase(u.id)
	kc.cell = center
	tc.cell = center + Hex.DIRECTIONS[3]
	tc.ap = 2
	tc.attacks_made = 0
	tc.moves_made = 0
	var droid = g._new_unit(0, "support", "tera_droid_a", "Droid Alpha", center + Hex.DIRECTIONS[4] * 2, g.rules.support_stats("tera_droid_a"))
	var pup = g._new_unit(1, "support", "kaiju_fire_1", "Emberkin", center + Hex.DIRECTIONS[0] * 2, g.rules.support_stats("kaiju_fire_1"))
	main.board.animate = false
	main.board.selected_uid = tc.id
	main._refresh()
	await process_frame
	check(main.board.targets.has(kc.cell), "the normal attack shows Ashwing as a target")
	main._on_cell_clicked(kc.cell)
	main._confirm_attack()
	await create_timer(0.1).timeout
	check(main.lockdown.active(), "confirming an attack on a commander drops the pylons")
	check(not main.board.lock_cells.is_empty() and main.board.lock_cells.has(droid.cell) and main.board.lock_cells.has(pup.cell), "the ring covers the nearby units")
	check(main.lockdown.is_locked(droid) and main.lockdown.is_locked(pup), "units near the fight are locked in")
	check(main.lab_moves_box.visible and main.lab_move_btns.has("end_round") and main.lab_move_btns.has("retreat"), "the lockdown panel shows END ROUND and RETREAT")
	check(main.lab_move_btns.size() >= 4, "the mech's moves are listed (%d buttons)" % main.lab_move_btns.size())
	await create_timer(0.2).timeout
	shot("ring")
	# Use a move on Ashwing by clicking it.
	var hp0: int = kc.hp
	var mv: String = ""
	for m in main.lockdown.moves_for(tc):
		if main.lockdown.targets_for(tc, m).has(kc.cell):
			mv = str(m["id"])
			break
	check(mv != "", "a move reaches Ashwing")
	main.lab_move_btns[mv].pressed.emit()
	await process_frame
	check(main.board.targets.has(kc.cell), "the picked move marks Ashwing in red")
	main._on_cell_clicked(kc.cell)
	main._confirm_attack()
	await create_timer(0.1).timeout
	check(kc.hp < hp0, "the move hits (Ashwing %d -> %d)" % [hp0, kc.hp])
	check(main.game.get_unit(tc.id) != null and main.lockdown._acted(tc)["move"], "the mech has used its move this round")
	# The droid steps inside the ring.
	main.board.selected_uid = droid.id
	main._refresh()
	await process_frame
	var steps: Dictionary = main.board.reach
	check(not steps.is_empty(), "the droid shows blue step hexes")
	var outside: bool = false
	for c in steps.keys():
		if not main.board.lock_cells.has(c):
			outside = true
	check(not outside, "no step leaves the ring")
	main.lab_move_btns["end_round"].pressed.emit()
	await create_timer(0.5).timeout
	var waited: int = 0
	while main.lockdown.active() and int(main.lockdown.fight["side"]) == 1 and waited < 60:
		await create_timer(0.1).timeout
		waited += 1
	check(not main.lockdown.active() or int(main.lockdown.fight["side"]) == 0, "the computer plays the Kaiju round and hands back")
	if main.lockdown.active():
		check(int(main.lockdown.fight["round"]) == 2, "round 2")
		shot("round2")
		# Retreat: the droid stays behind.
		if g.units.has(droid.id) and g.units.has(tc.id):
			main.board.selected_uid = droid.id
			main._refresh()
			await process_frame
			main.lab_move_btns["retreat"].pressed.emit()
			await process_frame
			check(main.lockdown.withdrawing(tc), "RETREAT: the mech withdraws, the droid stays as rearguard")
		# Play out the rounds.
		var guard_i: int = 0
		while main.lockdown.active() and guard_i < 40:
			if int(main.lockdown.fight["side"]) == 0 and main.lab_move_btns.has("end_round"):
				main.lab_move_btns["end_round"].pressed.emit()
			await create_timer(0.2).timeout
			guard_i += 1
	check(not main.lockdown.active(), "the lockdown ends")
	check(main.board.lock_cells.is_empty() and not main.lab_moves_box.visible, "the pylons and the panel are gone")
	check(not main.ai_running, "the player's turn goes on")
	# Node popup: unit cap and upgrade.
	var node = null
	for n in g.nodes:
		if n.owner == 0 and not n.is_hq and n.element != "city":
			node = n
			break
	if node == null:
		for n in g.nodes:
			if not n.is_hq and n.element != "city" and n.element != "adaptive":
				node = n
				node.owner = 0
				break
	g.players[0].resource = 30
	main.board.selected_uid = -1
	main._on_cell_clicked(node.cell)
	await create_timer(0.2).timeout
	var found: bool = false
	for b in main.actions_box.get_children():
		if b is Button and (b as Button).text.begins_with("UPGRADE NODE"):
			found = true
			(b as Button).pressed.emit()
			break
	check(found, "a node popup has UPGRADE NODE")
	check(node.level == 1, "pressing it upgrades the node")
	check(main.info_label.text.find("Units alive") >= 0, "the node shows its units alive / cap")
	shot("node")
	# HQ popup: commanders deploy from the Barracks.
	var hq = g.hq_of(0)
	main._on_cell_clicked(hq.cell)
	await create_timer(0.2).timeout
	check(main.info_label.text.find("Barracks") >= 0, "the HQ popup is the Barracks")
	shot("hq")
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

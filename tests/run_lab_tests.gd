extends SceneTree
## COMBAT LAB tests (experiment, 2026-12-14). Needs a window:
##   godot --path . -s res://tests/run_lab_tests.gd
## LAB_SHOT=/path/prefix writes screenshots (prefix_b.png, prefix_c.png).

const Storage = preload("res://scripts/front_end/storage.gd")
const LabCombat = preload("res://scripts/lab/lab_combat.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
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


## Free hex at distance d from c (straight line east / west), for staging fights.
func place(g: RefCounted, u: RefCounted, c: Vector2i) -> void:
	u.cell = c


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("Lab tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_lab"
	test_setup()
	test_moves_b()
	test_encounter_logic()
	await test_ui()
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func new_lab(style: String) -> LabCombat:
	var g := GameEngine.new()
	var lab := LabCombat.new(style)
	var r: Dictionary = lab.start(g, [1])
	check(r["ok"], "lab %s starts" % style)
	return lab


func test_setup() -> void:
	print("-- lab setup")
	var lab := new_lab("A")
	var g: RefCounted = lab.game
	var a = cmd_of(g, 0)
	var k = cmd_of(g, 1)
	check(a != null and k != null, "both commanders on the map")
	check(a.tier == 2 and k.tier == 2, "Atlas is Mk III and Ashwing is Stage III")
	check(a.asset.find("atlas_mk3") >= 0, "Atlas uses the Mk III sprite (%s)" % a.asset)
	check(k.asset.find("s3") >= 0 or k.asset.find("stage_3") >= 0 or k.asset.find("_3") >= 0, "Ashwing uses its Stage III sprite (%s)" % k.asset)
	check(g.units_of(0).size() == 3 and g.units_of(1).size() == 3, "two supports each")
	check(g.rules.scenario.get("id", "") == "combat_lab", "the small lab map")
	var has_city: bool = false
	var has_forest: bool = false
	for c in g.terrain.keys():
		has_city = has_city or g.terrain_at(c) == "building"
		has_forest = has_forest or g.terrain_at(c) == "forest"
	var fire_node: bool = false
	for n in g.nodes:
		fire_node = fire_node or n.element == "fire"
	check(has_city and has_forest and fire_node, "the map has a city, a forest and a Fire production node")
	check(lab.moves_for(a).size() == 4 and lab.moves_for(k).size() == 4, "Stage III / Mk III commanders know 4 moves")
	check(lab.moves_for(g.units_of(0)[1]).is_empty(), "supports have no move list (basic attack)")


func test_moves_b() -> void:
	print("-- style B moves")
	var lab := new_lab("B")
	var g: RefCounted = lab.game
	var a = cmd_of(g, 0)
	var k = cmd_of(g, 1)
	# clear the supports out of the way
	for u in g.units.values():
		if not u.is_commander():
			u.cell = Vector2i(-50 - u.id, 0)
	var center: Vector2i = Hex.offset_to_axial(5, 3)
	a.cell = center
	k.cell = center + Hex.DIRECTIONS[0]
	var pf: Dictionary = lab.move_def(a, "piston_fist")
	var expect: int = maxi(1, g.damage_preview(a, k) + 2)
	check(lab.move_damage(a, k, pf) == expect, "Piston Fist = normal damage +2 (%d)" % expect)
	check(lab.move_error(a, lab.move_def(a, "shield_charge"), k.cell) != "", "Shield Charge needs range 2-3")
	var hp0: int = k.hp
	var r: Dictionary = lab.use_move(a.id, "piston_fist", k.cell)
	check(r["ok"] and k.hp == hp0 - expect, "Piston Fist hits for %d" % expect)
	check(a.attacks_made == 1, "a move uses an attack")
	# cooldown move: missile salvo from range 2 with splash
	k.cell = center + Hex.DIRECTIONS[0] * 2
	var ember = null
	for u in g.units_of(1):
		if not u.is_commander():
			ember = u
			break
	ember.cell = k.cell + Hex.DIRECTIONS[1]
	var e0: int = ember.hp
	a.ap = 2
	r = lab.use_move(a.id, "missile_salvo", k.cell)
	check(r["ok"] and ember.hp < e0, "Missile Salvo splashes the unit next to the target")
	check(lab.turns_left(a, "missile_salvo") == 3, "Missile Salvo recharges for 3 turns")
	check(lab.move_error(a, lab.move_def(a, "missile_salvo"), k.cell) != "", "it cannot be used again while recharging")
	# Ashwing's turn: dive, burst, breath
	g.cmd_end_turn()
	k = cmd_of(g, 1)
	if k == null:
		check(false, "Ashwing survived to its turn")
		return
	k.cell = center + Hex.DIRECTIONS[3] * 3
	var dv: Dictionary = lab.move_def(k, "phoenix_dive")
	check(lab.move_error(k, dv, a.cell) == "", "Phoenix Dive reaches 3 hexes")
	r = lab.use_move(k.id, "phoenix_dive", a.cell)
	check(r["ok"] and Hex.distance(k.cell, a.cell) == 1, "Phoenix Dive lands Ashwing next to its target")
	var sup = null
	for u in g.units_of(0):
		if not u.is_commander():
			sup = u
			break
	sup.cell = k.cell + (k.cell - a.cell)
	if g.unit_at(sup.cell) != sup or not g.in_bounds(sup.cell):
		for d in Hex.DIRECTIONS:
			var c: Vector2i = k.cell + d
			if g.in_bounds(c) and g.unit_at(c) == null:
				sup.cell = c
				break
	var se: Dictionary = lab.move_def(k, "solar_eruption")
	var ts: Dictionary = lab.targets_for(k, se)
	check(ts.size() == 2, "Solar Eruption hits both enemies around Ashwing (%d)" % ts.size())
	var ah: int = a.hp
	var sh: int = sup.hp
	r = lab.use_move(k.id, "solar_eruption", k.cell)
	check(r["ok"] and a.hp < ah and (sup.hp < sh or not g.units.has(sup.id)), "Solar Eruption damages every enemy around")
	check(r["hits"].size() == 2, "two hits reported")
	g.cmd_end_turn()
	g.cmd_end_turn()
	k.ap = 2
	k.attacks_made = 0
	if g.units.has(a.id):
		check(lab.turns_left(k, "solar_eruption") == 2, "Solar Eruption waits 3 of Ashwing's turns (2 left after one)")
		var ib: Dictionary = lab.move_def(k, "inferno_breath")
		r = lab.use_move(k.id, "inferno_breath", a.cell)
		check(r["ok"] and g.burning.has(a.cell), "Inferno Breath scorches the target's hex")
	# support bonus
	var lab2 := new_lab("B")
	var g2: RefCounted = lab2.game
	var a2 = cmd_of(g2, 0)
	var k2 = cmd_of(g2, 1)
	a2.cell = center
	k2.cell = center + Hex.DIRECTIONS[0]
	var n: int = 0
	for u in g2.units_of(0):
		if not u.is_commander():
			u.cell = k2.cell + Hex.DIRECTIONS[1 + n]
			n += 1
	check(lab2.support_bonus(a2, k2.cell) == 2, "two allies next to the target add +2")
	print("   ai pick: %s" % str(lab2.ai_pick(a2)))
	check(not lab2.ai_pick(a2).is_empty(), "the computer can pick a move")


func test_encounter_logic() -> void:
	print("-- style C sides")
	var lab := new_lab("C")
	var g: RefCounted = lab.game
	var a = cmd_of(g, 0)
	var k = cmd_of(g, 1)
	var center: Vector2i = Hex.offset_to_axial(5, 3)
	a.cell = center
	k.cell = center + Hex.DIRECTIONS[0] * 2
	var al = g.units_of(0)[1]
	al.cell = center + Hex.DIRECTIONS[3]
	var far = g.units_of(0)[2]
	far.cell = Hex.offset_to_axial(0, 6)
	var en = g.units_of(1)[1]
	en.cell = k.cell + Hex.DIRECTIONS[0]
	var sides: Array = lab.encounter_sides(a, k)
	check(sides[0].size() == 2 and al in sides[0] and not (far in sides[0]), "an ally next to the attacker joins, a far one does not")
	check(sides[1].size() >= 2 and en in sides[1], "an ally next to the defender joins")
	check(lab.encounter_moves(al).size() == 1 and str(lab.encounter_moves(al)[0]["id"]) == "basic", "a support fights with its basic attack")


func test_ui() -> void:
	print("-- lab UI")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.autosave_enabled = false
	check((main.menu_root as MenuScreen).lab_buttons.has("B"), "main menu has the COMBAT LAB buttons")
	var mr := main.menu_root as MenuScreen
	mr.set_dev_lab(true)
	check(mr.lab_row.visible and MenuScreen.dev_lab(), "the developer toggle shows the lab buttons")
	mr.set_dev_lab(false)
	check(not mr.lab_row.visible, "and hides them again")
	main._start_lab("B", "ai_kaiju")
	await process_frame
	var g = main.game
	check(main.lab != null and main.lab.style == "B", "lab B started")
	var a = cmd_of(g, 0)
	var k = cmd_of(g, 1)
	a.cell = Hex.offset_to_axial(5, 3)
	k.cell = a.cell + Hex.DIRECTIONS[0]
	main.board.selected_uid = a.id
	main._refresh()
	await process_frame
	check(main.lab_moves_box.visible and main.lab_move_btns.size() == 4, "selecting Atlas shows its 4 moves")
	main.lab_move_btns["piston_fist"].pressed.emit()
	await process_frame
	check(main.board.targets.has(k.cell), "the picked move marks Ashwing as a red target")
	main.lab.data["focus_seconds"] = 0.4
	var hp0: int = k.hp
	main._attack(a.id, k.id)
	await process_frame
	check(main.lab_banner.visible and main.lab_banner.text.find("PISTON FIST") >= 0, "the clash banner shows the move name")
	check(main.board.scale.x >= 2.0, "the camera zooms in on the clash")
	if OS.get_environment("LAB_SHOT") != "":
		await create_timer(0.15).timeout
		root.get_texture().get_image().save_png(OS.get_environment("LAB_SHOT") + "_b.png")
	await create_timer(0.6).timeout
	check(not main.lab_banner.visible and k.hp < hp0, "then the camera returns and the damage stays")
	if OS.get_environment("LAB_SHOT") != "":
		main.board.selected_uid = a.id
		main._refresh()
		await create_timer(0.1).timeout
		root.get_texture().get_image().save_png(OS.get_environment("LAB_SHOT") + "_b2.png")

	# Style C: an attack opens the encounter screen; the computer answers by itself.
	main._start_lab("C", "ai_kaiju")
	await process_frame
	g = main.game
	a = cmd_of(g, 0)
	k = cmd_of(g, 1)
	a.cell = Hex.offset_to_axial(5, 3)
	k.cell = a.cell + Hex.DIRECTIONS[0]
	g.units_of(0)[1].cell = a.cell + Hex.DIRECTIONS[3]
	g.units_of(1)[1].cell = k.cell + Hex.DIRECTIONS[0]
	main.encounter.auto_delay = 0.0
	main._attack(a.id, k.id)
	await process_frame
	var ev = main.encounter
	check(ev.visible and ev.sides[0].size() == 2 and ev.sides[1].size() == 2, "the encounter screen opens with allies on both sides")
	check(ev.current() == a and ev.buttons.has("move:piston_fist"), "Atlas acts first with its 4 moves")
	if OS.get_environment("LAB_SHOT") != "":
		await create_timer(0.1).timeout
		root.get_texture().get_image().save_png(OS.get_environment("LAB_SHOT") + "_c.png")
	var guard: int = 0
	while not ev.done and guard < 40:
		guard += 1
		var u = ev.current()
		if u == null:
			await process_frame
			continue
		if g.players[u.owner].is_ai:
			await process_frame
			continue
		var mvs: Array = main.lab.encounter_moves(u)
		var picked: bool = false
		for mv in mvs:
			if ev.buttons.has("move:" + str(mv["id"])) and not ev.buttons["move:" + str(mv["id"])].disabled:
				ev.pick_move(str(mv["id"]))
				picked = true
				break
		if not picked:
			break
		if not ev.done and ev.current() == u and not ev.picked_move.is_empty():
			for f in ev._foes(u):
				ev._target_pressed(f)
				break
		await process_frame
	check(ev.done, "the encounter ends (rounds or a side falls)")
	check(ev.log_lines.size() >= 4, "it logs every move (%d lines)" % ev.log_lines.size())
	if OS.get_environment("LAB_SHOT") != "":
		await create_timer(0.1).timeout
		root.get_texture().get_image().save_png(OS.get_environment("LAB_SHOT") + "_c2.png")
	var k_hp: int = int(ev.hp[k.id])
	ev.buttons["close"].pressed.emit()
	await process_frame
	check(not ev.visible, "Return to the map closes it")
	check((g.units.has(k.id) and k.hp == k_hp) or (k_hp <= 0 and not g.units.has(k.id)), "the result is written back to the map")
	check(not g.units.has(a.id) or a.attacks_made >= a.max_attacks, "everyone who fought has used their attack")
	main._show_menu()

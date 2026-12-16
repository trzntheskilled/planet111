extends SceneTree
## Headless rules tests. Run from the project folder:
##   godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = something failed.

const Hex = preload("res://scripts/core/hex.gd")
const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const UnitState = preload("res://scripts/model/unit_state.gd")
const NodeState = preload("res://scripts/model/node_state.gd")
const SimpleAI = preload("res://scripts/ai/simple_ai.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	var tests: Array[String] = [
		"test_hex_math", "test_rules_load", "test_map_and_bounds",
		"test_initial_grant", "test_overbudget_formation_rejected",
		"test_movement_rules", "test_capture_needs_hold", "test_capture_cancelled_if_left",
		"test_contested_node_blocks_income_and_production", "test_income_once_per_turn",
		"test_recruit_exact_node", "test_recruit_rejections_are_atomic", "test_enemy_captured_node_uses_own_catalog",
		"test_reserve_deploy", "test_reserve_rejections", "test_combat_damage_and_range",
		"test_death_clears_occupancy_and_commander_loss_not_defeat", "test_defeat_without_commanders",
		"test_hq_capture_wins", "test_restart_resets", "test_ai_plays_legally", "test_canon_flags",
		"test_terrain_costs", "test_set_pieces_match_terrain", "test_city_capture_crown_income", "test_devour_city_block", "test_city_ai_soak", "test_basic_droids", "test_remains_decay_and_harvest", "test_remains_feed_heals", "test_city_garrison_income", "test_city_rebuild", "test_city_upgrades", "test_city_hive", "test_city_fortress", "test_mech_sprites", "test_pass_through_and_no_opposing_stack", "test_wind_air_production",
		"test_water_dock_production_and_movement", "test_dock_is_not_a_capture_location",
		"test_skyscout_land_capture_and_takeoff", "test_layer_targeting", "test_line_of_sight",
		"test_retaliation", "test_submerged_switch", "test_air_does_not_capture_or_contest",
		"test_research_basic_and_advanced", "test_twin_shores_scenario",
		"test_retaliation_refresh_both_orders", "test_twin_shores_conventions",
		"test_tera_upgrade_rejections_atomic", "test_tera_upgrade_timer_and_stats",
		"test_tera_upgrade_both_player_orders", "test_upgrade_interrupted_by_destruction",
		"test_upgrade_canon_and_ai", "test_wait_command",
	]
	for t in tests:
		current = t
		var before: int = failed
		call(t)
		print(("  ok    " if failed == before else "  FAIL  ") + t)
	print("\n%d checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("    [%s] %s" % [current, msg])


func fresh(ai: Array = []) -> GameEngine:
	var g := GameEngine.new()
	var r: Dictionary = g.new_match(Rules.load_default(), ai)
	check(r["ok"], "new_match failed: " + str(r.get("error", "")))
	return g


func ax(col: int, row: int) -> Vector2i:
	return Hex.offset_to_axial(col, row)


func first(g: GameEngine, pi: int, kind: String) -> UnitState:
	for u in g.units_of(pi):
		if u.kind == kind:
			return u
	return null


## Ends turns until it is player pi's turn again.
func cycle_to(g: GameEngine, pi: int) -> void:
	g.cmd_end_turn()
	while g.active != pi and not g.is_over():
		g.cmd_end_turn()


# ------------------------------------------------------------------ tests

func test_hex_math() -> void:
	check(Hex.neighbors(Vector2i(3, 3)).size() == 6, "six neighbors")
	for nb in Hex.neighbors(Vector2i(3, 3)):
		check(Hex.distance(Vector2i(3, 3), nb) == 1, "neighbor distance 1")
	check(Hex.distance(Vector2i(0, 0), Vector2i(3, -1)) == 3, "distance 3")
	for row in 8:
		for col in 12:
			var a: Vector2i = Hex.offset_to_axial(col, row)
			check(Hex.axial_to_offset(a) == Vector2i(col, row), "offset roundtrip")
			check(Hex.from_pixel(Hex.to_pixel(a, 37.0), 37.0) == a, "pixel roundtrip")


func test_rules_load() -> void:
	var r: Rules = Rules.load_default()
	check(r.load_error == "", "rules load without error")
	check(r.get_int(["combat", "ap"]) == 2, "AP read from JSON")
	check(r.get_int(["deployment", "cap_dp"]) == 6, "DP cap read from JSON")


func test_map_and_bounds() -> void:
	var g := fresh()
	check(g.width == 12 and g.height == 8, "12x8 map")
	check(g.terrain.size() == 96, "96 tiles")
	check(not g.in_bounds(ax(12, 0)) and not g.in_bounds(ax(0, 8)), "out of bounds detected")
	for n in g.nodes:
		check(g.rules.is_passable(g.terrain_at(n.cell)), "node %s on passable terrain" % n.id)
	var elems: Array = []
	for n in g.nodes:
		elems.append(n.element)
	for e in ["earth", "fire", "wind", "water", "hq"]:
		check(e in elems, "map has %s node" % e)


func test_initial_grant() -> void:
	var g := fresh()
	for pi in 2:
		var us: Array = g.units_of(pi)
		check(us.size() == 2, "player %d starts with exactly 2 units" % pi)
		check(g.commanders_on_map(pi) == 1, "exactly one commander active")
		check(first(g, pi, "scout") != null, "one scout")
		check(g.support_count(pi) == 0, "no free support units")
		var owned: int = 0
		for n in g.nodes:
			if n.owner == pi and not n.is_hq:
				owned += 1
		check(owned == 1, "one owned starter node")
	var tera = g.players[0]
	check(tera.preset_name == "Four Horsemen", "TERA uses Four Horsemen")
	check(tera.committed_dp() == 6, "Four Horsemen DP = 6")
	var reserved: int = 0
	var act: int = 0
	for s in tera.reserve:
		if s["state"] == "reserved":
			reserved += 1
		elif s["state"] == "active":
			act += 1
	check(act == 1 and reserved == 3, "one mech active, three in reserve")
	check(tera.resource == 8 and g.players[1].resource == 10, "starting EP 8 / Biomass 10")
	check(g.active == 0 and g.turn == 1, "player 1 starts")


func test_overbudget_formation_rejected() -> void:
	var g := GameEngine.new()
	var big := {"name": "Too Big", "active_slot": "a", "slots": [
		{"id": "a", "chassis": "heavy"}, {"id": "b", "chassis": "heavy"}, {"id": "c", "chassis": "light"}]}
	var r: Dictionary = g.new_match(Rules.load_default(), [], {"tera": big})
	check(not r["ok"], "7 DP formation rejected")
	var dup := {"active_slot": "a", "slots": [{"id": "a", "chassis": "light"}, {"id": "a", "chassis": "light"}]}
	check(not g.build_reserve("tera", dup)["ok"], "duplicate commander ids rejected")


func test_movement_rules() -> void:
	var g := fresh()
	var c = first(g, 0, "commander")
	var reach: Dictionary = g.reachable(c)
	for cell in reach.keys():
		check(g.rules.is_passable(g.terrain_at(cell)), "no mountain/ocean in reach")
		check(g.unit_at(cell) == null, "no occupied tile in reach")
		check(reach[cell] <= c.move, "within move range")
	var scout = first(g, 0, "scout")
	check(not reach.has(scout.cell), "cannot move onto ally")
	var mountain_found := false
	for cell in g.terrain.keys():
		if g.terrain_at(cell) == "mountain" or g.terrain_at(cell) == "ocean":
			c.cell = cell
			mountain_found = true
			break
	c.cell = ax(2, 4)
	check(mountain_found, "map has blocking terrain")
	var dest: Vector2i = reach.keys()[0]
	check(g.cmd_move(c.id, dest)["ok"], "legal move works")
	var again: Array = g.reachable(c).keys()
	check(not g.cmd_move(c.id, again[0])["ok"], "second move rejected")
	var enemy = first(g, 1, "scout")
	check(not g.cmd_move(enemy.id, enemy.cell + Vector2i(-1, 0))["ok"], "cannot move enemy unit")
	scout.ap = 0
	var sr: Array = g.reachable(scout).keys()
	check(not g.cmd_move(scout.id, sr[0])["ok"], "no move with 0 AP")


func test_capture_needs_hold() -> void:
	var g := fresh()
	var scout = first(g, 0, "scout")
	var n = g.node_by_id("earth_west")
	scout.cell = n.cell + Vector2i(-1, 0)
	check(g.cmd_move(scout.id, n.cell)["ok"], "scout moves onto neutral node")
	check(n.owner == -1, "not captured immediately")
	check(n.pending_player == 0, "capture pending")
	g.cmd_end_turn()
	check(n.owner == -1, "not captured during enemy turn")
	g.cmd_end_turn()
	check(n.owner == 0, "captured at start of next own turn")


func test_capture_cancelled_if_left() -> void:
	var g := fresh()
	var scout = first(g, 0, "scout")
	var n = g.node_by_id("earth_west")
	scout.cell = n.cell + Vector2i(-1, 0)
	g.cmd_move(scout.id, n.cell)
	g.cmd_end_turn()
	# Enemy kills nothing, but we simulate the scout being pushed off (e.g. destroyed).
	g._remove_unit(scout)
	check(n.pending_player == -1, "pending cleared when unit dies")
	g.cmd_end_turn()
	check(n.owner == -1, "no capture after leaving")


func test_contested_node_blocks_income_and_production() -> void:
	var g := fresh()
	var home = g.node_by_id("earth_tera_start")
	var enemy_scout = first(g, 1, "scout")
	enemy_scout.cell = home.cell
	check(g.is_contested(home), "enemy on owned node contests it")
	check(g.income_for(0) == 0, "contested node pays nothing")
	g.players[0].resource = 50
	check(g.recruit_error(home.id, "tera_earth_1") != "", "contested node cannot produce")
	check(g.deploy_error(home.id, "tera_bastion") != "", "contested node cannot deploy")


func test_income_once_per_turn() -> void:
	var g := fresh()
	var tera = g.players[0]
	check(tera.resource == 8, "no income on first turn")
	g.cmd_end_turn()
	var kaiju = g.players[1]
	check(kaiju.resource == 10, "Kaiju no income on its first turn")
	g.cmd_end_turn()
	check(tera.resource == 8 + 3, "one node pays 3 EP on second turn")
	var before: int = tera.resource
	check(g._pay_income(tera) == 0, "second income call in same turn pays nothing")
	check(tera.resource == before, "no double credit")


func test_recruit_exact_node() -> void:
	var g := fresh()
	var p = g.players[0]
	p.resource = 20
	var home = g.node_by_id("earth_tera_start")
	var r: Dictionary = g.cmd_recruit(home.id, "tera_earth_1")
	check(r["ok"], "recruit at owned Earth node: " + str(r["error"]))
	var u = g.unit_at(home.cell)
	check(u != null and u.def_id == "tera_earth_1", "unit spawned exactly on node tile")
	check(u.ap == 0, "new unit has no AP until next own turn")
	check(p.resource == 15, "cost deducted once")
	check(g.support_count(0) == 1, "support count 1")
	check(g.players[0].committed_dp() == 6, "support does not use DP")
	cycle_to(g, 0)
	check(u.ap == 2, "new unit gets AP on next own turn")


func test_recruit_rejections_are_atomic() -> void:
	var g := fresh()
	var p = g.players[0]
	var home = g.node_by_id("earth_tera_start")
	var fire = g.node_by_id("fire_north")
	var hq = g.hq_of(0)
	var wind = g.node_by_id("wind_southeast")
	p.resource = 2
	_reject(g, "insufficient EP", home.id, "tera_earth_1")
	p.resource = 50
	_reject(g, "unowned node", fire.id, "tera_fire_1")
	_reject(g, "generic HQ", hq.id, "tera_earth_1")
	_reject(g, "missing research", home.id, "tera_earth_2")
	_reject(g, "wrong element", home.id, "tera_fire_1")
	_reject(g, "enemy catalog", home.id, "kaiju_earth_1")
	fire.owner = 0
	_reject(g, "fire node cannot build wind fighter", fire.id, "tera_wind_1")
	_reject(g, "fire node cannot build submarine", fire.id, "tera_water_1")
	wind.owner = 0
	_reject(g, "wind node cannot build an earth unit", wind.id, "tera_earth_1")
	# blocked tile
	var scout = first(g, 0, "scout")
	scout.cell = home.cell
	var snap2: String = g.snapshot()
	check(not g.cmd_recruit(home.id, "tera_earth_1")["ok"], "blocked node tile rejected (no adjacent fallback)")
	check(g.snapshot() == snap2, "no change on blocked tile")
	scout.cell = ax(2, 5)
	# repeated production
	check(g.cmd_recruit(home.id, "tera_earth_1")["ok"], "first production ok")
	var spawned = g.unit_at(home.cell)
	spawned.cell = ax(3, 6)
	var snap3: String = g.snapshot()
	check(not g.cmd_recruit(home.id, "tera_earth_1")["ok"], "second production same node same turn rejected")
	check(g.snapshot() == snap3, "no change on repeat")
	# cap
	g.rules.proto["deployment"]["support_cap"] = 1
	cycle_to(g, 0)
	var snap4: String = g.snapshot()
	check(not g.cmd_recruit(home.id, "tera_earth_1")["ok"], "support cap rejected")
	check(g.snapshot() == snap4, "no change at cap")


func _reject(g: GameEngine, label: String, node_id: String, unit_id: String) -> void:
	var snap: String = g.snapshot()
	var r: Dictionary = g.cmd_recruit(node_id, unit_id)
	check(not r["ok"], "rejected: " + label)
	check(g.snapshot() == snap, "no state change: " + label)


func test_enemy_captured_node_uses_own_catalog() -> void:
	var g := fresh()
	var kaiju_home = g.node_by_id("earth_kaiju_start")
	kaiju_home.owner = 0
	g.players[0].resource = 20
	check(g.recruit_error(kaiju_home.id, "tera_earth_1") == "", "TERA can build TERA units at captured Kaiju-start node")
	check(g.recruit_error(kaiju_home.id, "kaiju_earth_1") != "", "TERA cannot build Kaiju units there")
	check(g.income_for(0) == 6, "captured node adds income")
	check(g.income_for(1) == 0, "previous owner loses income")


func test_reserve_deploy() -> void:
	var g := fresh()
	var p = g.players[0]
	var home = g.node_by_id("earth_tera_start")
	p.resource = 12
	var r: Dictionary = g.cmd_deploy_reserve(home.id, "tera_bastion")
	check(r["ok"], "deploy medium pilot at Earth node: " + str(r["error"]))
	check(p.resource == 0, "12 EP spent")
	check(g.commanders_on_map(0) == 2, "exactly one more commander")
	var u = g.unit_at(home.cell)
	check(u != null and u.reserve_slot_id == "tera_bastion" and u.ap == 0, "assigned pilot/mech at node, no AP")
	check(p.slot("tera_bastion")["state"] == "active", "slot marked active")
	u.cell = ax(3, 6)
	cycle_to(g, 0)
	p.resource = 50
	var snap: String = g.snapshot()
	check(not g.cmd_deploy_reserve(home.id, "tera_bastion")["ok"], "same commander cannot deploy twice")
	check(g.snapshot() == snap, "no change on duplicate deploy")


func test_reserve_rejections() -> void:
	var g := fresh()
	var p = g.players[0]
	p.resource = 50
	var fire = g.node_by_id("fire_north")
	var water = g.node_by_id("water_northwest")
	var cases: Array = []
	cases.append(["unowned node", fire.id, "tera_lancer"])
	cases.append(["HQ", g.hq_of(0).id, "tera_lancer"])
	cases.append(["unknown slot", g.node_by_id("earth_tera_start").id, "nope"])
	cases.append(["already active", g.node_by_id("earth_tera_start").id, "tera_vanguard"])
	fire.owner = 0
	cases.append(["fire node, wind pilot", fire.id, "tera_lancer"])
	for c in cases:
		var snap: String = g.snapshot()
		check(not g.cmd_deploy_reserve(c[1], c[2])["ok"], "rejected: " + c[0])
		check(g.snapshot() == snap, "no change: " + c[0])
	check(g.deploy_error(fire.id, "tera_bastion") == "", "fire-affinity pilot may deploy at fire node")
	water.owner = 0
	check(g.deploy_error(water.id, "tera_warden") == "", "water-affinity pilot may deploy at water node")
	p.resource = 7
	check(not g.cmd_deploy_reserve(g.node_by_id("earth_tera_start").id, "tera_lancer")["ok"], "insufficient EP rejected")


func test_combat_damage_and_range() -> void:
	var g := fresh()
	var c = first(g, 0, "commander")
	var es = first(g, 1, "scout")
	es.cell = ax(5, 4)   # plains? row 4 col 5 is volcanic: no cover
	c.cell = ax(4, 4)
	var expected: int = maxi(1, c.attack - es.armor - g.rules.terrain_cover(g.terrain_at(es.cell)))
	check(g.damage_preview(c, es) == expected, "damage formula")
	es.cell = ax(3, 3)
	check(g.terrain_at(es.cell) == "forest", "fixture on forest")
	check(g.damage_preview(c, es) == maxi(1, c.attack - es.armor - 1), "forest cover reduces damage")
	var far = first(g, 1, "commander")
	far.cell = ax(10, 6)
	var snap: String = g.snapshot()
	check(not g.cmd_attack(c.id, far.id)["ok"], "out of range rejected")
	check(not g.cmd_attack(c.id, first(g, 0, "scout").id)["ok"], "cannot attack ally")
	check(g.snapshot() == snap, "failed attacks change nothing")
	es.cell = ax(5, 4)
	var hp0: int = es.hp
	var dmg: int = g.damage_preview(c, es)
	check(g.cmd_attack(c.id, es.id)["ok"], "attack in range works")
	check(es.hp == hp0 - dmg, "damage applied once")
	check(g.can_attack(c) and c.ap == 1, "Andre 2026-12-11: a unit may attack twice with its 2 actions")
	es.hp = 99
	check(g.cmd_attack(c.id, es.id)["ok"] and not g.can_attack(c), "second attack uses the last action; no third")
	var tiny := UnitState.new()
	tiny.armor = 99
	check(g.damage_preview(c, tiny) == 1, "minimum damage 1")


func test_death_clears_occupancy_and_commander_loss_not_defeat() -> void:
	var g := fresh()
	var kc = first(g, 1, "commander")
	var tc = first(g, 0, "commander")
	kc.cell = ax(5, 3)
	tc.cell = ax(4, 3)
	kc.hp = 1
	g.players[1].slot("kaiju_alpha")["rekindled"] = 1   # Ashwing's one rebirth already used
	check(g.cmd_attack(tc.id, kc.id)["ok"], "attack ok")
	check(g.unit_at(ax(5, 3)) == null, "dead unit leaves tile")
	check(g.players[1].slot("kaiju_alpha")["state"] == "destroyed", "commander slot destroyed")
	check(not g.is_over(), "Kaiju not defeated: reserve + Earth node still available")
	g.players[1].resource = 0
	g.cmd_end_turn()
	check(not g.is_over(), "still alive with reserve")


func test_defeat_without_commanders() -> void:
	var g := fresh()
	var kp = g.players[1]
	for s in kp.reserve:
		if s["state"] == "reserved":
			s["state"] = "destroyed"
	var kc = first(g, 1, "commander")
	var tc = first(g, 0, "commander")
	kc.cell = ax(5, 3)
	tc.cell = ax(4, 3)
	kc.hp = 1
	kp.slot(kc.reserve_slot_id)["rekindled"] = 1
	g.cmd_attack(tc.id, kc.id)
	check(g.is_over() and g.winner == 0, "side with no commander and no reserve loses")
	check(not g.cmd_end_turn()["ok"], "no commands after game over")


func test_hq_capture_wins() -> void:
	var g := fresh()
	var hq = g.hq_of(1)
	var scout = first(g, 0, "scout")
	scout.cell = hq.cell + Vector2i(-1, 0)
	if g.unit_at(scout.cell) != null and g.unit_at(scout.cell) != scout:
		g.unit_at(scout.cell).cell = ax(11, 7)
	check(g.cmd_move(scout.id, hq.cell)["ok"], "scout steps on enemy HQ")
	check(not g.is_over(), "not instant")
	g.cmd_end_turn()
	check(not g.is_over(), "survives enemy turn")
	g.cmd_end_turn()
	check(g.is_over() and g.winner == 0, "HQ held -> TERA wins")


func test_restart_resets() -> void:
	var g := fresh()
	var base: String = g.snapshot()
	g.players[0].resource = 99
	g.cmd_end_turn()
	g.cmd_end_turn()
	var r: Dictionary = g.new_match(Rules.load_default())
	check(r["ok"], "restart ok")
	check(g.snapshot() == base, "restart restores the exact starting state")


func test_ai_plays_legally() -> void:
	var g := fresh([1])
	var ai := SimpleAI.new()
	for i in 60:
		if g.is_over():
			break
		if g.players[g.active].is_ai:
			ai.take_turn(g)
		else:
			ai.take_turn(g)   # let the AI drive both sides for a soak test
		for p in g.players:
			check(p.resource >= 0, "no negative balance")
			var cap: int = g.rules.get_int(["deployment", "support_cap"])
			check(cap <= 0 or g.support_count(p.index) <= cap, "cap respected when one is set")
		var cells: Dictionary = {}
		for u in g.units.values():
			var key: String = "%s/%s" % [str(u.cell), u.layer]
			check(not cells.has(key), "no two units share a tile layer")
			cells[key] = true
			check(g.rules.can_enter(u.domain, g.terrain_at(u.cell)), "units only on legal terrain for their domain")
	check(g.turn > 4, "AI soak ran several turns")


func test_canon_flags() -> void:
	var r: Rules = Rules.load_default()
	check(r.get_bool(["evolution", "tera_evolves"], true) == false, "TERA never evolves")
	check(r.get_int(["evolution", "natural_kaiju_stages"]) == 3, "Kaiju have 3 natural stages")
	check(r.get_bool(["economy", "generic_hq_recruitment"], true) == false, "no generic HQ recruitment")


# ------------------------------------------------------------------ Milestone B1: layers and research

func own(g: GameEngine, nid: String, pi: int = 0) -> Variant:
	var n = g.node_by_id(nid)
	n.owner = pi
	return n


func test_terrain_costs() -> void:
	var r: Rules = Rules.load_default()
	check(r.move_cost("land", "plains") == 1, "open ground costs 1")
	check(r.move_cost("land", "forest") == 2 and r.move_cost("land", "hills") == 2 and r.move_cost("land", "rubble") == 2, "forest/hills/rubble cost 2")
	check(r.move_cost("land", "mountain") == 0 and r.move_cost("land", "building") == 2, "mountains block ground units; intact city blocks cost 2 (Andre 2026-12-11: units can stand on them)")
	check(r.move_cost("land", "shallow") == 0 and r.move_cost("land", "ocean") == 0, "ground units cannot enter water")
	check(r.move_cost("air", "mountain") == 1 and r.move_cost("air", "ocean") == 1 and r.move_cost("air", "forest") == 1, "flight costs 1 everywhere")
	check(r.move_cost("aquatic", "shallow") == 1 and r.move_cost("aquatic", "ocean") == 1 and r.move_cost("aquatic", "plains") == 0, "aquatic: water only")
	check(r.move_cost("amphibious", "shallow") == 1 and r.move_cost("amphibious", "ocean") == 0 and r.move_cost("amphibious", "ocean", true) == 1, "amphibious: shallow yes, deep only when able")
	var g := fresh()
	var c = first(g, 0, "commander")
	c.cell = ax(4, 3)   # earth_west node, forest at (3,3)
	var reach: Dictionary = g.reachable(c)
	check(reach.has(ax(3, 3)) and int(reach[ax(3, 3)]) == 2, "entering forest spends 2 of the commander's 2 movement")


func test_pass_through_and_no_opposing_stack() -> void:
	var g := fresh()
	var c = first(g, 0, "commander")
	var s0 = first(g, 0, "scout")
	var ks = first(g, 1, "scout")
	c.cell = ax(4, 4)
	s0.cell = ax(5, 4)
	ks.cell = ax(3, 4)
	check(g._can_pass(c, s0.cell), "a friendly unit can be passed through")
	check(not g._can_end(c, s0.cell), "but not ended on")
	check(not g._can_pass(c, ks.cell), "an enemy ground unit blocks")
	check(not g.reachable(c).has(s0.cell) and not g.reachable(c).has(ks.cell), "occupied hexes are not destinations")
	var kw = own(g, "wind_southeast", 1)
	g.active = 1
	g.players[1].resource = 20
	check(g.cmd_recruit(kw.id, "kaiju_wind_1")["ok"], "Skyscout recruited")
	var sky = g.unit_at(kw.cell, "air")
	g.active = 0
	sky.cell = ax(6, 4)
	check(not g._can_end(c, sky.cell), "a ground unit cannot end under an enemy flyer")
	check(g._can_pass(c, sky.cell), "an enemy flyer overhead does not block ground passage")
	g.active = 1
	sky.ap = 1
	check(g._can_pass(sky, ks.cell) and g._can_pass(sky, c.cell), "flyers cross over anything")
	check(not g.reachable(sky).has(c.cell), "a flyer cannot end above an enemy ground unit")


func test_wind_air_production() -> void:
	var g := fresh()
	var wind = own(g, "wind_southwest")
	var p = g.players[0]
	p.resource = 20
	var scout = first(g, 0, "scout")
	scout.cell = wind.cell   # a friendly ground unit does not block the air slot
	var r: Dictionary = g.cmd_recruit(wind.id, "tera_wind_1")
	check(r["ok"], "A-7 Kestrel produced at owned Wind node: " + str(r["error"]))
	check(p.resource == 16, "Kestrel costs 4 EP")
	var k = g.unit_at(wind.cell, "air")
	check(k != null and k.display_name == "A-7 Kestrel" and k.layer == "air", "Kestrel is in the air slot on the node")
	check(g.unit_at(wind.cell) == scout and g.units_at(wind.cell).size() == 2, "air and ground slot share the hex")
	check(k.ap == 0, "new recruit waits until next own turn")
	check(k.reactions == 1, "new recruit starts with one reaction")
	check(g.recruit_error(g.node_by_id("earth_tera_start").id, "tera_wind_1") != "", "Earth node cannot build a Kestrel")
	cycle_to(g, 0)
	check(k.ap == 2 and k.max_moves == 2, "Kestrel has 2 actions and may move twice")
	var d1: Vector2i = g.reachable(k).keys()[0]
	check(g.cmd_move(k.id, d1)["ok"], "first move")
	var d2: Vector2i = g.reachable(k).keys()[0]
	check(g.cmd_move(k.id, d2)["ok"], "second move with the second action")
	check(not g.can_move(k) and not g.can_attack(k), "no actions left")
	# Blocked air slot: nothing is charged.
	var g2 := fresh()
	var w2 = own(g2, "wind_southwest")
	g2.players[0].resource = 20
	check(g2.cmd_recruit(w2.id, "tera_wind_1")["ok"], "first Kestrel")
	cycle_to(g2, 0)
	var snap: String = g2.snapshot()
	var err: String = g2.recruit_error(w2.id, "tera_wind_1")
	check(err.begins_with("No valid deployment space"), "occupied air slot reports no valid deployment space: " + err)
	check(not g2.cmd_recruit(w2.id, "tera_wind_1")["ok"] and g2.snapshot() == snap, "no charge and no change when blocked")


func test_water_dock_production_and_movement() -> void:
	var g := fresh()
	var w = own(g, "water_northwest")
	var p = g.players[0]
	p.resource = 20
	check(w.has_dock() and g.rules.is_water(g.terrain_at(w.dock)), "Water node has a water dock hex")
	check(not g.rules.is_water(g.terrain_at(w.cell)), "Water node itself is on land")
	var r: Dictionary = g.cmd_recruit(w.id, "tera_water_1")
	check(r["ok"], "P-4 Breakwater produced: " + str(r["error"]))
	var b = g.unit_at(w.dock)
	check(b != null and b.display_name == "P-4 Breakwater", "boat launched exactly at the dock hex")
	check(g.unit_at(w.cell) == null, "nothing placed on the land node")
	cycle_to(g, 0)
	for c in g.reachable(b).keys():
		check(g.rules.is_water(g.terrain_at(c)), "boat only moves on water")
	var snap: String = g.snapshot()
	check(not g.cmd_recruit(w.id, "tera_water_1")["ok"], "dock occupied: rejected")
	check(g.snapshot() == snap, "dock occupied: nothing charged")
	check(g.recruit_error(g.node_by_id("fire_north").id, "tera_water_1") != "", "no boats from a Fire node")


func test_dock_is_not_a_capture_location() -> void:
	var g := fresh()
	var kw = own(g, "water_northeast", 1)
	var tw = g.node_by_id("water_northwest")
	g.active = 1
	g.players[1].resource = 20
	check(g.cmd_recruit(kw.id, "kaiju_water_1")["ok"], "Shoalfin produced")
	var sf = g.unit_at(kw.dock)
	check(sf != null and sf.domain == "aquatic", "Shoalfin at the dock")
	sf.cell = tw.dock + Vector2i(1, 0)
	sf.ap = 1
	check(g.rules.is_water(g.terrain_at(sf.cell)), "fixture: next to the TERA-side dock at sea")
	check(g.cmd_move(sf.id, tw.dock)["ok"], "Shoalfin moves onto the neutral Water node's dock")
	check(tw.pending_player == -1, "a boat on the dock does not capture the land node")
	g.cmd_end_turn()
	g.cmd_end_turn()
	check(tw.owner == -1, "node still neutral")
	# An objective placed on water can be captured by an aquatic unit.
	var sea := NodeState.new()
	sea.id = "test_sea_objective"
	sea.element = "water"
	sea.cell = ax(5, 0)
	g.nodes.append(sea)
	check(g.capture_node_for(sf, ax(5, 0)) == sea, "aquatic unit can capture an objective on water")


func test_skyscout_land_capture_and_takeoff() -> void:
	var g := fresh()
	var kw = own(g, "wind_southeast", 1)
	g.active = 1
	g.players[1].resource = 20
	g.cmd_recruit(kw.id, "kaiju_wind_1")
	var sky = g.unit_at(kw.cell, "air")
	var target = g.node_by_id("fire_south")
	sky.cell = target.cell
	sky.ap = 1
	check(target.pending_player == -1, "airborne Skyscout does not capture")
	check(g.land_error(sky.id) == "", "Skyscout may land on the node")
	check(g.cmd_land(sky.id)["ok"], "landing costs its action")
	check(sky.layer == "surface" and sky.move == 2, "landed Skyscout uses its 2-move ground profile")
	check(target.pending_player == 1 and target.pending_unit == sky.id, "landing on a node starts the capture")
	check(g.land_error(sky.id) != "", "cannot land twice")
	g.cmd_end_turn()
	# Damage does not interrupt the capture.
	sky.hp -= 1
	g.cmd_end_turn()
	check(target.owner == 1, "landed Skyscout captured the node even after taking damage")
	# Takeoff resets a capture in progress.
	var other = g.node_by_id("earth_east")
	sky.cell = other.cell
	g._begin_capture(sky)
	check(other.pending_unit == sky.id, "new capture begun")
	sky.ap = 1
	check(g.cmd_takeoff(sky.id)["ok"], "takeoff")
	check(other.pending_player == -1, "taking off cancels the capture")
	check(sky.layer == "air" and sky.move == 4, "back to flying profile")


func test_layer_targeting() -> void:
	var g := fresh()
	var tc = first(g, 0, "commander")
	var ts = first(g, 0, "scout")
	var kw = own(g, "wind_southeast", 1)
	g.active = 1
	g.players[1].resource = 20
	check(g.cmd_recruit(kw.id, "kaiju_wind_1")["ok"], "Skyscout produced")
	var sky = g.unit_at(kw.cell, "air")
	g.active = 0
	sky.cell = ax(4, 4)
	tc.cell = ax(3, 4)
	ts.cell = ax(5, 4)
	ts.ap = 2
	check(g.target_error(ts, sky) != "", "scout cannot hit flying units")
	check(g.target_error(tc, sky) == "", "TERA mech has anti-air permission")
	var snap: String = g.snapshot()
	check(not g.cmd_attack(ts.id, sky.id)["ok"], "scout attack on flyer rejected")
	check(g.snapshot() == snap, "rejected layer attack changes nothing")
	check(g.target_error(sky, ts) != "", "Skyscout talons cannot hit surface units")
	check("air" in g.rules.support_stats("tera_wind_1")["targets"] and "surface" in g.rules.support_stats("tera_wind_1")["targets"], "Kestrel hits air and surface")
	check(not ("air" in g.rules.support_stats("tera_fire_1")["targets"]), "assault tank cannot hit air")
	# Minimum range for siege guns.
	g.players[0].research.assign(["tera_fire_basic", "tera_fire_advanced"])
	var f = own(g, "fire_north")
	g.players[0].resource = 20
	check(g.cmd_recruit(f.id, "tera_fire_2")["ok"], "Heavy Artillery built")
	var art = g.unit_at(f.cell)
	art.ap = 2
	var ks = first(g, 1, "scout")
	ks.cell = art.cell + Vector2i(1, 0)
	check(g.target_error(art, ks).begins_with("Target is too close"), "artillery cannot fire at an adjacent unit")


func test_line_of_sight() -> void:
	var g := fresh()
	var tc = first(g, 0, "commander")
	var ks = first(g, 1, "scout")
	# The 6-hex massif covers offset (4,6) and (5,6). A line from (3,6) to (6,6) crosses it.
	check(g.terrain_at(ax(4, 6)) == "mountain" and g.terrain_at(ax(5, 6)) == "mountain", "fixture: mountain")
	tc.cell = ax(3, 6)
	ks.cell = ax(6, 6)
	tc.ap = 2
	tc.attack_range = 3
	check(not g.has_line_of_sight(tc.cell, ks.cell), "mountain blocks the line")
	check(g.target_error(tc, ks).begins_with("No line of sight"), "direct fire blocked by the mountain")
	ks.cell = ax(2, 6)
	check(Hex.distance(tc.cell, ks.cell) == 1 and g.has_line_of_sight(tc.cell, ks.cell), "adjacent hexes always see each other")
	check(Hex.line(ax(0, 0), ax(0, 0)).size() == 1, "line to self")
	check(Hex.line(ax(1, 1), ax(4, 1)).size() == 4, "line length = distance + 1")
	var art := UnitState.new()
	art.indirect = true
	art.owner = 0
	art.cell = ax(3, 6)
	art.attack_range = 3
	art.targets.assign(["surface"])
	ks.cell = ax(6, 6)
	check(g.target_error(art, ks) == "", "indirect fire ignores the mountain")


func test_retaliation() -> void:
	var g := fresh()
	var tc = first(g, 0, "commander")
	var ks = first(g, 1, "scout")
	tc.cell = ax(4, 4)
	ks.cell = ax(5, 4)
	var hp_c: int = tc.hp
	var back: int = g.damage_preview(ks, tc)
	check(g.cmd_attack(tc.id, ks.id)["ok"], "attack")
	check(ks.hp > 0, "scout survives")
	check(tc.hp == hp_c - back, "surviving scout retaliates once with normal damage")
	check(ks.reactions == 0, "reaction spent")
	var ts = first(g, 0, "scout")
	ts.cell = ax(5, 5) if g.unit_at(ax(5, 5)) == null else ax(4, 5)
	ts.ap = 2
	var hp_s: int = ts.hp
	if Hex.distance(ts.cell, ks.cell) == 1:
		g.cmd_attack(ts.id, ks.id)
		check(ts.hp == hp_s or ks.hp <= 0, "no second retaliation in the same round")
	g.cmd_end_turn()
	check(ks.reactions == 1, "reaction refreshed at its own turn")
	# Siege units never retaliate.
	var art := UnitState.new()
	art.retaliates = false
	art.reactions = 1
	check(not g.can_retaliate(art, tc), "siege profile does not retaliate")


func test_submerged_switch() -> void:
	var g := fresh()
	g.rules.proto["layers"]["submerged_enabled"] = false
	for e in g.rules.catalog_for("water", "tera"):
		check(str(e["layer"]) != "submerged", "switched off: no submerged unit in the TERA Water roster")
	g.rules.proto["layers"]["submerged_enabled"] = true
	var kw = own(g, "water_northeast", 1)
	g.active = 1
	g.players[1].resource = 20
	check(g.cmd_recruit(kw.id, "kaiju_water_sub")["ok"], "Sea Serpent available when enabled")
	var serpent = g.unit_at(kw.dock, "submerged")
	check(serpent != null, "it is submerged at the dock")
	check(not g.is_visible_to(serpent, 0), "and hidden from TERA")
	var leaked: bool = false
	for line in g.log_for(0):
		if "Sea Serpent" in line:
			leaked = true
	check(not leaked, "TERA's log does not name it")


func test_air_does_not_capture_or_contest() -> void:
	var g := fresh()
	var kw = own(g, "wind_southeast", 1)
	g.active = 1
	g.players[1].resource = 20
	g.cmd_recruit(kw.id, "kaiju_wind_1")
	var flier = g.unit_at(kw.cell, "air")
	var home = g.node_by_id("earth_tera_start")
	flier.cell = home.cell + Vector2i(1, 0)
	flier.ap = 2
	check(g.cmd_move(flier.id, home.cell)["ok"], "flier moves over TERA node")
	check(home.pending_player == -1, "flier does not start a capture")
	g.active = 0
	check(not g.is_contested(home), "flier overhead does not contest the node")
	check(g.income_for(0) > 0, "node still pays")


func test_research_basic_and_advanced() -> void:
	var g := fresh()
	var p = g.players[0]
	p.resource = 3
	var snap: String = g.snapshot()
	check(not g.cmd_research("tera_earth_basic")["ok"], "cannot afford research")
	check(g.snapshot() == snap, "failed research changes nothing")
	p.resource = 30
	snap = g.snapshot()
	check(not g.cmd_research("tera_earth_advanced")["ok"], "advanced needs basic first")
	check(not g.cmd_research("kaiju_earth_basic")["ok"], "cannot research the other faction's tree")
	check(not g.cmd_research("nope")["ok"], "unknown research rejected")
	check(g.snapshot() == snap, "rejections atomic")
	var inc0: int = g.income_for(0)
	check(g.cmd_research("tera_earth_basic")["ok"], "basic research works")
	check(p.resource == 26, "basic research costs 4")
	check(g.income_for(0) == inc0 + 1, "basic Earth research adds +1 per Earth node")
	check(not g.cmd_research("tera_earth_basic")["ok"], "cannot research twice")
	var home = g.node_by_id("earth_tera_start")
	check(g.recruit_error(home.id, "tera_earth_2") != "", "Tunnel Vehicle still locked")
	check(g.cmd_research("tera_earth_advanced")["ok"], "advanced research works")
	check(g.recruit_error(home.id, "tera_earth_2") == "", "Tunnel Vehicle unlocked")
	check(g.cmd_recruit(home.id, "tera_earth_2")["ok"], "Tunnel Vehicle built at Earth node")
	# Losing the node does not remove research.
	home.owner = 1
	check("tera_earth_advanced" in p.research, "research kept after losing the node")
	check(g.recruit_error(home.id, "tera_earth_2") != "", "but production there is gone")


func test_twin_shores_scenario() -> void:
	var g := GameEngine.new()
	var r: Dictionary = g.new_match(Rules.load_scenario_id("twin_shores"))
	check(r["ok"], "Twin Shores loads: " + str(r.get("error", "")))
	check(g.width == 12 and g.height == 8, "12x8")
	for col in 12:
		check(g.terrain_at(ax(col, 3)) == "shallow", "row 3 is shallow water")
		check(g.terrain_at(ax(col, 4)) == "ocean", "row 4 is deep water")
	check(g.terrain_at(ax(6, 0)) == "building" and g.terrain_at(ax(6, 1)) == "rubble" and g.terrain_at(ax(7, 2)) == "hills" and g.terrain_at(ax(4, 1)) == "forest", "test terrain placed")
	check(g.hq_of(1).cell == ax(0, 1) and g.hq_of(0).cell == ax(11, 1), "Kaiju HQ west, military HQ east")
	check(g.node_by_id("water_kaiju").dock == ax(2, 3) and g.node_by_id("water_neutral").dock == ax(5, 4), "docks as specified")
	check(g.node_by_id("wind_kaiju").owner == 1 and g.node_by_id("water_tera").owner == 0, "each side owns its Wind and Water node")
	g.players[0].resource = 20
	check(g.cmd_recruit("wind_tera", "tera_wind_1")["ok"], "TERA builds a Kestrel on Twin Shores")
	check(g.cmd_recruit("water_tera", "tera_water_1")["ok"], "TERA launches a Breakwater on Twin Shores")
	# A land route along the north bank reaches the enemy HQ without swimming.
	var c = first(g, 0, "commander")
	var seen: Dictionary = {c.cell: true}
	var frontier: Array = [c.cell]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		for nb in Hex.neighbors(cur):
			if g.in_bounds(nb) and not seen.has(nb) and g.rules.can_enter("land", g.terrain_at(nb)):
				seen[nb] = true
				frontier.append(nb)
	check(seen.has(g.hq_of(1).cell), "land route to the Kaiju HQ")


# ------------------------------------------------------------------ B1 regressions and B2 upgrades

## Same standard map, but the factions swap seats: Kaiju is player 0 (moves first), TERA player 1.
func fresh_swapped() -> GameEngine:
	var r: Rules = Rules.load_default()
	var ps: Array = r.scenario["players"]
	var f0: String = str(ps[0]["faction"])
	ps[0]["faction"] = ps[1]["faction"]
	ps[1]["faction"] = f0
	var g := GameEngine.new()
	var res: Dictionary = g.new_match(r)
	check(res["ok"], "swapped match loads: " + str(res.get("error", "")))
	return g


func _place(g: GameEngine, u: UnitState, cell: Vector2i) -> void:
	# Test fixture: move a unit straight to a vacant cell (no rules involved).
	check(g.unit_at(cell, u.layer) == null or g.unit_at(cell, u.layer) == u, "fixture cell %s is free" % str(cell))
	u.cell = cell


func _retaliation_round(g: GameEngine, att_pi: int) -> void:
	var def_pi: int = 1 - att_pi
	if g.active != att_pi:
		cycle_to(g, att_pi)
	var a = first(g, att_pi, "commander")
	var d = first(g, def_pi, "scout")
	_place(g, a, ax(4, 4))
	_place(g, d, ax(5, 4))
	d.hp = 99
	d.max_hp = 99
	check(d.reactions == 1, "defender starts with its reaction")
	var hp_a: int = a.hp
	check(g.cmd_attack(a.id, d.id)["ok"], "attack")
	check(a.hp < hp_a and d.reactions == 0, "defender retaliated once")
	var s2 = first(g, att_pi, "scout")
	_place(g, s2, ax(5, 5) if g.unit_at(ax(5, 5)) == null else ax(4, 5))
	s2.ap = 2
	s2.attacks_made = 0
	var hp_s: int = s2.hp
	if Hex.distance(s2.cell, d.cell) == 1:
		check(g.cmd_attack(s2.id, d.id)["ok"], "second attacker")
		check(s2.hp == hp_s, "no second retaliation before the defender's own turn")
	# Defender's own turn starts: reaction refreshes exactly once.
	g.cmd_end_turn()
	check(g.active == def_pi, "defender's turn")
	check(d.reactions == 1, "reaction refreshed at the start of the defender's own turn")
	# A defender recruited during its own turn can retaliate on the enemy's next turn.
	g.players[def_pi].resource = 50
	var wind_id: String = "wind_southwest"
	var wn = g.node_by_id(wind_id)
	wn.owner = def_pi
	var fac: String = g.players[def_pi].faction
	var uid_air: String = fac + "_wind_1"
	if g.recruit_error(wind_id, uid_air) == "":
		g.cmd_recruit(wind_id, uid_air)
		var newest = g.get_unit(g.next_unit_id - 1)
		check(newest.reactions == 1, "newly recruited defender has its reaction for the enemy's turn")
	g.cmd_end_turn()
	check(g.active == att_pi, "attacker's next turn")
	check(d.reactions == 1, "the attacker's turn start does not touch the defender's reaction")


func test_retaliation_refresh_both_orders() -> void:
	_retaliation_round(fresh(), 0)          # TERA attacks first
	_retaliation_round(fresh(), 1)          # Kaiju attacks, TERA defends
	_retaliation_round(fresh_swapped(), 0)  # Kaiju seated first
	_retaliation_round(fresh_swapped(), 1)


## Twin Shores uses the project-wide odd-r offset convention ([col,row], odd rows shifted right).
## Andre (2026-12-11): mountains are one giant multi-hex massif, never a lone one-hex peak.
func test_set_pieces_match_terrain() -> void:
	var g := fresh()
	var covered: Dictionary = {}
	for sp in g.rules.scenario.get("map", {}).get("set_pieces", []):
		check(ResourceLoader.exists("res://" + str(sp["asset"])), "set piece art exists: " + str(sp["id"]))
		for v in sp["cells"]:
			var a: Vector2i = Hex.offset_to_axial(int(v[0]), int(v[1]))
			check(g.in_bounds(a) and g.terrain_at(a) == str(sp["terrain"]), "set piece %s covers only %s hexes" % [sp["id"], sp["terrain"]])
			covered[a] = true
	for c in g.terrain.keys():
		if g.terrain_at(c) == "mountain":
			check(covered.has(c), "every mountain hex belongs to a multi-hex massif")
	for n in g.nodes:
		check(g.terrain_at(n.cell) != "mountain", "no node sits on the mountain")


func fresh_city() -> GameEngine:
	var g := GameEngine.new()
	var r: Dictionary = g.new_match(Rules.load_scenario_id("city_siege"), [])
	check(r["ok"], "city map loads: " + str(r.get("error", "")))
	return g


## Andre (2026-12-11): a city center is captured like a node, counts as a Crown and pays income.
func test_city_capture_crown_income() -> void:
	var g := fresh_city()
	var city = g.node_by_id("city_center")
	check(city != null and city.element == "city" and city.owner == -1, "city center exists, neutral")
	var blocks: int = 0
	var district: int = 0
	for c in g.terrain.keys():
		if Hex.distance(c, city.cell) <= 3:
			district += 1
			if g.terrain_at(c) == "building":
				blocks += 1
	check(district == 37 and blocks >= 8, "city district is a 37-hex hex with intact blocks")
	check(g.recruit_error("city_center", "tera_earth_1") != "", "a city produces no units")
	var tc = first(g, 0, "commander")
	var before: int = g.income_for(0)
	city.owner = 0
	check(g.income_for(0) == before + g.rules.get_int(["economy", "city_income"], 4), "an owned city pays city income")
	check(g.rules.get_value(["scenarios"], []).any(func(x) -> bool: return str(x["id"]) == "city_siege"), "City Siege is listed")
	var gs := fresh()
	check(gs.node_by_id("city_center") == null, "standard map has no city")
	tc.cell = tc.cell


## Kaiju commanders devour an adjacent intact block once: +Biomass, block becomes devoured ground.
func test_devour_city_block() -> void:
	var g := fresh_city()
	var kc = first(g, 1, "commander")
	var ks = first(g, 1, "scout")
	var tc = first(g, 0, "commander")
	var block: Vector2i = Vector2i(-99, -99)
	for c in g.terrain.keys():
		if g.terrain_at(c) == "building":
			block = c
			break
	var stand: Vector2i = block
	for d in Hex.DIRECTIONS:
		var nb: Vector2i = block + d
		if g.in_bounds(nb) and g.terrain_at(nb) == "urban" and g.unit_at(nb) == null:
			stand = nb
			break
	check(stand != block, "fixture: street next to a block")
	g.cmd_end_turn()   # Kaiju's turn
	kc.cell = stand
	kc.ap = 2
	ks.cell = stand + Vector2i(40, 40)
	var snap: String = g.snapshot()
	tc.ap = 2
	check(g.devour_error(ks, block) != "", "a scout cannot devour")
	check(not g.cmd_devour(ks.id, block)["ok"] and g.snapshot() == snap, "failed devour changes nothing")
	var far: Vector2i = Vector2i(-99, -99)
	for c in g.terrain.keys():
		if g.terrain_at(c) == "building" and Hex.distance(c, stand) > 1:
			far = c
	check(not g.cmd_devour(kc.id, far)["ok"] and g.snapshot() == snap, "a far block cannot be devoured")
	var res: int = g.players[1].resource
	var r: Dictionary = g.cmd_devour(kc.id, block)
	check(r["ok"], "Kaiju commander devours the block: " + str(r.get("error", "")))
	check(g.terrain_at(block) == "devoured" and g.players[1].resource == res + g.rules.get_int(["economy", "devour_district_income"], 5) and kc.ap == 1, "block becomes devoured ground, Biomass gained, one action spent")
	check(not g.cmd_devour(kc.id, block)["ok"], "a block can only be devoured once")
	check(g.rules.terrain_def("devoured").get("ground_cost", 0) == 2 and not g.rules.blocks_los("devoured"), "devoured ground is passable and open")
	g.cmd_end_turn()
	check(g.devour_error(tc, block) != "", "TERA cannot devour")


func test_city_ai_soak() -> void:
	var g := GameEngine.new()
	g.new_match(Rules.load_scenario_id("city_siege"), [0, 1])
	var ai := SimpleAI.new()
	var devoured: int = 0
	for i in 120:
		if g.is_over():
			break
		ai.take_turn(g)
		for p in g.players:
			check(p.resource >= 0, "no negative balance on the city map")
		for u in g.units.values():
			check(g.rules.can_enter(u.domain, g.terrain_at(u.cell)), "units only on legal terrain (city map)")
	for c in g.terrain.keys():
		if g.terrain_at(c) == "devoured":
			devoured += 1
	print("    city soak: turn %d, over %s, devoured %d blocks, city owner %d" % [g.turn, str(g.is_over()), devoured, g.node_by_id("city_center").owner])
	check(g.turn > 4, "AI soak ran on the city map")


## Andre (2026-12-11): Basic Droids are common TERA grunts, built at every node except Water.
func test_basic_droids() -> void:
	var r: Rules = Rules.load_default()
	for el in ["earth", "fire", "wind", "energy", "void"]:
		var ids: Array = r.catalog_for(el, "tera").map(func(e) -> String: return str(e["id"]))
		check("tera_droid_a" in ids and "tera_droid_b" in ids and "tera_droid_c" in ids, "droids buildable at %s nodes" % el)
	var wids: Array = r.catalog_for("water", "tera").map(func(e) -> String: return str(e["id"]))
	check(not ("tera_droid_a" in wids), "no droids at Water nodes")
	check("tera_earth_1" in r.catalog_for("earth", "tera").map(func(e) -> String: return str(e["id"])), "Armored Walker stays")
	check(not ("tera_droid_a" in r.catalog_for("earth", "kaiju").map(func(e) -> String: return str(e["id"]))), "droids are TERA only")
	var g := fresh()
	var n = g.node_by_id("earth_tera_start")
	var res: int = g.players[0].resource
	var rr: Dictionary = g.cmd_recruit(n.id, "tera_droid_a")
	check(rr["ok"], "recruit a Scout Droid: " + str(rr.get("error", "")))
	var d = g.unit_at(n.cell)
	check(d != null and d.def_id == "tera_droid_a" and d.hp == 10 and d.move == 4 and g.players[0].resource == res - 3, "Scout Droid stats and cost")
	var st: Dictionary = r.support_stats("tera_droid_b")
	check(int(st["range"]) == 2 and int(r.support_stats("tera_droid_c")["armor"]) == 3, "Line Droid range 1-2, Bulwark armor 3")


func _kill_kaiju_scout(g: GameEngine) -> Dictionary:
	g.rules.proto["remains"]["commanders_only"] = false   # these remains tests use a scout's body
	var tc = first(g, 0, "commander")
	var ks = first(g, 1, "scout")
	ks.cell = tc.cell + Vector2i(1, 0)
	ks.hp = 1
	tc.ap = 2
	check(g.cmd_attack(tc.id, ks.id)["ok"], "kill the scout")
	return g.remains[0] if g.remains.size() > 0 else {}


## Andre (2026-12-11): bodies decay on the field and can only be used from the 3rd round.
func test_remains_decay_and_harvest() -> void:
	var g := fresh()
	# Creator 2026-12-15: by default only commanders leave remains.
	var tc0 = first(g, 0, "commander")
	var scout = first(g, 1, "scout")
	if scout == null:
		scout = first(g, 1, "support")
	if scout != null:
		g._remove_unit(scout)
		check(g.remains.is_empty(), "a destroyed non-commander leaves nothing")
	g = fresh()
	g.rules.proto["remains"]["commanders_only"] = false   # the decay rules below use a small body
	var tc = first(g, 0, "commander")
	var r: Dictionary = _kill_kaiju_scout(g)
	check(not r.is_empty() and r["kind"] == "carcass" and r["cell"] == tc.cell + Vector2i(1, 0), "a destroyed Kaiju leaves a carcass where it fell")
	check(g.remains_stage(r) == 0 and not g.remains_ripe(r), "fresh carcass is not ripe")
	var rid: int = int(r["id"])
	var snap: String = g.snapshot()
	check(not g.cmd_harvest(tc.id, rid)["ok"] and g.snapshot() == snap, "cannot harvest a fresh carcass; nothing changes")
	var stages: Array = []
	for i in 6:
		g.cmd_end_turn()
		stages.append(g.remains_stage(r))
	check(g.active == 0 and g.remains_ripe(r) and stages.back() == 2 and 1 in stages, "decays through stages and is ripe on TERA's 3rd turn after")
	check(not stages.slice(0, 5).has(2), "not ripe before the 3rd round")
	tc.ap = 2
	var res: int = g.players[0].resource
	var hr: Dictionary = g.cmd_harvest(tc.id, rid)
	check(hr["ok"] and g.players[0].resource == res + 3 and g.remains.is_empty() and tc.ap == 1, "TERA harvests a Kaiju carcass for EP (either side can)")
	check(not g.cmd_harvest(tc.id, rid)["ok"], "harvested once only")


func test_remains_feed_heals() -> void:
	var g := fresh()
	var r: Dictionary = _kill_kaiju_scout(g)
	var rid: int = int(r["id"])
	var tc = first(g, 0, "commander")
	for i in 5:
		g.cmd_end_turn()
	check(g.active == 1 and g.remains_ripe(r) == false, "Kaiju's turn, one round short")
	g.cmd_end_turn()
	g.cmd_end_turn()   # back to Kaiju, now ripe
	var kc = first(g, 1, "commander")
	kc.cell = r["cell"] + Vector2i(0, 1)
	if g.unit_at(kc.cell) != null and g.unit_at(kc.cell) != kc:
		kc.cell = r["cell"] + Vector2i(0, -1)
	kc.ap = 2
	check(g.feed_error(kc.id, rid) == "Already at full health.", "no feeding at full health")
	kc.hp = kc.max_hp - 10
	var fr: Dictionary = g.cmd_feed(kc.id, rid)
	check(fr["ok"] and kc.hp == kc.max_hp - 10 + 4 and g.remains.is_empty(), "Kaiju heals on a ripe carcass")
	# TERA cannot eat carcasses, only wreck scrap.
	var g2 := fresh()
	var r2: Dictionary = _kill_kaiju_scout(g2)
	for i in 6:
		g2.cmd_end_turn()
	var tc2 = first(g2, 0, "commander")
	tc2.hp -= 5
	tc2.ap = 2
	check(g2.feed_error(tc2.id, int(r2["id"])).begins_with("Kaiju heal"), "mechs do not eat carcasses")
	check(tc.hp > 0, "fixture alive")


func test_twin_shores_conventions() -> void:
	var g := GameEngine.new()
	check(g.new_match(Rules.load_scenario_id("twin_shores"))["ok"], "loads")
	for n in g.nodes:
		check(g.in_bounds(n.cell), "node %s in bounds" % n.id)
		check(g.rules.is_passable(g.terrain_at(n.cell)), "node %s on passable ground" % n.id)
		if n.has_dock():
			check(Hex.distance(n.cell, n.dock) == 1, "dock of %s neighbors its node" % n.id)
			check(g.rules.is_water(g.terrain_at(n.dock)), "dock of %s is water" % n.id)
	for u in g.units.values():
		check(g.in_bounds(u.cell) and g.rules.can_enter(u.domain, g.terrain_at(u.cell)), "%s starts on legal ground" % u.display_name)
	# All water is one connected body, so every dock can reach every other.
	var water: Array[Vector2i] = []
	for c in g.terrain.keys():
		if g.rules.is_water(g.terrain[c]):
			water.append(c)
	var seen: Dictionary = {water[0]: true}
	var fr: Array = [water[0]]
	while not fr.is_empty():
		var cur: Vector2i = fr.pop_front()
		for nb in Hex.neighbors(cur):
			if g.in_bounds(nb) and not seen.has(nb) and g.rules.is_water(g.terrain_at(nb)):
				seen[nb] = true
				fr.append(nb)
	check(seen.size() == water.size(), "water is connected")
	# Both HQs reach each other over land.
	for pi in 2:
		var start: Vector2i = g.hq_of(pi).cell
		var land: Dictionary = {start: true}
		var q: Array = [start]
		while not q.is_empty():
			var cur2: Vector2i = q.pop_front()
			for nb in Hex.neighbors(cur2):
				if g.in_bounds(nb) and not land.has(nb) and g.rules.can_enter("land", g.terrain_at(nb)):
					land[nb] = true
					q.append(nb)
		check(land.has(g.hq_of(1 - pi).cell), "land route from HQ %d to the other HQ" % pi)


func _tera_on_hq(g: GameEngine, pi: int) -> UnitState:
	var c = first(g, pi, "commander")
	_place(g, c, g.hq_of(pi).cell)
	c.ap = c.actions
	c.moves_made = 0
	c.attacks_made = 0
	return c


func test_tera_upgrade_rejections_atomic() -> void:
	var g := fresh()
	var p = g.players[0]
	var c = first(g, 0, "commander")
	p.resource = 100
	var snap: String = g.snapshot()
	check(g.upgrade_error(c.id).begins_with("Mechs are upgraded only in your own HQ"), "must be on own HQ")
	check(not g.cmd_upgrade(c.id)["ok"], "rejected off-HQ")
	_tera_on_hq(g, 0)
	snap = g.snapshot()
	check(g.upgrade_error(c.id).begins_with("Research Mk II Engineering"), "research gates the tier")
	check(not g.cmd_research("tera_engineering_mk3")["ok"], "Mk III research needs Mk II research")
	var sc = first(g, 0, "scout")
	check(g.upgrade_error(sc.id) == "Only commander mechs can be upgraded.", "scouts cannot be upgraded")
	check(g.upgrade_error(first(g, 1, "commander").id) == "That unit belongs to the other side.", "cannot upgrade enemy units")
	check(g.upgrade_error(9999) == "No such unit.", "unknown unit")
	check(g.snapshot() == snap, "all rejections changed nothing")
	check(g.cmd_research("tera_engineering_mk2")["ok"], "Mk II research")
	check(g.upgrade_error(c.id) == "", "upgrade allowed after research: " + g.upgrade_error(c.id))
	# Research alone did not upgrade anything.
	check(c.tier == 0 and c.status == "", "research does not auto-upgrade")
	var cost: int = g.upgrade_cost(1)
	p.resource = cost - 1
	snap = g.snapshot()
	check(g.upgrade_error(c.id).begins_with("Not enough"), "insufficient EP")
	check(not g.cmd_upgrade(c.id)["ok"] and g.snapshot() == snap, "insufficient EP changes nothing")
	c.ap = 0
	p.resource = cost
	check(g.upgrade_error(c.id) == "This mech has no actions left this turn.", "needs an action left")
	c.ap = c.actions
	# An enemy flyer over the hangar blocks the work.
	var ks = first(g, 1, "scout")
	var old_cell: Vector2i = ks.cell
	ks.cell = c.cell
	ks.layer = "air"
	check(g.upgrade_error(c.id) == "An enemy is in the hangar hex.", "enemy in the hangar hex")
	ks.cell = old_cell
	ks.layer = "surface"
	# Enemy-held HQ.
	g.hq_of(0).owner = 1
	check(g.upgrade_error(c.id) == "Your HQ is not under your control.", "lost HQ cannot upgrade")
	g.hq_of(0).owner = 0
	# Exact funds succeed and charge once.
	check(g.cmd_upgrade(c.id)["ok"], "upgrade with exact funds")
	check(p.resource == 0, "charged exactly once")
	check(g.upgrade_error(c.id) == "Already in the hangar being upgraded.", "no duplicate upgrade")
	snap = g.snapshot()
	check(not g.cmd_upgrade(c.id)["ok"] and g.snapshot() == snap, "duplicate rejected atomically")


func test_tera_upgrade_timer_and_stats() -> void:
	var g := fresh()
	var p = g.players[0]
	var c = _tera_on_hq(g, 0)
	p.resource = 100
	g.cmd_research("tera_engineering_mk2")
	g.cmd_research("tera_engineering_mk3")
	check(g.upgrade_error(c.id) == "", "ready")
	# Skipping a tier is impossible: the only offer is the next tier.
	check(g.upgrade_cost(c.tier + 1) == 10, "Mk II costs 10 EP")
	c.hp -= 6   # damaged before the upgrade
	var base_hp: int = c.hp
	var base_max: int = c.max_hp
	var base_atk: int = c.attack
	var base_arm: int = c.armor
	var res0: int = p.resource
	check(g.cmd_upgrade(c.id)["ok"], "start Mk II")
	check(p.resource == res0 - 10, "paid 10 EP")
	check(c.status == "upgrading" and c.ap == 0, "out of action at once")
	check(not g.cmd_move(c.id, Hex.neighbors(c.cell)[0])["ok"], "cannot move while upgrading")
	check(not g.can_attack(c), "cannot attack while upgrading")
	check(g.upgrade_turns_left(c) == 2, "two of its own turn starts until it is back (this one is spent)")
	# Enemy turn: the powered-down mech never retaliates.
	g.cmd_end_turn()
	var ks = first(g, 1, "scout")
	var nb: Vector2i = Vector2i(-99, -99)
	for x in Hex.neighbors(c.cell):
		if g.in_bounds(x) and g.unit_at(x) == null and g.rules.can_enter("land", g.terrain_at(x)):
			nb = x
			break
	_place(g, ks, nb)
	ks.ap = 2
	ks.attacks_made = 0
	var ks_hp: int = ks.hp
	var hp_before: int = c.hp
	check(g.cmd_attack(ks.id, c.id)["ok"], "enemy attacks the hangar")
	check(ks.hp == ks_hp, "no retaliation from the hangar")
	var dmg_taken: int = hp_before - c.hp
	check(c.status == "upgrading" and c.tier == 0, "an enemy turn does not advance or finish the upgrade")
	g.cmd_end_turn()
	check(g.active == 0, "back to TERA")
	check(c.status == "upgrading" and c.ap == 0 and c.tier == 0, "first own turn after: still in the hangar")
	check(g.upgrade_turns_left(c) == 1, "one turn left")
	check(not g.can_move(c), "still cannot act")
	cycle_to(g, 0)
	check(c.status == "" and c.tier == 1, "Mk II finished at the start of the next own turn")
	check(c.max_hp == base_max + 4 and c.hp == base_hp - dmg_taken + 4, "max HP and current HP both +4, no free repair")
	check(c.attack == base_atk + 1 and c.armor == base_arm + 1, "attack and armor +1")
	check(c.ap == c.actions and g.can_move(c), "acts normally on completion turn")
	cycle_to(g, 0)
	check(c.max_hp == base_max + 4 and c.attack == base_atk + 1, "bonus applied exactly once")
	# Mk III.
	c.cell = g.hq_of(0).cell
	check(g.upgrade_cost(2) == 16, "Mk III costs 16 EP")
	p.resource = 16
	check(g.cmd_upgrade(c.id)["ok"], "start Mk III")
	cycle_to(g, 0)
	cycle_to(g, 0)
	check(c.tier == 2 and c.max_hp == base_max + 8 and c.attack == base_atk + 2 and c.armor == base_arm + 2, "Mk III totals +8/+2/+2")
	check(g.upgrade_error(c.id).begins_with("Already at Mk III"), "no tier past Mk III")
	check(c.reserve_slot_id != "" and g.players[0].slot(c.reserve_slot_id)["state"] == "active", "same pilot/mech pairing kept")


func test_tera_upgrade_both_player_orders() -> void:
	var g := fresh_swapped()
	check(g.players[1].faction == "tera", "TERA seated second")
	cycle_to(g, 1)
	var c = _tera_on_hq(g, 1)
	g.players[1].resource = 50
	g.cmd_research("tera_engineering_mk2")
	check(g.cmd_upgrade(c.id)["ok"], "TERA (second seat) starts Mk II")
	g.cmd_end_turn()   # Kaiju turn
	check(c.status == "upgrading", "enemy turn does not finish it")
	g.cmd_end_turn()   # TERA turn
	check(c.status == "upgrading" and c.ap == 0, "still upgrading")
	g.cmd_end_turn()
	g.cmd_end_turn()
	check(c.status == "" and c.tier == 1 and c.ap == c.actions, "finished at its own turn start in the second seat too")
	# Kaiju never get mech engineering: on their HQ they evolve (Stage, Biomass, cocoon) instead.
	g.cmd_end_turn()
	var k = first(g, 0, "commander")
	k.cell = g.hq_of(0).cell
	g.players[0].resource = 50
	check(g.upgrade_error(k.id) == "", "Kaiju evolve on their HQ instead of upgrading: " + g.upgrade_error(k.id))
	check(g.tier_name(1) == "Stage II" and g.upgrade_cost(1) == 10, "Kaiju side reads Stage II for 10 Biomass, never Mk")


func test_upgrade_interrupted_by_destruction() -> void:
	var g := fresh()
	var p = g.players[0]
	var c = _tera_on_hq(g, 0)
	p.resource = 50
	g.cmd_research("tera_engineering_mk2")
	var res_before: int = p.resource
	check(g.cmd_upgrade(c.id)["ok"], "start")
	var cid: int = c.id
	var sid: String = c.reserve_slot_id
	g.cmd_end_turn()
	c.hp = 1
	var ks = first(g, 1, "commander")
	for x in Hex.neighbors(c.cell):
		if g.in_bounds(x) and g.unit_at(x) == null and g.rules.can_enter("land", g.terrain_at(x)):
			ks.cell = x
			break
	ks.ap = 2
	ks.attacks_made = 0
	check(g.cmd_attack(ks.id, cid)["ok"], "attack the hangar")
	check(g.get_unit(cid) == null, "destroyed in the hangar")
	check(p.slot(sid)["state"] == "destroyed", "reserve slot marked destroyed")
	for i in 3:
		if g.is_over():
			break
		cycle_to(g, 0)
		check(g.get_unit(cid) == null, "destroyed mech never comes back from the hangar")
	check(p.resource >= res_before - g.upgrade_cost(1), "no refund, no extra charge")


func test_upgrade_canon_and_ai() -> void:
	var g := fresh()
	g.rules.proto["remains"]["commanders_only"] = false
	check(not g.rules.get_bool(["evolution", "tera_evolves"], true), "TERA never evolves")
	for t in g.rules.techs_for("tera"):
		check(not str(t.get("name", "")).to_lower().contains("evol"), "no evolution wording on mech research")
	# The AI upgrades a mech parked at home when it has spare EP, and never breaks the rules.
	var c = _tera_on_hq(g, 0)
	g.players[0].resource = 40
	g.players[0].is_ai = true
	check(g.cmd_research("tera_engineering_mk2")["ok"], "research for the AI")
	SimpleAI.new().take_turn(g)
	check(c.status == "upgrading", "AI sends a mech that is home with spare EP into the hangar")
	var g2 := fresh([0, 1])
	for i in 120:
		if g2.is_over():
			break
		SimpleAI.new().take_turn(g2)
		for u in g2.units.values():
			check(u.tier <= 2 and (u.status == "" or u.kind == "commander"), "only commanders upgrade, tier in range")
			# Kaiju tiers are evolution stages (v0.10.0): only commanders, and the sprite follows the stage.
			check(g2.players[u.owner].faction == "tera" or u.tier == 0 or u.is_egg() or (u.is_commander() and u.asset == g2.rules.kaiju_asset(u.line, u.tier)), "Kaiju tiers are commander evolution stages only")
		for pl in g2.players:
			check(pl.resource >= 0, "no negative balance")


func test_wait_command() -> void:
	var g := fresh()
	var sc = first(g, 0, "scout")
	var ks = first(g, 1, "scout")
	var snap: String = g.snapshot()
	check(not g.cmd_wait(ks.id)["ok"] and g.snapshot() == snap, "cannot make the enemy wait")
	check(g.cmd_wait(sc.id)["ok"] and sc.ap == 0, "wait spends the remaining actions")
	snap = g.snapshot()
	check(not g.cmd_wait(sc.id)["ok"] and g.snapshot() == snap, "nothing left to wait")
	check(not g.can_move(sc) and not g.can_attack(sc), "a waiting unit cannot act")
	cycle_to(g, 0)
	check(sc.ap == sc.actions, "actions come back next turn")


func _city_blocks(g: GameEngine) -> Array:
	var out: Array = []
	for c in g.terrain.keys():
		if g.terrain_at(c) == "building":
			out.append(c)
	return out


## Andre (2026-12-11): TERA units standing on intact city blocks earn currency.
func test_city_garrison_income() -> void:
	var g := fresh_city()
	var tc = first(g, 0, "commander")
	var kc = first(g, 1, "commander")
	var base_t: int = g.income_for(0)
	var base_k: int = g.income_for(1)
	var blocks: Array = _city_blocks(g)
	tc.cell = blocks[0]
	kc.cell = blocks[1]
	check(g.income_for(0) == base_t + g.rules.get_int(["cities", "block_income"], 1), "TERA unit on an intact block earns block income")
	check(g.income_for(1) == base_k, "Kaiju earn nothing from standing on blocks")
	g.terrain[blocks[0]] = "devoured"
	check(g.income_for(0) == base_t, "a devoured block earns nothing")


func test_city_rebuild() -> void:
	var g := fresh_city()
	var tc = first(g, 0, "commander")
	var city = g.node_by_id("city_center")
	var blocks: Array = _city_blocks(g)
	var b: Vector2i = blocks[0]
	g.terrain[b] = "devoured"
	tc.cell = b + Hex.DIRECTIONS[0]
	tc.ap = 2
	g.players[0].resource = 20
	var snap: String = g.snapshot()
	check(not g.cmd_rebuild(tc.id, b)["ok"] and g.snapshot() == snap, "cannot rebuild without holding the city center")
	city.owner = 0
	snap = g.snapshot()
	check(not g.cmd_rebuild(tc.id, blocks[1])["ok"] and g.snapshot() == snap, "cannot rebuild an intact block")
	check(g.rebuild_targets(tc).has(b), "the devoured block next to the unit is a rebuild target")
	check(g.cmd_rebuild(tc.id, b)["ok"] and g.terrain_at(b) == "building" and g.players[0].resource == 20 and g.players[0].dp_spent == g.rules.get_int(["cities", "rebuild_cost_dp"], 1) and tc.ap == 1, "rebuild restores the block, costs DP (not EP) and one action")
	var p0 = g.players[0]
	p0.dp_spent = g.rules.get_int(["deployment", "cap_dp"], 6)
	g.terrain[b] = "devoured"
	tc.ap = 2
	check(g.dp_free(0) == 0 and g.rebuild_error(tc, b) != "", "no free DP, no rebuild")
	var reserved: String = ""
	for sl in p0.reserve:
		if sl["state"] == "reserved":
			reserved = str(sl["id"])
	var any_node: String = ""
	for n in g.nodes:
		if n.element == "earth" and g.unit_at(n.cell) == null:
			any_node = n.id
			n.owner = 0
	g.players[0].resource = 99
	check(reserved != "" and any_node != "" and "DP" in g.deploy_error(any_node, reserved), "spent DP blocks deploying reserve commanders")
	p0.dp_spent = 1
	g.cmd_end_turn()
	var kc = first(g, 1, "commander")
	g.terrain[blocks[2]] = "devoured"
	kc.cell = blocks[2] + Hex.DIRECTIONS[0]
	kc.ap = 2
	g.players[1].resource = 20
	check(g.rebuild_error(kc, blocks[2]) != "", "Kaiju cannot rebuild")


func test_city_upgrades() -> void:
	var g := fresh_city()
	var city = g.node_by_id("city_center")
	city.owner = 0
	g.players[0].resource = 50
	var snap: String = g.snapshot()
	check(not g.cmd_city_upgrade("city_center", "walls")["ok"] and g.snapshot() == snap, "walls need research first")
	check(g.cmd_research("tera_city_walls")["ok"], "research Urban Fortification")
	check(not g.cmd_city_upgrade("city_center", "turrets")["ok"], "turrets need their research and walls")
	var tc = first(g, 0, "commander")
	var kc = first(g, 1, "commander")
	var blocks: Array = _city_blocks(g)
	tc.cell = blocks[0]
	kc.cell = blocks[0] + Hex.DIRECTIONS[0]
	if g.terrain_at(kc.cell) == "building":
		g.terrain[kc.cell] = "urban"
	var before: int = g.damage_preview(kc, tc)
	check(g.cmd_city_upgrade("city_center", "walls")["ok"] and city.walls, "build City Walls")
	check(g.damage_preview(kc, tc) == maxi(1, before - g.rules.get_int(["cities", "walls_cover"], 2)), "walls give TERA units in the city extra cover")
	check(g.cmd_research("tera_city_turrets")["ok"] and g.cmd_city_upgrade("city_center", "turrets")["ok"] and city.turrets, "research and build Defense Turrets")
	var hp: int = kc.hp
	g.cmd_end_turn()
	g.cmd_end_turn()   # back to TERA: turrets fire
	check(kc.hp == hp - g.rules.get_int(["cities", "turret_damage"], 3), "turrets hit the Kaiju inside the city at the start of TERA's turn")
	g.cmd_end_turn()
	check(g.city_upgrade_error("city_center", "walls") != "", "Kaiju cannot fortify a city")


func test_city_hive() -> void:
	var g := fresh_city()
	var city = g.node_by_id("city_center")
	var tc = first(g, 0, "commander")
	var kc = first(g, 1, "commander")
	city.owner = 0
	var blocks: Array = _city_blocks(g)
	kc.cell = city.cell + Hex.DIRECTIONS[0]
	tc.cell = city.cell + Hex.DIRECTIONS[1]
	var before: int = g.damage_preview(kc, tc)
	var inc_before: int = g.income_for(0)
	for c in blocks:
		g.terrain[c] = "devoured"
	check(g.is_hive(city), "a city with every block devoured is a Hive")
	check(g.damage_preview(kc, tc) == before + g.rules.get_int(["cities", "hive_attack_bonus"], 2), "Kaiju fighting inside a Hive deal +2 damage")
	check(g.income_for(0) == inc_before - g.rules.get_int(["economy", "city_income"], 4), "TERA earn nothing from a Hive")
	kc.hp = kc.max_hp - 5
	g.cmd_end_turn()   # Kaiju turn starts inside the Hive
	check(g.active == 1 and kc.hp == kc.max_hp - 5 + g.rules.get_int(["cities", "hive_heal"], 2), "Andre: the Hive heals Kaiju inside it at the start of their turn")
	g.terrain[blocks[0]] = "building"
	check(not g.is_hive(city), "rebuilding one block ends the Hive")


## Fortress Repair Network (ChatGPT proposal 2026-12-11, pending Andre's approval).
func test_city_fortress() -> void:
	var g := fresh_city()
	var city = g.node_by_id("city_center")
	city.owner = 0
	g.players[0].resource = 99
	check(g.city_upgrade_error("city_center", "fortress") != "", "fortress needs research, walls and turrets")
	for tid in ["tera_city_walls", "tera_city_turrets", "tera_city_fortress"]:
		check(g.cmd_research(tid)["ok"], "research " + tid)
	var snap: String = g.snapshot()
	check(not g.cmd_city_upgrade("city_center", "fortress")["ok"] and g.snapshot() == snap, "fortress needs walls and turrets built first")
	check(g.cmd_city_upgrade("city_center", "walls")["ok"] and g.cmd_city_upgrade("city_center", "turrets")["ok"], "walls and turrets")
	var tc = first(g, 0, "commander")
	var blocks: Array = _city_blocks(g)
	tc.cell = blocks[0]
	var inc_city: int = g.income_for(0)
	var res: int = g.players[0].resource
	check(g.cmd_city_upgrade("city_center", "fortress")["ok"] and city.fortress and g.players[0].resource == res - 12, "build the Fortress for 12 EP")
	check(g.income_for(0) == inc_city - g.rules.get_int(["economy", "city_income"], 4) - g.rules.get_int(["cities", "block_income"], 1), "Andre: a Fortress pays no city or garrison income")
	tc.hp = tc.max_hp - 5
	g.cmd_end_turn()
	g.cmd_end_turn()
	check(tc.hp == tc.max_hp - 3, "fortress repairs a unit on an intact block by 2 at turn start")
	tc.hp = tc.max_hp - 1
	g.cmd_end_turn()
	g.cmd_end_turn()
	check(tc.hp == tc.max_hp, "repairs never exceed max HP")
	for i in range(1, blocks.size() - 1):
		g.terrain[blocks[i]] = "devoured"
	check(not g.fortress_active(city), "fewer than 3 intact blocks shuts the Fortress down")
	tc.hp = tc.max_hp - 4
	g.cmd_end_turn()
	g.cmd_end_turn()
	check(tc.hp == tc.max_hp - 4, "an offline Fortress repairs nothing")
	g.terrain[blocks[1]] = "building"
	check(g.fortress_active(city) and city.fortress, "rebuilding brings it back online without a second purchase")
	var dp0: int = g.players[0].dp_spent
	res = g.players[0].resource
	snap = g.snapshot()
	check(g.cmd_city_teardown("city_center")["ok"] and not city.fortress and g.players[0].dp_spent == dp0 + 1 and g.players[0].resource == res, "tear the Fortress down into a city for 1 DP")
	check(g.income_for(0) > 0 and g.city_income(city, 0) == g.rules.get_int(["economy", "city_income"], 4), "a torn-down Fortress pays city income again")
	check(g.cmd_city_upgrade("city_center", "fortress")["ok"] and city.fortress and g.players[0].dp_spent == dp0 + 2 and g.players[0].resource == res, "turning it back into a Fortress costs 1 DP, no EP")
	g.players[0].dp_spent = 99
	snap = g.snapshot()
	check(not g.cmd_city_teardown("city_center")["ok"] and g.snapshot() == snap, "no free DP, no teardown")


## Andre approved the mechs_v1 battle sprites (2026-12-11): line by frame/chassis, art by Mk tier.
func test_mech_sprites() -> void:
	var g := fresh()
	var tc = first(g, 0, "commander")
	check(tc.asset == "assets/units/mechs_v1/biomech_mk1.png", "Vanguard (medium, biomech frame) uses the biomech Mk I sprite")
	check(g.rules.mech_asset("light", 0) == "assets/units/mechs_v1/droid_mk1.png" and g.rules.mech_asset("heavy", 2) == "assets/units/mechs_v1/atlas_mk3.png" and g.rules.mech_asset("medium", 1, "angular") == "assets/units/mechs_v1/angular_mk2.png", "chassis defaults and frame override")
	for f in ["droid", "biomech", "angular", "atlas"]:
		for m in 3:
			check(ResourceLoader.exists("res://" + g.rules.mech_asset("medium", m, f)), "sprite exists: %s Mk %d" % [f, m + 1])
	tc.status = "upgrading"
	tc.status_target = 1
	g._finish_upgrade(tc)
	check(tc.tier == 1 and tc.asset == "assets/units/mechs_v1/biomech_mk2.png", "finishing the Mk II upgrade swaps to the Mk II sprite")

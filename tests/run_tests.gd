extends SceneTree
## Headless rules tests. Run from the project folder:
##   godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = something failed.

const Hex = preload("res://scripts/core/hex.gd")
const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const UnitState = preload("res://scripts/model/unit_state.gd")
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
		"test_harbors_on_coast", "test_wind_air_production", "test_water_production_and_movement",
		"test_layer_targeting", "test_submerged_hidden_and_detection", "test_air_does_not_capture_or_contest",
		"test_research_basic_and_advanced",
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
	check(not g.can_attack(c), "only one attack per turn")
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
			check(g.support_count(p.index) <= g.rules.get_int(["deployment", "support_cap"]), "cap respected")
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


func test_harbors_on_coast() -> void:
	var g := fresh()
	for n in g.nodes:
		if n.element != "water":
			continue
		check(g.terrain_at(n.cell) == "harbor", "water node %s sits on a harbor" % n.id)
		var coast: bool = false
		for nb in Hex.neighbors(n.cell):
			if g.terrain_at(nb) == "ocean":
				coast = true
		check(coast, "harbor %s touches the sea" % n.id)


func test_wind_air_production() -> void:
	var g := fresh()
	var wind = own(g, "wind_southwest")
	g.players[0].resource = 20
	var scout = first(g, 0, "scout")
	scout.cell = wind.cell   # a land unit standing on the node does not block the air layer
	var r: Dictionary = g.cmd_recruit(wind.id, "tera_wind_1")
	check(r["ok"], "fighter produced at owned Wind node: " + str(r["error"]))
	var f = g.unit_at(wind.cell, "air")
	check(f != null and f.layer == "air" and f.domain == "air", "fighter is in the air layer on the node")
	check(g.unit_at(wind.cell) == scout, "scout still on the surface of the same hex")
	check(g.units_at(wind.cell).size() == 2, "two layers on one hex")
	check(g.recruit_error(wind.id, "tera_wind_2") != "", "Recon Drone needs research")
	check(g.recruit_error(g.node_by_id("earth_tera_start").id, "tera_wind_1") != "", "Earth node cannot build a fighter")
	cycle_to(g, 0)
	f.cell = ax(1, 1)   # next to the ocean / mountains
	var reach: Dictionary = g.reachable(f)
	var over_sea: bool = false
	var over_mountain: bool = false
	for c in reach.keys():
		if g.terrain_at(c) == "ocean":
			over_sea = true
		if g.terrain_at(c) == "mountain":
			over_mountain = true
	check(over_sea, "fighter can fly over ocean")
	f.cell = ax(5, 2)
	for c in g.reachable(f).keys():
		if g.terrain_at(c) == "mountain":
			over_mountain = true
	check(over_mountain, "fighter can fly over mountains")


func test_water_production_and_movement() -> void:
	var g := fresh()
	var w = own(g, "water_northwest")
	var p = g.players[0]
	p.resource = 30
	check(g.recruit_error(w.id, "tera_water_2") != "", "Warship needs research")
	var r: Dictionary = g.cmd_recruit(w.id, "tera_water_1")
	check(r["ok"], "submarine produced at owned harbor: " + str(r["error"]))
	var sub = g.unit_at(w.cell, "submerged")
	check(sub != null and sub.layer == "submerged", "submarine is submerged on the harbor")
	check(g.unit_at(w.cell) == null, "surface of the harbor stays free")
	cycle_to(g, 0)
	var reach: Dictionary = g.reachable(sub)
	check(not reach.is_empty(), "submarine can move")
	for c in reach.keys():
		check(g.rules.is_naval(g.terrain_at(c)), "submarine only moves on water tiles")
	# A land unit standing on the harbor can still capture/stand there.
	check(g.rules.is_passable("harbor"), "land units can stand on harbors")
	check(not g.rules.can_enter("land", "ocean"), "land units cannot enter the sea")
	check(g.rules.can_enter("amphibious", "ocean") and g.rules.can_enter("amphibious", "plains"), "amphibious goes both ways")
	check(not g.rules.can_enter("naval", "plains"), "ships cannot sail on land")


func test_layer_targeting() -> void:
	var g := fresh()
	var p = g.players[0]
	var tc = first(g, 0, "commander")
	var ts = first(g, 0, "scout")
	var kw = own(g, "wind_southeast", 1)
	g.active = 1
	g.players[1].resource = 20
	check(g.cmd_recruit(kw.id, "kaiju_wind_1")["ok"], "Kaiju flier produced")
	var flier = g.unit_at(kw.cell, "air")
	g.active = 0
	flier.cell = ax(4, 4)
	tc.cell = ax(3, 4)
	ts.cell = ax(5, 4)
	ts.ap = 2
	check(g.target_error(ts, flier) != "", "scout cannot hit flying units")
	check(g.target_error(tc, flier) == "", "TERA mech can hit flying units")
	check(not (flier in g.attack_targets(ts)), "flier not listed for scout")
	var snap: String = g.snapshot()
	check(not g.cmd_attack(ts.id, flier.id)["ok"], "scout attack on flier rejected")
	check(g.snapshot() == snap, "rejected layer attack changes nothing")
	check(g.cmd_attack(tc.id, flier.id)["ok"], "mech shoots flier")
	p.resource = 20
	var tank_stats: Dictionary = g.rules.support_stats("tera_fire_1")
	check(not ("air" in tank_stats["targets"]), "assault tank cannot hit air")
	check("air" in g.rules.support_stats("tera_wind_1")["targets"], "fighter hits air")


func test_submerged_hidden_and_detection() -> void:
	var g := fresh()
	var kh = own(g, "water_northeast", 1)
	g.active = 1
	g.players[1].resource = 20
	check(g.cmd_recruit(kh.id, "kaiju_water_1")["ok"], "Sea Serpent produced")
	var serpent = g.unit_at(kh.cell, "submerged")
	g.active = 0
	var tc = first(g, 0, "commander")
	tc.cell = kh.cell + Vector2i(-1, 1)
	check(not g.is_visible_to(serpent, 0), "submerged serpent hidden from TERA")
	var leaked: bool = false
	for line in g.log_for(0):
		if "Sea Serpent" in line:
			leaked = true
	check(not leaked, "TERA's log does not name the hidden Sea Serpent")
	var own_log: bool = false
	for line in g.log_for(1):
		if "Sea Serpent" in line:
			own_log = true
	check(own_log, "Kaiju's own log names it")
	check(g.is_visible_to(serpent, 1), "owner always sees it")
	check(not (serpent in g.attack_targets(tc)), "hidden serpent cannot be targeted")
	check(g.target_error(tc, serpent) != "", "mech cannot target the hidden serpent")
	# TERA submarine with sonar next to it detects it.
	var w = own(g, "water_northwest")
	g.players[0].resource = 20
	check(g.cmd_recruit(w.id, "tera_water_1")["ok"], "TERA sub produced")
	var sub = g.unit_at(w.cell, "submerged")
	sub.cell = kh.cell + Vector2i(-1, 0)
	if g.terrain_at(sub.cell) != "ocean" and g.terrain_at(sub.cell) != "harbor":
		sub.cell = kh.cell + Vector2i(0, -1)
	check(g.is_visible_to(serpent, 0), "sonar detects the serpent")
	sub.ap = 2
	check(g.target_error(sub, serpent) == "", "sub can torpedo the detected serpent")
	check(g.target_error(tc, serpent) != "", "mech still cannot hit a submerged unit (wrong layer)")
	# Submerged attackers only hit water tiles.
	var ks = first(g, 1, "scout")
	ks.cell = ax(3, 1)   # plains next to the TERA harbor
	sub.cell = w.cell
	check(g.terrain_at(ks.cell) == "plains", "fixture: scout on land")
	check(g.target_error(sub, ks) != "", "sub cannot torpedo a unit on land")
	ks.cell = ax(1, 2) if g.rules.is_naval(g.terrain_at(ax(1, 2))) else ks.cell
	# Attacking reveals the attacker.
	g.active = 1
	serpent.ap = 2
	var tsub_cell: Vector2i = sub.cell
	sub.cell = kh.cell + Vector2i(0, -1)
	check(g.rules.is_naval(g.terrain_at(sub.cell)), "fixture: sub at sea")
	check(g.target_error(serpent, sub) == "", "serpent sees and can hit the TERA sub (its own sonar)")
	check(g.cmd_attack(serpent.id, sub.id)["ok"], "serpent attacks")
	sub.cell = tsub_cell
	tc.cell = ax(5, 5)
	g.active = 0
	check(g.is_visible_to(serpent, 0), "serpent revealed after attacking")
	g.cmd_end_turn()
	g.cmd_end_turn()
	g.cmd_end_turn()
	check(not g.is_visible_to(serpent, 0), "serpent hidden again later")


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

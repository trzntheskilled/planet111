extends SceneTree
## v0.14.0 tests, headless:  godot --headless --path . -s res://tests/run_elements_tests.gd
## Water / wind / earth bird commanders (3 stages, provisional powers), the Kaiju brood pick, and
## gray adaptive nodes (attune, income pause, capture, Water dock rule, AI soak).

const Rules = preload("res://scripts/core/rules.gd")
const Hex = preload("res://scripts/core/hex.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const SimpleAI = preload("res://scripts/ai/simple_ai.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const BroodPick = preload("res://scripts/front_end/brood_pick.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	Storage.root = "user://test_elements"
	Storage.remove(BroodPick.FILE)
	var tests: Array[String] = ["test_lines_and_art", "test_brood_pick", "test_three_stages", "test_tidewing", "test_galewing",
		"test_stonewing", "test_gray_node_attune", "test_gray_capture_and_dock", "test_gray_atomic", "test_ai_soak", "test_map_builder_gray"]
	for t in tests:
		current = t
		var before: int = failed
		call(t)
		print(("  ok    " if failed == before else "  FAIL  ") + t)
	Storage.remove(BroodPick.FILE)
	print("\n%d checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("    [%s] %s" % [current, msg])


func cycle_to(g: GameEngine, pi: int) -> void:
	g.cmd_end_turn()
	while g.active != pi and not g.is_over():
		g.cmd_end_turn()


func with_line(line: String, sid: String = "standard") -> GameEngine:
	var r: Rules = CustomMaps.rules_for(sid)
	var g := GameEngine.new()
	var pre: Dictionary = {}
	var kp: Dictionary = BroodPick.preset(r, line)
	if not kp.is_empty():
		pre["kaiju"] = kp
	var res: Dictionary = g.new_match(r, [], pre)
	check(res["ok"], "match with %s: %s" % [line, str(res.get("error", ""))])
	return g


func kcmd(g: GameEngine):
	for u in g.units_of(1):
		if u.is_commander():
			return u
	return null


func test_lines_and_art() -> void:
	var r: Rules = Rules.load_default()
	for id in ["tidewing", "galewing", "stonewing"]:
		var ld: Dictionary = r.kaiju_line(id)
		check(not ld.is_empty() and (ld["stage_assets"] as Array).size() == 3, id + " has 3 stages")
		for a in ld["stage_assets"]:
			check(ResourceLoader.exists("res://" + str(a)), "art exists " + str(a))
		check(str(ld.get("provisional", "")) != "", id + " is marked provisional")
	check(str(r.kaiju_line("tidewing")["element"]) == "water" and str(r.kaiju_line("galewing")["element"]) == "wind" and str(r.kaiju_line("stonewing")["element"]) == "earth", "elements")


func test_brood_pick() -> void:
	var r: Rules = Rules.load_default()
	check(BroodPick.current() == "ashwing" and BroodPick.preset(r, "ashwing").is_empty(), "default: Ashwing and the scenario's own formation")
	check(BroodPick.cycle(r) == "tidewing" and BroodPick.current() == "tidewing", "cycle remembers the pick")
	BroodPick.cycle(r)
	BroodPick.cycle(r)
	check(BroodPick.cycle(r) == "ashwing", "cycle wraps")
	var g := with_line("galewing")
	var k = kcmd(g)
	check(k != null and k.line == "galewing" and k.display_name == "Galewing" and k.asset.ends_with("ashwing_s1_wind.png"), "Galewing leads with the wind bird art")
	check(str(g.players[1].slot(k.reserve_slot_id)["affinity"]) == "wind", "its reserve slot deploys at Wind nodes")


func test_three_stages() -> void:
	for pair in [["tidewing", "water"], ["galewing", "wind"], ["stonewing", "earth"]]:
		var g := with_line(pair[0])
		var k = kcmd(g)
		var hq = g.hq_of(1)
		k.cell = hq.cell
		for stage in [2, 3]:
			cycle_to(g, 1)
			g.players[1].resource = 99
			k.ap = k.actions
			var r: Dictionary = g.cmd_upgrade(k.id)
			check(r["ok"], "%s Stage %d evolution starts: %s" % [pair[0], stage, r["error"]])
			cycle_to(g, 1)
			cycle_to(g, 1)
			check(k.tier == stage - 1 and k.asset.ends_with("ashwing_s%d_%s.png" % [stage, pair[1]]), "%s reaches Stage %d with its own art" % [pair[0], stage])


func test_tidewing() -> void:
	var g := with_line("tidewing")
	var k = kcmd(g)
	check(k.domain == "amphibious" and k.swim_deep and k.tide_regen == 2, "amphibious, deep water, tide regen")
	var water: Vector2i = Vector2i(-99, -99)
	for c in g.terrain.keys():
		if g.rules.is_water(g.terrain[c]) and g.unit_at(c) == null:
			water = c
			break
	k.cell = water
	k.hp = k.max_hp - 5
	cycle_to(g, 1)
	check(k.hp == k.max_hp - 3, "heals 2 at its turn start on water")
	var g2 := with_line("ashwing")
	var a = kcmd(g2)
	check(a.domain == "land" and a.tide_regen == 0, "Ashwing unchanged")


func test_galewing() -> void:
	var g := with_line("galewing")
	var g0 := with_line("ashwing")
	var k = kcmd(g)
	check(k.flat_move and k.move == kcmd(g0).move + 1, "+1 move, flat movement")
	# Rough ground (cost 2) costs it 1.
	var rough: String = ""
	for t in ["forest", "hills", "rubble"]:
		if g.rules.move_cost("land", t) == 2:
			rough = t
	check(rough != "", "a cost-2 terrain exists")
	var center: Vector2i = Vector2i(5, 3)
	for nb in Hex.neighbors(center):
		g.terrain[nb] = rough
	k.cell = center
	g.active = 1
	k.ap = 2
	k.moves_made = 0
	var reach: Dictionary = g.reachable(k)
	var all_one: bool = true
	for nb in Hex.neighbors(center):
		if reach.has(nb):
			all_one = all_one and int(reach[nb]) == 1
	check(all_one, "rough hexes cost 1")


func test_stonewing() -> void:
	var g := with_line("stonewing")
	var g0 := with_line("ashwing")
	check(kcmd(g).armor == kcmd(g0).armor + 2, "+2 armor")


func _gray(g: GameEngine, id: String):
	return g.node_by_id(id)


func test_gray_node_attune() -> void:
	var g := with_line("ashwing", "gray_frontier")
	var n = _gray(g, "gray_west")
	check(n != null and n.adaptive and n.element == "adaptive" and n.owner == -1, "gray node starts neutral")
	n.owner = 0
	g.players[0].resource = 20
	check(g.recruit_error(n.id, "tera_droid_a").contains("attuned"), "no production before attuning")
	var inc0: int = g.income_for(0)
	var r: Dictionary = g.cmd_attune(n.id, "fire")
	check(r["ok"] and g.players[0].resource == 15 and n.converting_to == "fire", "attune to Fire costs 5")
	check(g.income_for(0) == inc0 - 3, "no income while attuning")
	check(g.attune_error(n.id, "wind").begins_with("Already"), "one attunement at a time")
	check(g.recruit_error(n.id, "tera_fire_1").contains("attuning"), "no production while attuning")
	cycle_to(g, 0)
	check(n.element == "fire" and n.converting_to == "", "ready at the owner's next turn")
	check(g.income_for(0) == inc0, "pays again")
	check(not g.recruit_error(n.id, "tera_fire_1").contains("attun"), "now produces Fire units")
	g.players[0].resource = 20
	check(g.cmd_attune(n.id, "earth")["ok"], "can re-attune later")
	check(g.attune_error(n.id, "void") != "", "only the listed elements")


func test_gray_capture_and_dock() -> void:
	var g := with_line("ashwing", "gray_frontier")
	var w = _gray(g, "gray_west")
	var ne = _gray(g, "gray_northeast")
	w.owner = 0
	ne.owner = 0
	g.players[0].resource = 30
	check(g.attune_error(w.id, "water").contains("dock"), "no Water without a shoreline dock")
	check(g.cmd_attune(ne.id, "water")["ok"], "the shoreline gray node can become Water")
	# Kaiju capture it before it finishes: attunement lost, element unchanged.
	var k = kcmd(g)
	g.active = 1
	k.cell = ne.cell
	ne.pending_player = 1
	ne.pending_unit = k.id
	g.active = 0
	cycle_to(g, 1)
	check(ne.owner == 1 and ne.converting_to == "" and ne.element == "adaptive", "capture cancels the attunement")


func test_gray_atomic() -> void:
	var g := with_line("ashwing", "gray_frontier")
	var n = _gray(g, "gray_east")
	var snap: String = g.snapshot()
	check(not g.cmd_attune(n.id, "fire")["ok"] and g.snapshot() == snap, "not owned: refused, nothing changes")
	n.owner = 0
	g.players[0].resource = 2
	snap = g.snapshot()
	check(not g.cmd_attune(n.id, "fire")["ok"] and g.snapshot() == snap, "too poor: refused, nothing changes")
	check(not g.cmd_attune("earth_tera_start", "fire")["ok"], "fixed nodes stay fixed")


func test_ai_soak() -> void:
	var ai := SimpleAI.new()
	for line in BroodPick.ORDER:
		for sid in ["standard", "gray_frontier"]:
			var g := with_line(line, sid)
			for p in g.players:
				p.is_ai = true
			for i in 60:
				if g.is_over():
					break
				ai.take_turn(g)
			check(g.turn > 10, "%s on %s: the computer plays through (turn %d, winner %d)" % [line, sid, g.turn, g.winner])
	var g2 := with_line("ashwing", "gray_frontier")
	for i in 30:
		if g2.is_over():
			break
		ai.take_turn(g2)
	var attuned: int = 0
	for n in g2.nodes:
		if n.adaptive and n.element != "adaptive":
			attuned += 1
	check(attuned > 0 or g2.is_over(), "the computer attunes gray nodes it holds")


func test_map_builder_gray() -> void:
	var r: Rules = Rules.load_default()
	var m: Dictionary = (r.scenario["map"] as Dictionary).duplicate(true)
	var nodes: Array = []
	for nd in m["nodes"]:
		var o: Dictionary = (nd as Dictionary).duplicate(true)
		if str(o["id"]) == "earth_west":
			o["element"] = "adaptive"
		o.erase("id")
		o.erase("dock")
		nodes.append(o)
	m["nodes"] = nodes
	var v: Dictionary = CustomMaps.validate(m, r)
	check(v["ok"], "a map with a gray node validates: %s" % str(v.get("errors", [])))
	var found: bool = false
	for nd in v["map"]["nodes"]:
		if str(nd["element"]) == "adaptive":
			found = bool(nd.get("adaptive", false))
	check(found, "gray node is marked adaptive")

extends SceneTree
## Fire Kaiju (Ashwing Brood, v0.10.0) rules tests. Run from the project folder:
##   godot --headless --path . -s res://tests/run_fire_tests.gd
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
		"test_ashwing_is_the_fire_commander", "test_kaiju_evolution_stages",
		"test_evolution_rejections_atomic", "test_scorch_burns_enemies_not_fire",
		"test_walking_into_fire", "test_fire_support_units", "test_ash_egg_rebirth",
		"test_egg_destroyed_is_final", "test_second_death_is_final", "test_ai_soak_with_fire",
		"test_ashwing_anim_data",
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


func cycle_to(g: GameEngine, pi: int) -> void:
	g.cmd_end_turn()
	while g.active != pi and not g.is_over():
		g.cmd_end_turn()


func ashwing(g: GameEngine) -> UnitState:
	return first(g, 1, "commander")


# ------------------------------------------------------------------ tests

func test_ashwing_is_the_fire_commander() -> void:
	var g := fresh()
	var a := ashwing(g)
	check(a != null and a.display_name == "Ashwing", "the Kaiju starts with Ashwing: " + (a.display_name if a else "none"))
	check(a.line == "ashwing" and a.fireproof and a.scorch, "Ashwing is fireproof and scorches")
	check(a.asset == "assets/units/kaiju_v2/ashwing_s1_fire.png", "Stage I sprite is the approved fire bird base")
	var nat: Array = g.rules.kaiju_line("ashwing").get("stage_native", [])
	check(nat.size() > 0 and int(nat[0]["size"]) == 96 and int(nat[0]["feet"][1]) == 93, "Stage I is drawn as 96 px true pixels, feet at y=93")
	for e in ["fire", "water", "wind", "earth"]:
		check(ResourceLoader.exists("res://assets/units/kaiju_v2/ashwing_s1_%s.png" % e), "%s bird base imported" % e)
	check(ResourceLoader.exists("res://" + a.asset), "sprite imported")
	for i in 3:
		check(ResourceLoader.exists("res://" + g.rules.kaiju_asset("ashwing", i)), "stage %d sprite exists" % (i + 1))
	check(ResourceLoader.exists("res://" + str(g.rules.get_value(["fire", "rekindle", "egg_asset"], ""))), "Ash Egg sprite exists")
	var tc := first(g, 0, "commander")
	check(not tc.fireproof and not tc.scorch, "TERA mechs are not fire units")
	check(g.rules.kaiju_line("") == {} and g.rules.kaiju_line("nope") == {}, "unknown line is empty")


func test_kaiju_evolution_stages() -> void:
	var g := fresh()
	cycle_to(g, 1)
	var a := ashwing(g)
	var p = g.players[1]
	a.cell = g.hq_of(1).cell
	p.resource = 100
	var hp0: int = a.max_hp
	var atk0: int = a.attack
	var arm0: int = a.armor
	check(g.tier_name(0) == "Stage I" and g.tier_name(1) == "Stage II", "Kaiju read Stage, never Mk")
	check(g.upgrade_cost(1) == 10 and g.upgrade_cost(2) == 16, "evolution costs 10 then 16 Biomass")
	check(g.max_tier() == 2, "three natural stages")
	check(g.upgrade_error(a.id) == "", "may evolve on own HQ: " + g.upgrade_error(a.id))
	check(g.cmd_upgrade(a.id)["ok"], "evolution starts")
	check(p.resource == 90, "paid 10 Biomass once")
	check(a.status == "upgrading" and a.armor == 0 and a.ap == 0, "cocoon: no actions, armor 0")
	check(not g.can_move(a) and not g.can_attack(a), "a cocoon cannot move or attack")
	cycle_to(g, 1)
	check(a.status == "upgrading" and a.armor == 0, "still a cocoon on its next turn")
	cycle_to(g, 1)
	check(a.status == "" and a.tier == 1, "emerges at Stage II on the turn after")
	check(a.max_hp == hp0 + 16 and a.attack == atk0 + 2 and a.armor == arm0 + 1, "Stage II bonus applied once, armor restored")
	check(a.asset.ends_with("ashwing_s2_fire.png"), "Stage II sprite")
	check(a.ap == a.actions, "can act right away")
	check(g.cmd_upgrade(a.id)["ok"], "Stage III evolution starts")
	cycle_to(g, 1)
	cycle_to(g, 1)
	check(a.tier == 2 and a.asset.ends_with("ashwing_s3_fire.png") and a.max_hp == hp0 + 32, "Stage III")
	check(g.upgrade_error(a.id).begins_with("Already at Stage III"), "no fourth stage for ordinary Kaiju")


func test_evolution_rejections_atomic() -> void:
	var g := fresh()
	cycle_to(g, 1)
	var a := ashwing(g)
	var p = g.players[1]
	p.resource = 100
	var snap: String = g.snapshot()
	check(g.upgrade_error(a.id).begins_with("Kaiju evolve only in your own HQ nest"), "must be on own HQ")
	check(not g.cmd_upgrade(a.id)["ok"] and g.snapshot() == snap, "off-HQ rejection changes nothing")
	check(g.upgrade_error(first(g, 1, "scout").id) == "Only Kaiju commanders evolve.", "scouts do not evolve")
	a.cell = g.hq_of(1).cell
	p.resource = 9
	snap = g.snapshot()
	check(g.upgrade_error(a.id).begins_with("Not enough"), "needs 10 Biomass")
	check(not g.cmd_upgrade(a.id)["ok"] and g.snapshot() == snap, "insufficient Biomass changes nothing")


func test_scorch_burns_enemies_not_fire() -> void:
	var g := fresh()
	cycle_to(g, 1)
	var a := ashwing(g)
	var tc := first(g, 0, "commander")
	a.cell = ax(5, 3)
	tc.cell = ax(4, 3)
	tc.hp = 99
	tc.max_hp = 99
	check(g.cmd_attack(a.id, tc.id)["ok"], "Ashwing attacks")
	check(g.is_burning_for(ax(4, 3), 0), "the target's hex burns with Kaiju fire")
	check(not g.is_burning_for(ax(4, 3), 1), "Kaiju fire never hurts the Kaiju side")
	var hp_before: int = tc.hp
	g.cmd_end_turn()   # TERA turn starts: the mech is standing in the fire
	check(g.active == 0 and tc.hp == hp_before - 2, "burn: 2 damage at the start of the TERA turn")
	g.cmd_end_turn()   # Kaiju turn starts: its fire goes out
	check(not g.burning.has(ax(4, 3)), "fire goes out at the start of the attacker's next turn")
	# A fireproof Kaiju standing in enemy fire is unharmed (no TERA scorch exists, so fake one).
	g.burning[a.cell] = 0
	var ahp: int = a.hp
	cycle_to(g, 1)
	check(a.hp == ahp, "fireproof Ashwing ignores fire")


func test_walking_into_fire() -> void:
	var g := fresh()
	var tc := first(g, 0, "commander")
	var dest: Vector2i = Vector2i.ZERO
	for c in g.reachable(tc).keys():
		if c != tc.cell:
			dest = c
			break
	g.burning[dest] = 1
	var hp0: int = tc.hp
	var r: Dictionary = g.cmd_move(tc.id, dest)
	check(r["ok"] and tc.hp == hp0 - 2, "moving into Kaiju fire burns the mech")
	check(str(r["events"]).contains("walked into the flames"), "the log says so")


func test_fire_support_units() -> void:
	var g := fresh()
	var names: Dictionary = {}
	for e in g.rules.get_value(["catalog", "fire", "kaiju"], []):
		names[str(e["id"])] = str(e["name"])
	check(names.get("kaiju_fire_1", "") == "Emberkin" and names.get("kaiju_fire_2", "") == "Ashbellow", "fire roster names")
	cycle_to(g, 1)
	var p = g.players[1]
	var n = g.node_by_id("fire_north")
	n.owner = 1
	p.resource = 50
	for u in g.units.values():
		if u.cell == n.cell:
			u.cell = ax(11, 7)
	var r: Dictionary = g.cmd_recruit("fire_north", "kaiju_fire_1")
	check(r["ok"], "Emberkin recruited at a Fire node: " + str(r["error"]))
	var ek: UnitState = g.unit_at(n.cell)
	check(ek != null and ek.scorch and ek.fireproof, "Emberkin scorches and is fireproof")
	var st: Dictionary = g.rules.support_stats("kaiju_fire_2")
	check(bool(st.get("scorch", false)) and str(st.get("los", "")) == "indirect", "Ashbellow is indirect fire that scorches")


func test_ash_egg_rebirth() -> void:
	var g := fresh()
	var a := ashwing(g)
	var tc := first(g, 0, "commander")
	a.cell = ax(5, 3)
	tc.cell = ax(4, 3)
	a.hp = 1
	var r: Dictionary = g.cmd_attack(tc.id, a.id)
	check(r["ok"], "TERA strikes the Ashwing")
	var egg: UnitState = g.unit_at(ax(5, 3))
	check(egg != null and egg.is_egg() and egg.owner == 1, "an Ash Egg appears where it fell")
	check(str(r["events"]).contains("Ash Egg"), "the log announces the egg")
	check(g.players[1].slot("kaiju_alpha")["state"] == "active", "the commander slot is held, not destroyed")
	check(g.remains_at(ax(5, 3)).is_empty(), "no carcass while it lives on as an egg")
	check(not g.is_over() and g.commanders_on_map(1) == 1, "the egg counts as a commander for defeat")
	check(egg.attack == 0 and egg.move == 0 and not egg.can_capture and not egg.retaliates, "an egg cannot act")
	check(g.egg_turns_left(egg) == 2, "hatches in 2 of its side's turns")
	g.cmd_end_turn()   # Kaiju own turn 1 since: still an egg
	check(g.units.has(egg.id) and egg.ap == 0, "still an egg, no actions")
	check(g.upgrade_error(egg.id) != "", "an egg cannot evolve")
	cycle_to(g, 1)
	var b: UnitState = ashwing(g)
	check(not g.units.has(egg.id) and b != null and b.display_name == "Ashwing", "Ashwing hatched")
	check(b.cell == ax(5, 3) and b.tier == 0 and b.hp == int(ceil(b.max_hp * 0.5)), "Stage I, half HP, same hex")
	check(b.ap == b.actions and b.fireproof and b.scorch, "the hatchling can act this turn")
	check(int(g.players[1].slot("kaiju_alpha")["rekindled"]) == 1, "the one rebirth is used up")


func test_egg_destroyed_is_final() -> void:
	var g := fresh()
	var a := ashwing(g)
	var tc := first(g, 0, "commander")
	a.cell = ax(5, 3)
	tc.cell = ax(4, 3)
	a.hp = 1
	g.cmd_attack(tc.id, a.id)
	var egg: UnitState = g.unit_at(ax(5, 3))
	egg.hp = 1
	check(g.cmd_attack(tc.id, egg.id)["ok"], "the egg can be attacked")
	check(g.unit_at(ax(5, 3)) == null, "egg smashed")
	check(g.players[1].slot("kaiju_alpha")["state"] == "destroyed", "Ashwing is gone for good")
	var rm: Array = g.remains_at(ax(5, 3))
	check(rm.size() == 1 and bool(rm[0]["big"]), "it leaves a big carcass")
	check(not g.is_over(), "Kaiju still have a reserve to deploy")


func test_second_death_is_final() -> void:
	var g := fresh()
	var a := ashwing(g)
	g.players[1].slot("kaiju_alpha")["rekindled"] = 1
	var tc := first(g, 0, "commander")
	a.cell = ax(5, 3)
	tc.cell = ax(4, 3)
	a.hp = 1
	g.cmd_attack(tc.id, a.id)
	check(g.unit_at(ax(5, 3)) == null and g.players[1].slot("kaiju_alpha")["state"] == "destroyed", "no second egg")


func test_ai_soak_with_fire() -> void:
	# Computer vs computer, many seeds of play: the rules must hold and never crash.
	var g := fresh([0, 1])
	var ai := SimpleAI.new()
	var eggs_seen: bool = false
	var burns_seen: bool = false
	for i in 120:
		if g.is_over():
			break
		ai.take_turn(g)
		if not g.burning.is_empty():
			burns_seen = true
		for u in g.units.values():
			if u.is_egg():
				eggs_seen = true
			check(u.hp > 0, "no unit left on the board at 0 HP")
	check(burns_seen, "the computer's fire units set hexes burning")
	print("    (AI soak: %d turns, winner %d, burns %s, eggs %s)" % [g.turn, g.winner, str(burns_seen), str(eggs_seen)])


## v0.10.9: Ashwing fire animation sheets exist, match their stage cells, and frame timing works.
func test_ashwing_anim_data() -> void:
	var g := fresh()
	var ln: Dictionary = g.rules.kaiju_line("ashwing")
	var anims: Array = ln.get("stage_anims", [])
	var natives: Array = ln.get("stage_native", [])
	check(anims.size() == 3, "three stages of fire animations")
	for st in anims.size():
		var cell: int = int(natives[st]["size"])
		for clip in ["idle", "fly", "blast"]:
			var spec: Dictionary = anims[st][clip]
			var img: Texture2D = load("res://" + str(spec["sheet"]))
			check(img != null, "stage %d %s sheet loads" % [st + 1, clip])
			if img == null:
				continue
			var frames: int = int(img.get_width() / int(spec["w"]))
			check(img.get_height() == cell, "stage %d %s is %d px tall like the stage cell" % [st + 1, clip, cell])
			check(frames == (spec["ms"] as Array).size() and img.get_width() % int(spec["w"]) == 0, "stage %d %s: one timing per frame" % [st + 1, clip])
	var BV = load("res://scripts/ui/board_view.gd")
	var ms: Array = [260, 200, 260, 200]
	check(BV.clip_frame(ms, 0.0, true) == 0 and BV.clip_frame(ms, 0.3, true) == 1 and BV.clip_frame(ms, 0.92 + 0.1, true) == 0, "idle loops")
	check(BV.clip_frame(ms, 0.95, false) == -1 and BV.clip_frame(ms, 0.5, false) == 2, "one-shot clips end")

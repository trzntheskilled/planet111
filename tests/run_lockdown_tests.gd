extends SceneTree
## LOCKDOWN TEST rules (v0.15-lab, 2026-12-15): the test economy and the lockdown fight.
##   godot --headless --path . -s res://tests/run_lockdown_tests.gd

const Lockdown = preload("res://scripts/lab/lockdown.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const Hex = preload("res://scripts/core/hex.gd")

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


func clear_area(g: RefCounted, center: Vector2i, rad: int, keep: Array) -> void:
	for u in g.units.values().duplicate():
		if Hex.distance(u.cell, center) <= rad + 4 and not (u in keep):
			g.units.erase(u.id)


func open_cell(g: RefCounted, near: Vector2i, avoid: Array) -> Vector2i:
	for r in range(1, 6):
		for c in g.terrain.keys():
			if Hex.distance(c, near) == r and not (c in avoid) and g.unit_at(c) == null and g.rules.move_cost("land", g.terrain_at(c)) == 1:
				return c
	return near


func _init() -> void:
	var g := GameEngine.new()
	var ld := Lockdown.new()
	check(not ld.data.is_empty(), "lockdown_test.json loads")
	var r: Dictionary = ld.start(g, [])
	check(r["ok"], "the test match starts on the standard map")
	check(g.v2.has("node_cap") and g.v2.has("evo_bio") and g.v2.has("salvage"), "the test economy is switched on")
	g.rules.proto["remains"]["commanders_only"] = false   # small bodies below test eating / salvage
	var tera: int = 0 if g.players[0].faction == "tera" else 1
	var kai: int = 1 - tera

	# ---- node cap
	var node = null
	for n in g.nodes:
		if not n.is_hq and n.element != "city" and n.element != "adaptive" and g.rules.production_enabled(n.element) and not g.rules.catalog_for(n.element, g.players[g.active].faction).is_empty():
			node = n
			break
	node.owner = g.active
	g.players[g.active].resource = 99
	var uid0: String = str(g.rules.catalog_for(node.element, g.players[g.active].faction)[0]["id"])
	for i in 3:
		var u = g._new_unit(g.active, "support", uid0, "Filler", Vector2i(-50 - i, -50), g.rules.support_stats(uid0))
		u.home_node = node.id
	check(g.node_units(node) == 3 and g.node_cap(node) == 3, "a node supports 3 units at level 0")
	check("supports 3 units" in g.recruit_error(node.id, uid0), "a full node cannot recruit: %s" % g.recruit_error(node.id, uid0))
	check(g.node_upgrade_cost(node) == 5, "the first node upgrade costs 5")
	var res0: int = g.players[g.active].resource
	check(g.cmd_node_upgrade(node.id)["ok"] and node.level == 1 and g.node_cap(node) == 4 and g.players[g.active].resource == res0 - 5, "upgrading pays 5 and adds a slot")
	check(not ("supports" in g.recruit_error(node.id, uid0)), "after the upgrade the node may recruit again")
	g.cmd_node_upgrade(node.id)
	g.cmd_node_upgrade(node.id)
	check(node.level == 3 and g.node_cap(node) == 6, "three upgrades: 6 units, the maximum")
	check("fully upgraded" in g.node_upgrade_error(node.id), "no fourth upgrade")
	for u in g.units.values().duplicate():
		if u.home_node == node.id:
			g.units.erase(u.id)

	# ---- commanders only from the HQ
	var p = g.players[g.active]
	var sid: String = ""
	for s in p.reserve:
		if s["state"] == "reserved":
			sid = str(s["id"])
	if sid != "":
		check("only from your own" in g.deploy_error(node.id, sid), "reserve commanders cannot deploy at a node")
		var hq = g.hq_of(g.active)
		check(not ("only from your own" in g.deploy_error(hq.id, sid)) and not ("not the HQ" in g.deploy_error(hq.id, sid)), "they deploy from the HQ (%s)" % g.deploy_error(hq.id, sid))
	check(g.hq_name(tera) == "Barracks" and g.hq_name(kai) == "Brood Nest", "HQ names: Barracks and Brood Nest")

	# ---- Evolution Biomass
	var kc = cmd_of(g, kai)
	var tc = cmd_of(g, tera)
	check(kc != null and tc != null, "both commanders are on the map")
	g.active = kai
	var khq = g.hq_of(kai)
	kc.cell = khq.cell
	kc.ap = 2
	g.players[kai].resource = 99
	check("Needs 20 Evolution Biomass" in g.upgrade_error(kc.id), "evolving needs earned Biomass, not income: %s" % g.upgrade_error(kc.id))
	check(g.upgrade_cost(1, kai) == 20 and g.upgrade_cost(2, kai) == 40, "Stage II costs 20, Stage III 40")
	var victim = g._new_unit(tera, "support", "tera_droid_a", "Victim", Vector2i(-60, -60), g.rules.support_stats("tera_droid_a"))
	g.credit_kill(kc, victim)
	check(kc.evo_bio == 3, "killing a unit: +3")
	var big = g._new_unit(tera, "commander", "tera_medium", "Big", Vector2i(-61, -60), {"hp": 10})
	g.credit_kill(kc, big)
	check(kc.evo_bio == 11, "killing a commander: +8")
	g.units.erase(victim.id)
	g.units.erase(big.id)
	var helper = g._new_unit(kai, "support", "kaiju_fire_1", "Helper", Vector2i(-70, -70), g.rules.support_stats("kaiju_fire_1"))
	g.credit_kill(helper, g._new_unit(tera, "support", "tera_droid_a", "V2", Vector2i(-72, -70), {"hp": 1}))
	check(kc.evo_bio == 14, "a support's kill feeds its nearest commander")
	g.units.erase(helper.id)
	var snack = g._new_unit(kai, "support", "kaiju_fire_1", "Snack", khq.cell + Hex.DIRECTIONS[0], g.rules.support_stats("kaiju_fire_1"))
	check(g.ally_devour_error(kc.id, snack.id) == "", "a Kaiju commander may devour its own unit next to it")
	check(g.cmd_devour_ally(kc.id, snack.id)["ok"] and not g.units.has(snack.id) and kc.evo_bio == 16, "devouring its own unit: +2, no body left")
	kc.evo_bio = 20
	kc.ap = 2
	check(g.upgrade_error(kc.id) == "", "with 20 banked it can evolve")
	var res_k: int = g.players[kai].resource
	check(g.cmd_upgrade(kc.id)["ok"] and kc.evo_bio == 0 and g.players[kai].resource == res_k, "evolving spends the commander's Biomass, not the faction's")
	kc.status = ""
	kc.status_target = -1
	kc.armor = kc.saved_armor

	# Eating: a paid body gives nothing, an unpaid one +3.
	var prey = g._new_unit(kai, "support", "kaiju_fire_1", "Prey", kc.cell + Hex.DIRECTIONS[1], g.rules.support_stats("kaiju_fire_1"))
	g._paid_bodies[prey.id] = true
	g._remove_unit(prey)
	var prey2 = g._new_unit(kai, "support", "kaiju_fire_1", "Prey2", kc.cell + Hex.DIRECTIONS[2], g.rules.support_stats("kaiju_fire_1"))
	g._remove_unit(prey2)
	g.turn += 20
	kc.ap = 2
	var paid_r: Dictionary = g.remains_at(kc.cell + Hex.DIRECTIONS[1])[0]
	var free_r: Dictionary = g.remains_at(kc.cell + Hex.DIRECTIONS[2])[0]
	check(g.feed_error(kc.id, int(paid_r["id"])) == "", "Kaiju may eat at full health in the test (for Biomass)")
	var before: int = kc.evo_bio
	g.cmd_feed(kc.id, int(paid_r["id"]))
	check(kc.evo_bio == before, "a body that already paid a kill pays nothing when eaten")
	g.cmd_feed(kc.id, int(free_r["id"]))
	check(kc.evo_bio == before + 3, "eating an unpaid carcass: +3")

	# ---- salvage
	g.active = tera
	tc.ap = 2
	var wreck_u = g._new_unit(tera, "commander", "tera_medium", "Fallen Mech", tc.cell + Hex.DIRECTIONS[3], {"hp": 5})
	wreck_u.loadout = {"rifle": "rifle_plasma", "shield": "", "backpack": "", "shoulder": ""}
	g._remove_unit(wreck_u)
	g.turn += 20
	var wr: Dictionary = g.remains_at(tc.cell + Hex.DIRECTIONS[3])[0]
	check(wr["gear"] == ["rifle_plasma"], "a commander's wreck keeps its gear")
	check("Salvage" in g.harvest_error(tc.id, int(wr["id"])), "TERA no longer harvest EP from wrecks")
	check(g.salvage_error(tc.id, int(wr["id"])) == "", "TERA may salvage a ripe wreck")
	check(g.cmd_salvage(tc.id, int(wr["id"]))["ok"] and "rifle_plasma" in g.players[tera].salvaged, "salvaging unlocks the gear for research")
	g.players[tera].resource = 20
	check(g.cmd_gear_research("rifle_plasma")["ok"] and "rifle_plasma" in g.players[tera].gear and g.players[tera].resource == 14, "gear research costs 6 EP")
	check("Already researched" in g.gear_research_error("rifle_plasma"), "no double research")

	# ---- the lockdown
	g.active = tera
	tc.tier = 0
	var center: Vector2i = Vector2i(-999, -999)
	for c in g.terrain.keys():
		var ok: bool = true
		for c2 in g.terrain.keys():
			if Hex.distance(c, c2) <= 2 and g.rules.move_cost("land", g.terrain_at(c2)) <= 0:
				ok = false
				break
		var fc: Vector2i = c + Hex.DIRECTIONS[3] * 4
		if ok and g.in_bounds(fc) and g.rules.move_cost("land", g.terrain_at(fc)) > 0:
			center = c
			break
	check(center.x != -999, "found open ground for a ring")
	clear_area(g, center, 4, [tc, kc])
	g.remains.clear()
	g.burning.clear()
	kc.cell = center
	tc.cell = center + Hex.DIRECTIONS[0] * 2
	var ally = g._new_unit(tera, "support", "tera_droid_a", "Ally Droid", center + Hex.DIRECTIONS[3] * 2, g.rules.support_stats("tera_droid_a"))
	var far = g._new_unit(tera, "support", "tera_droid_a", "Far Droid", center + Hex.DIRECTIONS[3] * 4, g.rules.support_stats("tera_droid_a"))
	var kid = g._new_unit(kai, "support", "kaiju_fire_1", "Kaiju Pup", center + Hex.DIRECTIONS[1], g.rules.support_stats("kaiju_fire_1"))
	for u in [tc, ally, far]:
		u.ap = 2
		u.attacks_made = 0
	check(ld.should_lock(tc, kc), "an attack involving a commander starts a lockdown")
	check(not ld.should_lock(ally, kid), "grunt vs grunt stays normal map combat")
	var b: Dictionary = ld.begin(tc, kc)
	check(b["ok"] and ld.active(), "the pylons come down")
	check(ld.is_locked(tc) and ld.is_locked(kc) and ld.is_locked(ally) and ld.is_locked(kid), "everyone inside the ring is locked in")
	check(not ld.is_locked(far), "a unit 4 hexes out stays outside")
	check(not ld.begin(ally, kid)["ok"], "no overlapping lockdowns")
	var tm: Array = ld.moves_for(tc)
	var gear_ids: Array = []
	for m in tm:
		gear_ids.append(str(m["id"]))
	check(tm.size() >= 3 + 1 and "precision_shot" in gear_ids, "a Mk I mech has 3 moves plus its gear moves (%s)" % ", ".join(gear_ids))
	check(ld.moves_for(ally).size() == 2, "grunts have 2 moves")
	tc.tier = 2
	check(ld.moves_for(tc).size() >= 5, "a Mk III has 5 moves plus gear")
	tc.tier = 0
	check(ld.moves_for(kc).size() == 3 + int(kc.tier), "Kaiju list size follows its stage (no mutations)")
	ld.looks = {kc.line: {"horns": "1"}}
	check(ld.move_def(kc, "gore").size() > 0, "a horn mutation adds Gore")
	ld.looks = {}
	# Step and fire.
	var steps: Dictionary = ld.step_cells(tc)
	check(not steps.is_empty(), "the mech can step inside the ring")
	var all_inside: bool = true
	for c in steps.keys():
		if not ld.in_ring(c):
			all_inside = false
	check(all_inside, "steps never leave the ring")
	var mv: Dictionary = ld.move_def(tc, "precision_shot")
	var hp0: int = kc.hp
	var use: Dictionary = ld.use_move(tc.id, "precision_shot", kc.cell)
	check(use["ok"] and kc.hp < hp0, "Precision Shot (rifle gear) hits at range 2: %s" % str(use.get("error", "")))
	check(not ld.use_move(tc.id, "precision_shot", kc.cell)["ok"], "one move per unit per round")
	check(ld.move_error(kc, ld.moves_for(kc)[0], tc.cell) != "", "the Kaiju waits for its round")
	# Retreat.
	check("lone" in ld.retreat_error(tera, tc.id) or ld.locked(tera).size() >= 2, "retreat needs a rearguard")
	var rt: Dictionary = ld.retreat(tera, ally.id)
	check(rt["ok"] and ld.withdrawing(tc) and not ld.withdrawing(ally), "TERA retreats: the droid stays as rearguard")
	check(ld.move_error(tc, mv, kc.cell) != "", "a withdrawing unit cannot act")
	var e1: Dictionary = ld.end_side()
	check(int(ld.fight["side"]) == kai and ld.is_locked(tc), "Kaiju round: the others are still inside until the rearguard survives it")
	var e2: Dictionary = ld.end_side()
	check(not ld.is_locked(tc) and not ld.in_ring(tc.cell), "the rearguard survived the Kaiju round: the mech is out of the ring")
	check(ld.is_locked(ally), "the rearguard is still locked in")
	check(int(ld.fight["round"]) == 2, "round 2")
	# Rounds run out.
	for i in 10:
		if ld.end_reason() != "":
			break
		ld.end_side()
	check(ld.end_reason() != "", "the lockdown ends: %s" % ld.end_reason())
	ld.finish()
	check(not ld.active(), "the pylons lift")
	check(ally.ap == 0, "the attacking side's fighters are spent for this turn")
	check(far.ap == 2, "units that were outside keep their actions")
	# A kill inside a lockdown pays the Kaiju.
	g.active = kai
	kc.ap = 2
	kc.attacks_made = 0
	ally.hp = 1
	ally.lockdown_turn = -1
	kc.lockdown_turn = -1
	kc.cell = ally.cell + Hex.DIRECTIONS[0]
	g.units.erase(far.id)
	ld.begin(kc, ally)
	var bio0: int = kc.evo_bio
	var km: String = ""
	for m2 in ld.moves_for(kc):
		if ld.targets_for(kc, m2).has(ally.cell):
			km = str(m2["id"])
			break
	check(km != "", "the Kaiju has a move that reaches the droid")
	ld.use_move(kc.id, km, ally.cell)
	check(not g.units.has(ally.id) and kc.evo_bio == bio0 + 3, "a lockdown kill gives Evolution Biomass")
	check(ld.end_reason() != "", "no TERA left in the ring: it ends")
	ld.finish()
	# Save keeps the test fields.
	var sv: Dictionary = g.save_state()
	var g2 := GameEngine.new()
	g2.load_state(g.rules, sv)
	check(g2.v2.has("node_cap") and g2.get_unit(kc.id).evo_bio == kc.evo_bio and "rifle_plasma" in g2.players[tera].gear, "save / load keeps the test economy")
	print("\n%d checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

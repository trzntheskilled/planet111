extends RefCounted
## Authoritative, deterministic rules engine for KAIJU NOIDS.
## The UI and the AI only change the match through the cmd_* functions below.
## Every command validates everything first and changes nothing when it fails.
## Each command returns { "ok": bool, "error": String, "events": Array[String] }.

const Hex = preload("res://scripts/core/hex.gd")
const Rules = preload("res://scripts/core/rules.gd")
const UnitState = preload("res://scripts/model/unit_state.gd")
const NodeState = preload("res://scripts/model/node_state.gd")
const PlayerState = preload("res://scripts/model/player_state.gd")

var rules: Rules
var width: int = 0
var height: int = 0
var terrain: Dictionary = {}        # Vector2i (axial) -> terrain name
var nodes: Array[NodeState] = []
var units: Dictionary = {}          # int id -> UnitState
var remains: Array = []             # decaying carcasses / wrecks: Dictionary per body (see _leave_remains)
var burning: Dictionary = {}        # Vector2i -> player index whose fire it is (Fire Kaiju scorch)
var next_remains_id: int = 1
var players: Array[PlayerState] = []
var active: int = 0
var turn: int = 0                   # counts every player-turn started, from 1
var winner: int = -1
var win_reason: String = ""
var log_lines: Array[String] = []
var log_private: Array[int] = []    # per log line: -1 = everyone may read it, else only that player
var next_unit_id: int = 1
## Lockdown test economy (v0.15-lab): data/lockdown_test.json "economy". Empty = the normal game.
## Sections: node_cap, evo_bio, salvage, commanders_hq_only. All PROVISIONAL.
var v2: Dictionary = {}
var _paid_bodies: Dictionary = {}    # unit ids whose death already paid kill Biomass (not saved: only used at death)


# ------------------------------------------------------------------ setup

## Builds the fixed Milestone A battle from data. ai_players lists player indexes run by the AI.
## presets lets tests override a faction's reserve formation.
func new_match(p_rules: Rules, ai_players: Array = [], presets: Dictionary = {}) -> Dictionary:
	rules = p_rules
	terrain.clear()
	nodes.clear()
	units.clear()
	remains.clear()
	next_remains_id = 1
	players.clear()
	log_lines.clear()
	log_private.clear()
	active = 0
	turn = 0
	winner = -1
	win_reason = ""
	next_unit_id = 1

	var sc: Dictionary = rules.scenario
	var map: Dictionary = sc.get("map", {})
	var rows: Array = map.get("rows", [])
	var legend: Dictionary = map.get("legend", {})
	height = rows.size()
	width = 0
	for row in rows.size():
		var line: String = rows[row]
		width = maxi(width, line.length())
		for col in line.length():
			terrain[Hex.offset_to_axial(col, row)] = str(legend.get(line[col], "plains"))

	var start_res: Dictionary = rules.get_value(["starting"], {})
	var pdefs: Array = sc.get("players", [])
	for i in pdefs.size():
		var p := PlayerState.new()
		p.index = i
		p.faction = str(pdefs[i].get("faction", "tera"))
		p.label = str(pdefs[i].get("label", "Player %d" % (i + 1)))
		p.is_ai = i in ai_players
		var fac: Dictionary = rules.faction(p.faction)
		p.resource = int(start_res.get(str(fac.get("resource_key", "")), 0))
		var preset: Dictionary = presets.get(p.faction, sc.get("presets", {}).get(p.faction, {}))
		var check: Dictionary = build_reserve(p.faction, preset)
		if not check["ok"]:
			return _fail("Formation for %s rejected: %s" % [p.label, check["error"]])
		p.reserve.assign(check["slots"])
		p.preset_name = str(preset.get("name", ""))
		players.append(p)

	for h in map.get("hq", []):
		var n := NodeState.new()
		n.id = str(h["id"])
		n.cell = _cell(h["cell"])
		n.element = "hq"
		n.is_hq = true
		n.owner = int(h["player"])
		n.home_player = n.owner
		nodes.append(n)
	for nd in map.get("nodes", []):
		var n2 := NodeState.new()
		n2.id = str(nd["id"])
		n2.cell = _cell(nd["cell"])
		n2.element = str(nd["element"])
		n2.adaptive = bool(nd.get("adaptive", false))
		if nd.has("dock"):
			n2.dock = _cell(nd["dock"])
		n2.owner = int(nd.get("owner", -1))
		nodes.append(n2)

	# Cities: a capturable city center (element "city") inside its district of streets and blocks.
	for cd in map.get("cities", []):
		var cn := NodeState.new()
		cn.id = str(cd["id"])
		cn.cell = _cell(cd["center"])
		cn.element = "city"
		cn.city_radius = int(cd.get("radius", 3))
		cn.owner = int(cd.get("owner", -1))
		nodes.append(cn)

	# Scenario grants: exactly one active commander and one scout per side. Not recruitment.
	for su in map.get("starting_units", []):
		var pi: int = int(su["player"])
		var p2: PlayerState = players[pi]
		var cell: Vector2i = _cell(su["cell"])
		if str(su["kind"]) == "commander":
			var slot: Dictionary = p2.slot(str(preset_active(p2.faction, presets)))
			if slot.is_empty():
				return _fail("No active commander slot for " + p2.label)
			_spawn_commander(p2, slot, cell, rules.get_int(["combat", "ap"], 2))
		else:
			_spawn_scout(p2, cell)

	_log("Battle begins. %s (%s) vs %s (%s)." % [players[0].label, _fac_name(0), players[1].label, _fac_name(1)])
	var ev: Array[String] = _start_turn()
	return {"ok": true, "error": "", "events": ev}


func preset_active(fid: String, presets: Dictionary) -> String:
	var preset: Dictionary = presets.get(fid, rules.scenario.get("presets", {}).get(fid, {}))
	return str(preset.get("active_slot", ""))


## Validates a DP formation and turns it into reserve slots. Over-budget formations are rejected.
func build_reserve(fid: String, preset: Dictionary) -> Dictionary:
	var cap: int = rules.get_int(["deployment", "cap_dp"], 6)
	var slots: Array[Dictionary] = []
	var seen: Dictionary = {}
	var total: int = 0
	var raw: Array = preset.get("slots", [])
	if raw.is_empty():
		return {"ok": false, "error": "formation has no commanders", "slots": slots}
	for s in raw:
		var sid: String = str(s.get("id", ""))
		if sid == "" or seen.has(sid):
			return {"ok": false, "error": "duplicate or missing commander id '%s'" % sid, "slots": slots}
		seen[sid] = true
		var cls: String = str(s.get("chassis", s.get("size", "")))
		var dp: int = rules.commander_dp(fid, cls)
		if dp >= 99:
			return {"ok": false, "error": "unknown class '%s'" % cls, "slots": slots}
		total += dp
		slots.append({
			"id": sid,
			"name": str(s.get("pilot", s.get("name", sid))),
			"cls": cls,
			"frame": str(s.get("frame", "")),
			"line": str(s.get("line", "")),
			"dp": dp,
			"cost": rules.reserve_cost(fid, cls),
			"affinity": str(s.get("affinity", "")),
			"state": "reserved",
		})
		if s.has("lead_design"):
			slots[-1]["lead_design"] = str(s["lead_design"])
		# Hangar (v0.13): a pilot's saved loadout and paint ride along with the slot.
		for extra in ["loadout", "paint", "rig", "oni"]:
			if s.get(extra) is Dictionary and not (s[extra] as Dictionary).is_empty():
				slots[-1][extra] = (s[extra] as Dictionary).duplicate(true)
	if total > cap:
		return {"ok": false, "error": "uses %d DP but the cap is %d" % [total, cap], "slots": slots}
	var act: String = str(preset.get("active_slot", ""))
	if not seen.has(act):
		return {"ok": false, "error": "active commander '%s' is not in the formation" % act, "slots": slots}
	return {"ok": true, "error": "", "slots": slots}


func _cell(arr: Variant) -> Vector2i:
	return Hex.offset_to_axial(int(arr[0]), int(arr[1]))


# ------------------------------------------------------------------ queries

func in_bounds(a: Vector2i) -> bool:
	return terrain.has(a)


func terrain_at(a: Vector2i) -> String:
	return str(terrain.get(a, ""))


## The unit on one layer of a hex ("surface" by default). Each layer holds at most one unit.
func unit_at(a: Vector2i, layer: String = "surface") -> UnitState:
	for u: UnitState in units.values():
		if u.cell == a and u.layer == layer:
			return u
	return null


## Every unit on a hex, any layer, in a stable order (air, surface, submerged).
func units_at(a: Vector2i) -> Array[UnitState]:
	var out: Array[UnitState] = []
	for layer in ["air", "surface", "submerged"]:
		var u: UnitState = unit_at(a, layer)
		if u != null:
			out.append(u)
	return out


## Whether player pi can see unit u. Only submerged units can hide in Milestone B.
## A hidden unit is seen when an enemy detector is within its detect range,
## or for a short time after it attacks.
func is_visible_to(u: UnitState, pi: int) -> bool:
	if u.owner == pi or u.layer != "submerged":
		return true
	if u.revealed_until >= turn:
		return true
	for o: UnitState in units.values():
		if o.owner == pi and o.detect > 0 and Hex.distance(o.cell, u.cell) <= o.detect:
			return true
	return false


func node_at(a: Vector2i) -> NodeState:
	for n in nodes:
		if n.cell == a:
			return n
	return null


func node_by_id(nid: String) -> NodeState:
	for n in nodes:
		if n.id == nid:
			return n
	return null


func get_unit(uid: int) -> UnitState:
	return units.get(uid, null)


func units_of(pi: int) -> Array[UnitState]:
	var out: Array[UnitState] = []
	var ids: Array = units.keys()
	ids.sort()
	for k in ids:
		var u: UnitState = units[k]
		if u.owner == pi:
			out.append(u)
	return out


func hq_of(pi: int) -> NodeState:
	for n in nodes:
		if n.is_hq and n.home_player == pi:
			return n
	return null


func is_contested(n: NodeState) -> bool:
	if n.owner < 0:
		return false
	for u: UnitState in units.values():
		if u.owner != n.owner and capture_node_for(u, u.cell) == n:
			return true
	return false


## The node a unit standing on `cell` would be capturing, or null.
## Ground and amphibious capturers take the node on their own hex. Aquatic capturers only
## take objectives placed on water. Flyers must land first; submerged units never capture.
func capture_node_for(u: UnitState, cell: Vector2i) -> NodeState:
	if not u.can_capture or u.layer != "surface":
		return null
	if str(rules.domain_def(u.domain).get("captures", "")) == "water_hex_objective":
		# Aquatic units capture only objectives that sit on water. A dock is a production
		# output, not a capture location, so a boat on a dock never captures the land node.
		if not rules.is_water(terrain_at(cell)):
			return null
	return node_at(cell)


## True when a unit of player pi is anywhere on this hex (any layer).
func has_enemy_in_hex(cell: Vector2i, pi: int) -> bool:
	for u: UnitState in units.values():
		if u.cell == cell and u.owner != pi:
			return true
	return false


func support_count(pi: int) -> int:
	var c: int = 0
	for u in units_of(pi):
		if u.kind == "support":
			c += 1
	return c


func commanders_on_map(pi: int) -> int:
	var c: int = 0
	for u in units_of(pi):
		if u.is_commander() or u.is_egg():
			c += 1   # an Ash Egg still holds its commander's place
	return c


func resource_label(pi: int) -> String:
	return str(rules.faction(players[pi].faction).get("resource_label", "resource"))


func _fac_name(pi: int) -> String:
	return str(rules.faction(players[pi].faction).get("name", players[pi].faction))


func is_over() -> bool:
	return winner >= 0


## Cells the unit may end its move on this turn (cell -> movement points spent).
## Terrain costs come from the unit's movement domain. Friendly units may be passed through
## but not ended on; enemy units on the same slot block; flyers cross anything; no unit may
## end in a hex that holds an enemy on any layer.
func reachable(u: UnitState) -> Dictionary:
	var best: Dictionary = {u.cell: 0}
	var frontier: Array[Vector2i] = [u.cell]
	while not frontier.is_empty():
		# Pick the cheapest frontier cell (maps are tiny, a linear scan is fine and deterministic).
		var bi: int = 0
		for i in frontier.size():
			var a: Vector2i = frontier[i]
			var b: Vector2i = frontier[bi]
			if int(best[a]) < int(best[b]) or (int(best[a]) == int(best[b]) and (a.y < b.y or (a.y == b.y and a.x < b.x))):
				bi = i
		var cur: Vector2i = frontier[bi]
		frontier.remove_at(bi)
		var d: int = best[cur]
		for nb in Hex.neighbors(cur):
			if not in_bounds(nb):
				continue
			var c: int = rules.move_cost(u.domain, terrain_at(nb), u.swim_deep)
			if u.flat_move and c > 1:
				c = 1   # wind bird (v0.14): rides the wind over rough ground
			if c <= 0 or d + c > u.move:
				continue
			if not _can_pass(u, nb):
				continue
			if not best.has(nb) or d + c < int(best[nb]):
				best[nb] = d + c
				if not (nb in frontier):
					frontier.append(nb)
	var out: Dictionary = {}
	for cell in best.keys():
		if cell != u.cell and _can_end(u, cell):
			out[cell] = best[cell]
	return out


func _can_pass(u: UnitState, cell: Vector2i) -> bool:
	if u.layer == "air":
		return true
	var occ: UnitState = unit_at(cell, u.layer)
	return occ == null or occ.owner == u.owner


func _can_end(u: UnitState, cell: Vector2i) -> bool:
	return unit_at(cell, u.layer) == null and not has_enemy_in_hex(cell, u.owner)


func can_move(u: UnitState) -> bool:
	return u.ap > 0 and u.moves_made < u.max_moves


func can_attack(u: UnitState) -> bool:
	return u.ap > 0 and u.attacks_made < u.max_attacks


func attack_targets(u: UnitState) -> Array[UnitState]:
	var out: Array[UnitState] = []
	if not can_attack(u):
		return out
	var ids: Array = units.keys()
	ids.sort()
	for k in ids:
		var o: UnitState = units[k]
		if target_error(u, o) == "":
			out.append(o)
	return out


## Why u cannot hit t right now ("" when it can). Shared by the UI, the AI and cmd_attack.
func target_error(u: UnitState, t: UnitState) -> String:
	if t.owner == u.owner:
		return "You cannot attack your own side."
	if not is_visible_to(t, u.owner):
		return "No target there."
	var dist: int = Hex.distance(u.cell, t.cell)
	if dist > u.attack_range:
		return "Target is out of range."
	if dist < u.range_min:
		return "Target is too close (minimum range %d)." % u.range_min
	if not (t.layer in u.targets):
		match t.layer:
			"air":
				return "%s cannot hit flying units." % u.display_name
			"submerged":
				return "%s cannot hit submerged units." % u.display_name
			_:
				return "%s cannot hit surface units." % u.display_name
	if u.layer == "submerged" and rules.get_bool(["layers", "submerged_attackers_hit_water_tiles_only"], true) \
			and not rules.is_water(terrain_at(t.cell)):
		return "Submerged units can only strike targets on water tiles."
	if not u.indirect and rules.get_bool(["combat", "line_of_sight"], true) and not has_line_of_sight(u.cell, t.cell):
		return "No line of sight (a mountain or building is in the way)."
	return ""


## Direct fire is blocked by any mountain or intact building strictly between the two hexes.
## Hex.line nudges the line slightly so corner cases are always resolved the same way.
func has_line_of_sight(a: Vector2i, b: Vector2i) -> bool:
	var cells: Array[Vector2i] = Hex.line(a, b)
	for i in range(1, cells.size() - 1):
		if rules.blocks_los(terrain_at(cells[i])):
			return false
	return true


func damage_preview(att: UnitState, def: UnitState) -> int:
	var cover: int = rules.terrain_cover(terrain_at(def.cell)) if def.layer == "surface" else 0
	var dc: NodeState = city_at(def.cell)
	if dc != null and dc.walls and dc.owner == def.owner and not is_hive(dc):
		cover += rules.get_int(["cities", "walls_cover"], 2)
	var bonus: int = 0
	var ac: NodeState = city_at(att.cell)
	if ac != null and is_hive(ac) and players[att.owner].faction == "kaiju":
		bonus = rules.get_int(["cities", "hive_attack_bonus"], 2)
	return maxi(rules.get_int(["combat", "minimum_damage"], 1), att.attack + bonus + preload("res://scripts/core/oni.gd").bonus(att,def,str(rules.kaiju_line(att.line).get("element","")) if att.line!="" else "") - def.armor - cover)


func income_for(pi: int) -> int:
	var per: int = rules.get_int(["economy", "node_income"], 3)
	var total: int = 0
	for n in nodes:
		if n.owner != pi or is_contested(n) or n.converting_to != "":
			continue   # gray nodes earn nothing while they attune
		if n.is_hq:
			total += rules.get_int(["economy", "hq_income"], 0)
		elif n.element == "city":
			total += city_income(n, pi)
		else:
			total += per + research_income_bonus(pi, n.element)
	return total + garrison_income(pi)


## Extra income per owned node of this element from research.
func research_income_bonus(pi: int, element: String) -> int:
	var bonus: int = 0
	for tid in players[pi].research:
		var t: Dictionary = rules.tech(tid)
		if str(t.get("element", "")) == element:
			bonus += int(t.get("effect", {}).get("node_income_bonus", 0))
	return bonus


# ------------------------------------------------------------------ research

## Returns "" when the active player may research tech_id now, otherwise the reason.
func research_error(tech_id: String) -> String:
	if is_over():
		return "The battle is over."
	var p: PlayerState = players[active]
	var t: Dictionary = rules.tech(tech_id)
	if t.is_empty():
		return "No such research."
	if str(t.get("faction", "")) != p.faction:
		return "That research belongs to the other faction."
	if tech_id in p.research:
		return "Already researched."
	for req in t.get("requires", []):
		if not (str(req) in p.research):
			return "Requires %s first." % str(rules.tech(str(req)).get("name", req))
	var cost: int = int(t.get("cost", 999))
	if p.resource < cost:
		return "Not enough %s (need %d, have %d)." % [resource_label(active), cost, p.resource]
	return ""


func cmd_research(tech_id: String) -> Dictionary:
	var err: String = research_error(tech_id)
	if err != "":
		return _fail(err)
	var p: PlayerState = players[active]
	var t: Dictionary = rules.tech(tech_id)
	p.resource -= int(t["cost"])
	p.research.append(tech_id)
	return {"ok": true, "error": "", "events": [_log("%s researched %s for %d %s." % [p.label, str(t["name"]), int(t["cost"]), resource_label(active)])]}


# ------------------------------------------------------------------ TERA upgrades (never evolution)

## The research id that unlocks installing engineering tier `to_tier` (1 = Mk II, 2 = Mk III).
func upgrade_research_for(to_tier: int) -> String:
	var ids: Array = rules.get_value(["evolution", "tera_upgrade_research"], [])
	return str(ids[to_tier - 1]) if to_tier - 1 < ids.size() else ""


## Cost of the next tier for the active side (TERA: engineering install EP; Kaiju: evolution Biomass).
## pi defaults to the active side.
func upgrade_cost(to_tier: int, pi: int = -1) -> int:
	var key: String = "kaiju_costs" if _is_kaiju(pi) else "tera_upgrade_costs"
	var costs: Array = rules.get_value(["evolution", key], [])
	if _is_kaiju(pi) and v2.has("evo_bio"):
		costs = v2["evo_bio"].get("costs", costs)
	return int(costs[to_tier - 1]) if to_tier - 1 < costs.size() else 999


## "Mk I/II/III" for TERA mechs, "Stage I/II/III" for Kaiju. pi defaults to the active side.
func tier_name(t: int, pi: int = -1) -> String:
	if _is_kaiju(pi):
		var kn: Array = rules.get_value(["evolution", "kaiju_stage_names"], [])
		return str(kn[t]) if t < kn.size() else "Stage %d" % (t + 1)
	var names: Array = rules.get_value(["evolution", "tera_tier_names"], [])
	return str(names[t]) if t < names.size() else "Mk %d" % (t + 1)


func max_tier(pi: int = -1) -> int:
	if _is_kaiju(pi):
		return mini(rules.get_int(["evolution", "natural_kaiju_stages"], 3), rules.get_value(["evolution", "kaiju_costs"], []).size() + 1) - 1
	return mini(rules.get_value(["evolution", "tera_tier_names"], []).size(), rules.get_value(["evolution", "tera_upgrade_costs"], []).size() + 1) - 1


func _is_kaiju(pi: int) -> bool:
	var i: int = active if pi < 0 else pi
	return i >= 0 and i < players.size() and players[i].faction == "kaiju"


## Own turns this unit still has to wait before its upgrade completes (0 when not upgrading).
func upgrade_turns_left(u: UnitState) -> int:
	if u.status != "upgrading":
		return 0
	return maxi(1, u.status_ready - players[u.owner].own_turns)


## Returns "" when the active player may start upgrading unit uid now, otherwise the reason.
## The single source of truth for the UI button, the AI and cmd_upgrade.
func upgrade_error(uid: int) -> String:
	if is_over():
		return "The battle is over."
	var u: UnitState = get_unit(uid)
	if u == null:
		return "No such unit."
	if u.owner != active:
		return "That unit belongs to the other side."
	var p: PlayerState = players[active]
	var kaiju: bool = p.faction == "kaiju"
	if not u.is_commander():
		return "Only Kaiju commanders evolve." if kaiju else "Only commander mechs can be upgraded."
	if u.status == "upgrading":
		return "Already in a cocoon, evolving." if kaiju else "Already in the hangar being upgraded."
	var to_tier: int = u.tier + 1
	if to_tier > max_tier():
		return ("Already at %s, the last natural stage." if kaiju else "Already at %s, the top engineering tier.") % tier_name(u.tier)
	var n: NodeState = node_at(u.cell)
	if rules.get_bool(["evolution", "at_hq_only"], true):
		if n == null or not n.is_hq or n.home_player != active:
			return "Kaiju evolve only in your own HQ nest. Move it onto your HQ first." if kaiju else "Mechs are upgraded only in your own HQ hangar. Move it onto your HQ first."
		if n.owner != active:
			return "Your HQ is not under your control."
	if has_enemy_in_hex(u.cell, active):
		return "An enemy is in the nest hex." if kaiju else "An enemy is in the hangar hex."
	if u.ap <= 0:
		return "This Kaiju has no actions left this turn." if kaiju else "This mech has no actions left this turn."
	var tid: String = "" if kaiju else upgrade_research_for(to_tier)
	if tid != "" and not (tid in p.research):
		return "Research %s first." % str(rules.tech(tid).get("name", tid))
	var cost: int = upgrade_cost(to_tier)
	if kaiju and v2.has("evo_bio"):
		if u.evo_bio < cost:
			return "Needs %d Evolution Biomass (has %d). Earn it by killing, eating carcasses or devouring your own units." % [cost, u.evo_bio]
		return ""
	if p.resource < cost:
		return "Not enough %s (need %d, have %d)." % [resource_label(active), cost, p.resource]
	return ""


## Starts an engineering upgrade: pays once, ends this mech's turn, and keeps it in the hangar
## for tera_install_turns of its owner's turns. It completes at the start of the owner's turn after that.
func cmd_upgrade(uid: int) -> Dictionary:
	var err: String = upgrade_error(uid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	var p: PlayerState = players[active]
	var to_tier: int = u.tier + 1
	var cost: int = upgrade_cost(to_tier)
	var kaiju: bool = p.faction == "kaiju"
	var wait: int = maxi(0, rules.get_int(["evolution", "kaiju_evolve_turns" if kaiju else "tera_install_turns"], 1))
	if kaiju and v2.has("evo_bio"):
		u.evo_bio -= cost
	else:
		p.resource -= cost
	u.status = "upgrading"
	u.status_target = to_tier
	u.status_ready = p.own_turns + wait + 1
	u.ap = 0
	_clear_capture_by(u)
	if kaiju:
		# A cocoon is soft: armor drops until it emerges (evolution.evolving_armor).
		u.saved_armor = u.armor
		u.armor = rules.get_int(["evolution", "evolving_armor"], 0)
		return {"ok": true, "error": "", "events": [_log("%s wrapped itself in a cocoon to evolve to %s (%d %s). It emerges in %d of %s's turns." % [u.display_name, tier_name(to_tier), cost, resource_label(active), upgrade_turns_left(u), p.label])]}
	return {"ok": true, "error": "", "events": [_log("%s entered the hangar for a %s upgrade (%d %s). Back in action in %d of %s's turns." % [u.display_name, tier_name(to_tier), cost, resource_label(active), upgrade_turns_left(u), p.label])]}


func _finish_upgrade(u: UnitState) -> String:
	var kaiju: bool = players[u.owner].faction == "kaiju"
	if kaiju:
		u.armor = u.saved_armor
	var bonuses: Array = rules.get_value(["evolution", "kaiju_stage_bonus" if kaiju else "tera_tier_bonus"], [])
	var old_b: Dictionary = bonuses[u.tier] if u.tier < bonuses.size() else {}
	var new_b: Dictionary = bonuses[u.status_target] if u.status_target < bonuses.size() else {}
	var d_hp: int = int(new_b.get("hp", 0)) - int(old_b.get("hp", 0))
	# Max HP rises by the bonus and current HP by the same amount: no free full repair.
	u.max_hp += d_hp
	u.hp += d_hp
	u.attack += int(new_b.get("attack", 0)) - int(old_b.get("attack", 0))
	u.armor += int(new_b.get("armor", 0)) - int(old_b.get("armor", 0))
	u.tier = u.status_target
	if u.is_commander() and players[u.owner].faction == "tera":
		var sl: Dictionary = players[u.owner].slot(u.reserve_slot_id)
		u.asset = rules.mech_asset(str(sl.get("cls", "medium")), u.tier, str(sl.get("frame", "")))
	if kaiju:
		u.asset = rules.kaiju_asset(u.line, u.tier)
	u.status = ""
	u.status_target = -1
	u.status_ready = -1
	if kaiju:
		return _log("%s burst from its cocoon at %s." % [u.display_name, tier_name(u.tier, u.owner)])
	return _log("%s rolled out of the hangar as %s." % [u.display_name, tier_name(u.tier)])


# ------------------------------------------------------------------ production checks

## Returns "" when the active player may recruit unit_id at node_id, otherwise the reason.
## This is the single source of truth used by both the UI buttons and cmd_recruit.
func recruit_error(node_id: String, unit_id: String) -> String:
	if is_over():
		return "The battle is over."
	var p: PlayerState = players[active]
	var n: NodeState = node_by_id(node_id)
	if n == null:
		return "No such node."
	if n.is_hq:
		return "HQ is not a production node. Recruit at a captured elemental node."
	if n.owner != active:
		return "You must own this node to recruit here."
	if is_contested(n):
		return "This node is contested by an enemy unit."
	if n.converting_to != "":
		return "This node is attuning to %s and cannot produce until it finishes." % n.converting_to.capitalize()
	if n.element == "adaptive":
		return "A gray adaptive node must be attuned to an element before it can produce."
	var entry: Dictionary = rules.catalog_entry(n.element, p.faction, unit_id)
	if entry.is_empty():
		return "A %s node cannot produce that unit." % n.element.capitalize()
	if not rules.production_enabled(n.element):
		return "%s production is not available yet." % n.element.capitalize()
	var st: Dictionary = rules.support_stats(unit_id)
	if st.is_empty():
		return "No stats defined for this unit yet."
	var req: Variant = entry.get("requires_research", null)
	if req != null and not (_unlock_owned(p, str(req), unit_id)):
		return "Requires research: %s." % _unlock_name(p, unit_id)
	var slot: Dictionary = spawn_slot(n, st)
	if slot.has("error"):
		return str(slot["error"])
	var cap: int = rules.get_int(["deployment", "support_cap"], 0)
	if cap > 0 and support_count(active) >= cap:
		return "Support cap reached."
	if n.production_used_turn == turn:
		return "This node already produced a unit this turn."
	if v2.has("node_cap") and node_units(n) >= node_cap(n):
		return "This node supports %d units and all %d are alive. Upgrade the node or lose a unit." % [node_cap(n), node_units(n)]
	if unit_at(slot["cell"], slot["layer"]) != null or has_enemy_in_hex(slot["cell"], active):
		return "No valid deployment space: the %s %s slot is occupied. Move the unit off first." % ["dock" if slot["cell"] != n.cell else "node", slot["layer"]]
	var cost: int = int(entry.get("cost", 999))
	if p.resource < cost:
		return "Not enough %s (need %d, have %d)." % [resource_label(active), cost, p.resource]
	return ""


## Research ids in the catalog name the advanced tech that unlocks a unit.
func _unlock_owned(p: PlayerState, req: String, unit_id: String) -> bool:
	if req in p.research:
		return true
	for tid in p.research:
		if str(rules.tech(tid).get("effect", {}).get("unlocks", "")) == unit_id:
			return true
	return false


func _unlock_name(p: PlayerState, unit_id: String) -> String:
	for t in rules.techs_for(p.faction):
		if str(t.get("effect", {}).get("unlocks", "")) == unit_id:
			return str(t.get("name", ""))
	return "advanced research"


## Where a support unit with these stats appears when built at node n: the exact node hex
## (air slot for flyers), or the Water node's dock hex for boats. Never anywhere else.
func spawn_slot(n: NodeState, st: Dictionary) -> Dictionary:
	var domain: String = str(st.get("domain", "land"))
	var layer: String = rules.domain_layer(domain)
	var cell: Vector2i = n.cell
	if str(rules.domain_def(domain).get("move", "ground")) == "water":
		if not n.has_dock():
			return {"error": "This node has no dock for boats."}
		cell = n.dock
	if not rules.can_enter(domain, terrain_at(cell), bool(st.get("swim_deep", false))):
		return {"error": "This unit cannot be placed on that terrain."}
	return {"cell": cell, "layer": layer}


func deploy_error(node_id: String, slot_id: String) -> String:
	if is_over():
		return "The battle is over."
	var p: PlayerState = players[active]
	var n: NodeState = node_by_id(node_id)
	if n == null:
		return "No such node."
	var hq_only: bool = bool(v2.get("commanders_hq_only", false))
	if hq_only and (not n.is_hq or n.home_player != active):
		return "Commanders come only from your own %s (HQ)." % hq_name(active)
	if n.is_hq and not hq_only:
		return "Reserves deploy at a captured node, not the HQ."
	if n.owner != active:
		return "You must own this node to deploy here."
	if is_contested(n):
		return "This node is contested by an enemy unit."
	var s: Dictionary = p.slot(slot_id)
	if s.is_empty():
		return "That commander is not in your reserve."
	if s["state"] != "reserved":
		return "That commander is already %s." % ("deployed" if s["state"] == "active" else "destroyed")
	var allowed: Array = rules.get_value(["deployment", "reserve_spawn_elements"], ["earth"])
	var ok_elem: bool = hq_only or n.element in allowed or ("matching_affinity" in allowed and n.element == str(s["affinity"]))
	if not ok_elem:
		return "Needs an Earth node or a %s node." % str(s["affinity"]).capitalize()
	if n.production_used_turn == turn:
		return "This node already produced a unit this turn."
	if unit_at(n.cell) != null or has_enemy_in_hex(n.cell, active):
		return "No valid deployment space: node tile is occupied. Move the unit off the node first."
	if p.resource < int(s["cost"]):
		return "Not enough %s (need %d, have %d)." % [resource_label(active), int(s["cost"]), p.resource]
	if p.dp_used() + int(s["dp"]) > rules.get_int(["deployment", "cap_dp"], 6):
		return "Not enough DP left (need %d, %d free). DP spent rebuilding cities is gone." % [int(s["dp"]), dp_free(active)]
	return ""


func dp_free(pi: int) -> int:
	return maxi(0, rules.get_int(["deployment", "cap_dp"], 6) - players[pi].dp_used())


# ------------------------------------------------------------------ commands

func cmd_move(uid: int, dest: Vector2i) -> Dictionary:
	if is_over():
		return _fail("The battle is over.")
	var u: UnitState = get_unit(uid)
	if u == null:
		return _fail("No such unit.")
	if u.owner != active:
		return _fail("That unit belongs to the other side.")
	if not can_move(u):
		return _fail("This unit cannot move again this turn.")
	if not reachable(u).has(dest):
		return _fail("That tile is out of reach or blocked.")
	_clear_capture_by(u)
	u.cell = dest
	u.ap -= 1
	u.moves_made += 1
	var burn: Array[String] = _burn_unit(u, "walked into the flames")
	if not units.has(u.id):
		return {"ok": true, "error": "", "events": burn}
	var ev: Array[String] = burn
	ev.append_array(_begin_capture(u))
	return {"ok": true, "error": "", "events": ev}


## Wait: the unit gives up the rest of its actions this turn. Nothing else changes.
## Kaiju commanders can devour an intact city block next to them (or under them): the block
## becomes "devoured" ground for good and the side gains Biomass once (Andre, 2026-12-11).
func devour_targets(u: UnitState) -> Array:
	var out: Array = []
	if u == null:
		return out
	for c in terrain.keys():
		if terrain[c] == "building" and Hex.distance(u.cell, c) <= 1:
			out.append(c)
	return out


func devour_error(u: UnitState, cell: Vector2i) -> String:
	if is_over():
		return "The battle is over."
	if u == null:
		return "No such unit."
	if u.owner != active:
		return "That unit belongs to the other side."
	var by: String = str(rules.get_value(["economy", "devour_by"], "kaiju_commanders"))
	if players[u.owner].faction != "kaiju" or (by == "kaiju_commanders" and not u.is_commander()):
		return "Only Kaiju commanders can devour city blocks."
	if u.status != "":
		return "This unit is busy."
	if terrain_at(cell) != "building":
		return "There is no intact city block there."
	if Hex.distance(u.cell, cell) > 1:
		return "The block must be next to the Kaiju."
	if u.ap <= 0:
		return "This unit has no actions left."
	return ""


func cmd_devour(uid: int, cell: Vector2i) -> Dictionary:
	var u: UnitState = get_unit(uid)
	var err: String = devour_error(u, cell)
	if err != "":
		return _fail(err)
	var gain: int = rules.get_int(["economy", "devour_district_income"], 5)
	terrain[cell] = "devoured"
	players[u.owner].resource += gain
	u.ap -= 1
	var ev: String = _log("%s devours a city block: +%d %s." % [u.display_name, gain, resource_label(u.owner)])
	return {"ok": true, "error": "", "events": [ev]}


# ------------------------------------------------------------------ cities: garrison, rebuild, upgrades, Hive
# Andre (2026-12-11): units standing on intact city blocks earn currency; devoured blocks earn
# nothing; TERA can pay to rebuild blocks and research city upgrades (walls, turrets);
# a city whose blocks are all devoured becomes a Kaiju Hive (+2 damage when fighting in it).

func city_nodes() -> Array:
	return nodes.filter(func(n: NodeState) -> bool: return n.element == "city")


## The city whose district holds this hex, or null.
func city_at(cell: Vector2i) -> NodeState:
	for n in nodes:
		if n.element == "city" and Hex.distance(n.cell, cell) <= n.city_radius:
			return n
	return null


## {"intact": n, "devoured": n} blocks in this city's district.
func city_blocks(n: NodeState) -> Dictionary:
	var out := {"intact": 0, "devoured": 0}
	for c in terrain.keys():
		if Hex.distance(n.cell, c) > n.city_radius:
			continue
		if terrain[c] == "building":
			out["intact"] += 1
		elif terrain[c] == "devoured":
			out["devoured"] += 1
	return out


## A city with every block devoured is a Kaiju Hive.
func is_hive(n: NodeState) -> bool:
	if n == null or n.element != "city":
		return false
	var b: Dictionary = city_blocks(n)
	return b["intact"] == 0 and b["devoured"] > 0


## The city center's own income: nothing to TERA from a Hive, full income otherwise.
func city_income(n: NodeState, pi: int) -> int:
	if is_hive(n) and players[pi].faction != "kaiju":
		return 0
	if n.fortress:
		return 0   # Andre 2026-12-11: a Fortress gives no resources, only unit buffs
	return rules.get_int(["economy", "city_income"], 4)


## Income from this side's units standing on intact city blocks.
func garrison_income(pi: int) -> int:
	var facs: Array = rules.get_value(["cities", "block_income_factions"], ["tera"])
	if not (players[pi].faction in facs):
		return 0
	var per: int = rules.get_int(["cities", "block_income"], 1)
	var count: int = 0
	for u in units_of(pi):
		if u.layer == "surface" and terrain_at(u.cell) == "building":
			var c: NodeState = city_at(u.cell)
			if c == null or not c.fortress:
				count += 1
	return count * per


func rebuild_targets(u: UnitState) -> Array:
	var out: Array = []
	if u == null:
		return out
	for c in terrain.keys():
		if terrain[c] == "devoured" and Hex.distance(u.cell, c) <= 1 and city_at(c) != null:
			out.append(c)
	return out


func rebuild_error(u: UnitState, cell: Vector2i) -> String:
	if is_over():
		return "The battle is over."
	if u == null:
		return "No such unit."
	if u.owner != active:
		return "That unit belongs to the other side."
	if not (players[u.owner].faction in rules.get_value(["cities", "rebuild_factions"], ["tera"])):
		return "Only TERA can rebuild city blocks."
	if u.status != "":
		return "This unit is busy."
	if terrain_at(cell) != "devoured" or city_at(cell) == null:
		return "There is no destroyed city block there."
	if Hex.distance(u.cell, cell) > 1:
		return "The block must be next to the unit."
	if city_at(cell).owner != u.owner:
		return "Hold this city's center to rebuild it."
	var cost: int = rules.get_int(["cities", "rebuild_cost_dp"], 1)
	if dp_free(u.owner) < cost:
		return "Not enough free DP (need %d, have %d)." % [cost, dp_free(u.owner)]
	if u.ap <= 0:
		return "This unit has no actions left."
	return ""


func cmd_rebuild(uid: int, cell: Vector2i) -> Dictionary:
	var u: UnitState = get_unit(uid)
	var err: String = rebuild_error(u, cell)
	if err != "":
		return _fail(err)
	var cost: int = rules.get_int(["cities", "rebuild_cost_dp"], 1)
	players[u.owner].dp_spent += cost
	terrain[cell] = "building"
	u.ap -= 1
	return {"ok": true, "error": "", "events": [_log("%s rebuilt a city block for %d DP." % [u.display_name, cost])]}


func city_upgrade_def(kind: String) -> Dictionary:
	return rules.get_value(["cities", "upgrades", kind], {})


func city_upgrade_error(node_id: String, kind: String) -> String:
	if is_over():
		return "The battle is over."
	var n: NodeState = null
	for x in nodes:
		if x.id == node_id and x.element == "city":
			n = x
	if n == null:
		return "No such city."
	var d: Dictionary = city_upgrade_def(kind)
	if d.is_empty():
		return "No such city upgrade."
	var p: PlayerState = players[active]
	if not (p.faction in rules.get_value(["cities", "upgrade_factions"], ["tera"])):
		return "Only TERA can fortify cities."
	if n.owner != active:
		return "You must hold the city center."
	if is_contested(n):
		return "The city is contested."
	if is_hive(n):
		return "This city is a Hive. Rebuild a block first."
	if city_has(n, kind):
		return "Already built."
	for req in d.get("requires_built", []):
		if not city_has(n, str(req)):
			return "Build %s first." % str(city_upgrade_def(str(req)).get("name", req))
	var min_blocks: int = int(d.get("min_intact_blocks", 0))
	if city_blocks(n)["intact"] < min_blocks:
		return "Needs at least %d intact blocks." % min_blocks
	if kind == "fortress" and n.fortress_built:
		var dp: int = rules.get_int(["cities", "fortress_convert_dp"], 1)
		if dp_free(active) < dp:
			return "Not enough free DP (need %d, have %d)." % [dp, dp_free(active)]
		return ""
	var tid: String = str(d.get("research", ""))
	if tid != "" and not (tid in p.research):
		return "Research %s first." % str(rules.tech(tid).get("name", tid))
	var cost: int = int(d.get("cost", 999))
	if p.resource < cost:
		return "Not enough %s (need %d, have %d)." % [resource_label(active), cost, p.resource]
	return ""


func cmd_city_upgrade(node_id: String, kind: String) -> Dictionary:
	var err: String = city_upgrade_error(node_id, kind)
	if err != "":
		return _fail(err)
	var n: NodeState = null
	for x in nodes:
		if x.id == node_id:
			n = x
	var d: Dictionary = city_upgrade_def(kind)
	if kind == "fortress" and n.fortress_built:
		var dp: int = rules.get_int(["cities", "fortress_convert_dp"], 1)
		players[active].dp_spent += dp
		n.fortress = true
		return {"ok": true, "error": "", "events": [_log("%s turned the city back into a Fortress for %d DP." % [players[active].label, dp])]}
	players[active].resource -= int(d["cost"])
	match kind:
		"walls":
			n.walls = true
		"turrets":
			n.turrets = true
		"fortress":
			n.fortress = true
			n.fortress_built = true
	return {"ok": true, "error": "", "events": [_log("%s built %s in the city for %d %s." % [players[active].label, str(d.get("name", kind)), int(d["cost"]), resource_label(active)])]}


## Andre 2026-12-11: a Fortress can be torn down back into a paying city for DP (and turned back with DP).
func city_teardown_error(node_id: String) -> String:
	if is_over():
		return "The battle is over."
	var n: NodeState = node_by_id(node_id)
	if n == null or n.element != "city":
		return "No such city."
	if not n.fortress:
		return "This city is not a Fortress."
	if n.owner != active:
		return "You must hold the city center."
	if is_contested(n):
		return "The city is contested."
	var dp: int = rules.get_int(["cities", "fortress_convert_dp"], 1)
	if dp_free(active) < dp:
		return "Not enough free DP (need %d, have %d)." % [dp, dp_free(active)]
	return ""


func cmd_city_teardown(node_id: String) -> Dictionary:
	var err: String = city_teardown_error(node_id)
	if err != "":
		return _fail(err)
	var n: NodeState = node_by_id(node_id)
	var dp: int = rules.get_int(["cities", "fortress_convert_dp"], 1)
	players[active].dp_spent += dp
	n.fortress = false
	return {"ok": true, "error": "", "events": [_log("%s tore the Fortress down into a city again for %d DP." % [players[active].label, dp])]}


func city_has(n: NodeState, kind: String) -> bool:
	match kind:
		"walls":
			return n.walls
		"turrets":
			return n.turrets
		"fortress":
			return n.fortress
	return false


## Fortress Repair Network is working: owner holds the center uncontested, not a Hive, enough intact blocks.
func fortress_active(n: NodeState) -> bool:
	return n.fortress and n.owner >= 0 and not is_contested(n) and not is_hive(n) \
		and city_blocks(n)["intact"] >= int(city_upgrade_def("fortress").get("min_intact_blocks", 3))


## At the start of the owner's turn (after turrets), the Fortress heals the owner's surface units
## standing on intact blocks of that city. Capped at max HP. (ChatGPT proposal, 2026-12-11.)
func _fortress_repairs() -> Array[String]:
	var ev: Array[String] = []
	var heal: int = int(city_upgrade_def("fortress").get("heal", 2))
	for n in city_nodes():
		if n.owner != active or not fortress_active(n):
			continue
		for u in units_of(active):
			if u.layer != "surface" or terrain_at(u.cell) != "building" or Hex.distance(n.cell, u.cell) > n.city_radius:
				continue
			var amt: int = mini(heal, u.max_hp - u.hp)
			if amt > 0:
				u.hp += amt
				ev.append(_log("Fortress repairs %s for %d HP." % [u.display_name, amt]))
	return ev


## Andre 2026-12-11: Hives heal Kaiju. At the start of the Kaiju side's turn, each of its
## units standing inside a Hive district regains hive_heal HP (capped at max HP).
func _hive_heals() -> Array[String]:
	var ev: Array[String] = []
	if players[active].faction != "kaiju":
		return ev
	var heal: int = rules.get_int(["cities", "hive_heal"], 2)
	for u in units_of(active):
		var c: NodeState = city_at(u.cell)
		if c == null or not is_hive(c):
			continue
		var amt: int = mini(heal, u.max_hp - u.hp)
		if amt > 0:
			u.hp += amt
			ev.append(_log("The Hive heals %s for %d HP." % [u.display_name, amt]))
	return ev


## At the start of a city owner's turn, its turrets hit every enemy unit inside the district.
## Water bird (v0.14): heals tide_regen HP at the start of its turn on or next to water.
func _tide_heals() -> Array[String]:
	var ev: Array[String] = []
	for u in units_of(active):
		if u.tide_regen <= 0 or u.hp >= u.max_hp or u.is_egg():
			continue
		var wet: bool = rules.is_water(terrain_at(u.cell))
		for nb in Hex.neighbors(u.cell):
			wet = wet or (in_bounds(nb) and rules.is_water(terrain_at(nb)))
		if wet:
			var h: int = mini(u.tide_regen, u.max_hp - u.hp)
			u.hp += h
			ev.append(_log("%s drinks the tide (+%d HP)." % [u.display_name, h]))
	return ev


func _fire_city_turrets() -> Array[String]:
	var ev: Array[String] = []
	var dmg: int = rules.get_int(["cities", "turret_damage"], 3)
	for n in city_nodes():
		if not n.turrets or n.owner != active or is_contested(n) or is_hive(n):
			continue
		for u in units.values().duplicate():
			if u.owner == active or Hex.distance(n.cell, u.cell) > n.city_radius:
				continue
			u.hp -= dmg
			ev.append(_log("City turrets hit %s for %d damage." % [u.display_name, dmg]))
			if u.hp <= 0:
				ev.append_array(_remove_unit(u, true))
				ev.append_array(_check_defeat_all())
				if is_over():
					return ev
	return ev


# ------------------------------------------------------------------ gray adaptive nodes (v0.14)
# A gray node pays income like any node but produces nothing until its owner attunes it to an
# element (economy.adaptive_conversion_cost resource, ready after adaptive_conversion_turns own
# turns, no income meanwhile). It may be re-attuned later for the same price. A capture cancels an
# attunement in progress; the node keeps the element it already had.

func attune_error(node_id: String, element: String) -> String:
	if is_over():
		return "The battle is over."
	var n: NodeState = node_by_id(node_id)
	if n == null or not n.adaptive:
		return "Only gray adaptive nodes can be attuned."
	if n.owner != active:
		return "You must own this node to attune it."
	if is_contested(n):
		return "This node is contested by an enemy unit."
	if n.converting_to != "":
		return "Already attuning to %s." % n.converting_to.capitalize()
	if not (element in rules.get_value(["economy", "adaptive_conversion_elements"], [])):
		return "A node cannot be attuned to %s." % element
	if element == n.element:
		return "It already is a %s node." % element.capitalize()
	if element == "water" and not n.has_dock():
		return "Only a node with a shoreline dock can become a Water node."
	var cost: int = rules.get_int(["economy", "adaptive_conversion_cost"], 5)
	if players[active].resource < cost:
		return "Not enough %s (need %d, have %d)." % [resource_label(active), cost, players[active].resource]
	return ""


func cmd_attune(node_id: String, element: String) -> Dictionary:
	var err: String = attune_error(node_id, element)
	if err != "":
		return _fail(err)
	var n: NodeState = node_by_id(node_id)
	var p: PlayerState = players[active]
	var cost: int = rules.get_int(["economy", "adaptive_conversion_cost"], 5)
	p.resource -= cost
	n.converting_to = element
	n.convert_ready = p.own_turns + rules.get_int(["economy", "adaptive_conversion_turns"], 1)
	return {"ok": true, "error": "", "events": [_log("%s began attuning %s to %s for %d %s." % [p.label, _node_name(n), element.capitalize(), cost, resource_label(active)])]}


func cmd_wait(uid: int) -> Dictionary:
	if is_over():
		return _fail("The battle is over.")
	var u: UnitState = get_unit(uid)
	if u == null:
		return _fail("No such unit.")
	if u.owner != active:
		return _fail("That unit belongs to the other side.")
	if u.ap <= 0:
		return _fail("This unit has no actions left.")
	u.ap = 0
	return {"ok": true, "error": "", "events": []}


## Leaving, dying, taking off or losing eligibility resets any capture this unit was making.
func _clear_capture_by(u: UnitState) -> void:
	for n in nodes:
		if n.pending_unit == u.id:
			n.clear_pending()


## Capture starts automatically when an eligible unit occupies an objective it does not own.
func _begin_capture(u: UnitState) -> Array[String]:
	var ev: Array[String] = []
	var n: NodeState = capture_node_for(u, u.cell)
	if n != null and n.owner != u.owner and n.pending_unit != u.id:
		n.pending_player = active
		n.pending_unit = u.id
		if n.owner >= 0:
			ev.append(_log("%s moved onto %s. It is contested and will be captured if held until %s's next turn." % [u.display_name, _node_name(n), players[active].label]))
		else:
			ev.append(_log("%s is occupying %s. Hold it until your next turn to capture it." % [u.display_name, _node_name(n)]))
	return ev


func land_error(uid: int) -> String:
	var u: UnitState = get_unit(uid)
	if is_over():
		return "The battle is over."
	if u == null or u.owner != active:
		return "No such unit of yours."
	if not u.can_land or u.layer != "air":
		return "This unit cannot land."
	if u.ap <= 0:
		return "No actions left."
	if not rules.can_enter("land", terrain_at(u.cell)):
		return "Cannot land on this terrain."
	if unit_at(u.cell, "surface") != null:
		return "The ground slot here is occupied."
	return ""


## Landing costs 1 action and switches the flyer to the ground slot of the same hex,
## using its ground profile. A landed capture-eligible unit starts capturing a node here.
func cmd_land(uid: int) -> Dictionary:
	var err: String = land_error(uid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	u.ap -= 1
	u.layer = "surface"
	u.domain = "land"
	u.move = u.landed_move
	u.can_capture = bool(rules.support_stats(u.def_id).get("captures_when_landed", true))
	var ev: Array[String] = [_log("%s landed." % u.display_name)]
	ev.append_array(_begin_capture(u))
	return {"ok": true, "error": "", "events": ev}


func takeoff_error(uid: int) -> String:
	var u: UnitState = get_unit(uid)
	if is_over():
		return "The battle is over."
	if u == null or u.owner != active:
		return "No such unit of yours."
	if not u.can_land or u.layer != "surface":
		return "This unit is not landed."
	if u.ap <= 0:
		return "No actions left."
	if unit_at(u.cell, "air") != null:
		return "The air slot here is occupied."
	return ""


func cmd_takeoff(uid: int) -> Dictionary:
	var err: String = takeoff_error(uid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	u.ap -= 1
	_clear_capture_by(u)
	u.layer = "air"
	u.domain = "air"
	u.move = u.air_move
	u.can_capture = false
	return {"ok": true, "error": "", "events": [_log("%s took off." % u.display_name)]}


func cmd_attack(uid: int, target_id: int) -> Dictionary:
	if is_over():
		return _fail("The battle is over.")
	var u: UnitState = get_unit(uid)
	var t: UnitState = get_unit(target_id)
	if u == null or t == null:
		return _fail("No such unit.")
	if u.owner != active:
		return _fail("That unit belongs to the other side.")
	if t.owner == u.owner:
		return _fail("You cannot attack your own side.")
	if not can_attack(u):
		return _fail("This unit cannot attack again this turn.")
	var terr: String = target_error(u, t)
	if terr != "":
		return _fail(terr)
	var dmg: int = damage_preview(u, t)
	t.hp -= dmg
	u.ap -= 1
	u.attacks_made += 1
	var ev: Array[String] = []
	var growth:=preload("res://scripts/core/oni.gd").advance(u)
	if growth!="": ev.append(_log(growth))
	if u.layer == "submerged":
		# Attacking gives the position away until the end of the enemy's next turn.
		u.revealed_until = turn + rules.get_int(["layers", "submerged_attack_reveals_turns"], 1)
	ev.append(_log("%s hit %s for %d damage." % [u.display_name, t.display_name, dmg]))
	var t_cell: Vector2i = t.cell
	var t_layer: String = t.layer
	if t.hp <= 0:
		ev.append_array(credit_kill(u, t))
		ev.append_array(_remove_unit(t, true))
		ev.append_array(_check_defeat_all())
	elif can_retaliate(t, u):
		# One retaliation per round, normal damage, no chains, costs the defender no actions.
		var back: int = damage_preview(t, u)
		t.reactions -= 1
		u.hp -= back
		ev.append(_log("%s retaliated against %s for %d damage." % [t.display_name, u.display_name, back]))
		if u.hp <= 0:
			ev.append_array(credit_kill(t, u))
			ev.append_array(_remove_unit(u, true))
			ev.append_array(_check_defeat_all())
	if u.scorch and t_layer == "surface" and not is_over() and units.has(u.id):
		burning[t_cell] = u.owner
		ev.append(_log("The ground under %s is burning." % t.display_name))
	return {"ok": true, "error": "", "events": ev}


func can_retaliate(defender: UnitState, attacker: UnitState) -> bool:
	if not rules.get_bool(["combat", "retaliation"], true):
		return false
	if defender.reactions <= 0 or not defender.retaliates:
		return false
	if defender.status != "":
		return false   # a mech in the hangar is powered down
	return target_error(defender, attacker) == ""


func cmd_recruit(node_id: String, unit_id: String) -> Dictionary:
	var err: String = recruit_error(node_id, unit_id)
	if err != "":
		return _fail(err)
	var p: PlayerState = players[active]
	var n: NodeState = node_by_id(node_id)
	var entry: Dictionary = rules.catalog_entry(n.element, p.faction, unit_id)
	var st: Dictionary = rules.support_stats(unit_id)
	var slot: Dictionary = spawn_slot(n, st)
	p.resource -= int(entry["cost"])
	n.production_used_turn = turn
	var u := _new_unit(active, "support", unit_id, str(entry["name"]), slot["cell"], st)
	u.home_node = n.id
	u.ap = rules.get_int(["economy", "new_unit_ap"], 0)
	var ev: Array[String] = []
	if u.layer == "submerged":
		# The enemy only learns that something left the harbor, not what it is.
		ev.append(_log("%s produced %s at %s for %d %s." % [p.label, u.display_name, _node_name(n), int(entry["cost"]), resource_label(active)], active))
		_log("%s launched something from %s." % [p.label, _node_name(n)], 1 - active if players.size() == 2 else -2)
	else:
		ev.append(_log("%s produced %s at %s for %d %s." % [p.label, u.display_name, _node_name(n), int(entry["cost"]), resource_label(active)]))
	return {"ok": true, "error": "", "events": ev}


func cmd_deploy_reserve(node_id: String, slot_id: String) -> Dictionary:
	var err: String = deploy_error(node_id, slot_id)
	if err != "":
		return _fail(err)
	var p: PlayerState = players[active]
	var n: NodeState = node_by_id(node_id)
	var s: Dictionary = p.slot(slot_id)
	p.resource -= int(s["cost"])
	n.production_used_turn = turn
	var u := _spawn_commander(p, s, n.cell, rules.get_int(["economy", "new_unit_ap"], 0))
	var ev: Array[String] = [_log("%s deployed %s from reserve at %s for %d %s." % [p.label, u.display_name, _node_name(n), int(s["cost"]), resource_label(active)])]
	return {"ok": true, "error": "", "events": ev}


func cmd_end_turn() -> Dictionary:
	if is_over():
		return _fail("The battle is over.")
	var ev: Array[String] = [_log("%s ended their turn." % players[active].label)]
	ev.append_array(_check_defeat_all())
	if is_over():
		return {"ok": true, "error": "", "events": ev}
	var nxt: int = active
	for i in players.size():
		nxt = (nxt + 1) % players.size()
		if not players[nxt].defeated:
			break
	active = nxt
	ev.append_array(_start_turn())
	return {"ok": true, "error": "", "events": ev}


# ------------------------------------------------------------------ remains (Andre, 2026-12-11)
# A destroyed unit leaves its body: a Kaiju carcass or a mech wreck. It decays a stage each round
# and can only be used once it is ripe (3 rounds, +1 per Kaiju stage / mech tier above the first).
# Either side can harvest a ripe body for its own resource, or use it to heal: Kaiju eat carcasses,
# TERA units patch themselves with wreck scrap.

func _leave_remains(u: UnitState) -> void:
	var big: bool = u.is_commander() or u.is_egg()
	var vals: Dictionary = rules.get_value(["remains", "commander" if big else "unit"], {})
	var lvl: int = u.tier
	remains.append({
		"id": next_remains_id,
		"cell": u.cell,
		"kind": "carcass" if players[u.owner].faction == "kaiju" else "wreck",
		"big": big,
		"name": u.display_name,
		"death_turn": turn,
		"ripe_rounds": rules.get_int(["remains", "ripe_rounds"], 3) + lvl * rules.get_int(["remains", "extra_rounds_per_level"], 1),
		"value": int(vals.get("value", 3)),
		"heal": int(vals.get("heal", 4)),
		"gear": _wreck_gear(u),
		"paid": u.id in _paid_bodies,
	})
	next_remains_id += 1


## Full rounds since the body fell (each side has had this many turns since).
func remains_age(r: Dictionary) -> int:
	return int((turn - int(r["death_turn"])) / 2)


func remains_ripe(r: Dictionary) -> bool:
	return remains_age(r) >= int(r["ripe_rounds"])


func remains_rounds_left(r: Dictionary) -> int:
	return maxi(0, int(r["ripe_rounds"]) - remains_age(r))


## Decay look: 0 fresh, 1 decaying, 2 ripe (skeleton / cold scrap).
func remains_stage(r: Dictionary) -> int:
	if remains_ripe(r):
		return 2
	return 0 if remains_age(r) == 0 else 1


func get_remains(rid: int) -> Dictionary:
	for r in remains:
		if int(r["id"]) == rid:
			return r
	return {}


func remains_at(cell: Vector2i) -> Array:
	return remains.filter(func(r: Dictionary) -> bool: return r["cell"] == cell)


func remains_near(u: UnitState) -> Array:
	if u == null:
		return []
	return remains.filter(func(r: Dictionary) -> bool: return Hex.distance(u.cell, r["cell"]) <= 1)


func _remains_common_error(u: UnitState, r: Dictionary) -> String:
	if is_over():
		return "The battle is over."
	if u == null:
		return "No such unit."
	if u.owner != active:
		return "That unit belongs to the other side."
	if r.is_empty():
		return "Nothing left there."
	if u.status != "":
		return "This unit is busy."
	if Hex.distance(u.cell, r["cell"]) > 1:
		return "The remains must be next to the unit."
	if not remains_ripe(r):
		return "Still decaying: ready in %d round(s)." % remains_rounds_left(r)
	if u.ap <= 0:
		return "This unit has no actions left."
	return ""


func harvest_error(uid: int, rid: int) -> String:
	var u: UnitState = get_unit(uid)
	var r: Dictionary = get_remains(rid)
	if v2.has("salvage") and u != null and not r.is_empty() and players[u.owner].faction == "tera" and str(r["kind"]) == "wreck":
		return "TERA salvage wrecks for gear research instead (Salvage)."
	return _remains_common_error(u, r)


## Feeding heals: Kaiju eat carcasses, TERA units repair from wreck scrap.
func feed_error(uid: int, rid: int) -> String:
	var u: UnitState = get_unit(uid)
	var r: Dictionary = get_remains(rid)
	var err: String = _remains_common_error(u, r)
	if err != "":
		return err
	var want: String = "carcass" if players[u.owner].faction == "kaiju" else "wreck"
	if str(r["kind"]) != want:
		return "Kaiju heal from carcasses; mechs repair from wreck scrap."
	if u.hp >= u.max_hp and not (v2.has("evo_bio") and players[u.owner].faction == "kaiju"):
		return "Already at full health."
	return ""


func cmd_harvest(uid: int, rid: int) -> Dictionary:
	var err: String = harvest_error(uid, rid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	var r: Dictionary = get_remains(rid)
	players[u.owner].resource += int(r["value"])
	remains.erase(r)
	u.ap -= 1
	var what: String = "carcass" if r["kind"] == "carcass" else "wreck"
	var ev: String = _log("%s harvests the %s of %s: +%d %s." % [u.display_name, what, str(r["name"]), int(r["value"]), resource_label(u.owner)])
	return {"ok": true, "error": "", "events": [ev]}


func cmd_feed(uid: int, rid: int) -> Dictionary:
	var err: String = feed_error(uid, rid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	var r: Dictionary = get_remains(rid)
	var healed: int = mini(int(r["heal"]), u.max_hp - u.hp)
	u.hp += healed
	remains.erase(r)
	u.ap -= 1
	var verb: String = "feeds on the carcass of" if r["kind"] == "carcass" else "repairs itself with scrap from"
	var evs: Array[String] = [_log("%s %s %s: +%d HP." % [u.display_name, verb, str(r["name"]), healed])]
	if v2.has("evo_bio") and players[u.owner].faction == "kaiju":
		if bool(r.get("paid", false)):
			evs.append(_log("That body already paid for its kill: no Evolution Biomass."))
		else:
			var eb: Dictionary = v2["evo_bio"]
			evs.append_array(_add_evo_bio(u, int(eb.get("eat_commander" if bool(r.get("big", false)) else "eat_unit", 3)), "eating"))
	return {"ok": true, "error": "", "events": evs}


# ------------------------------------------------------------------ turn flow

func _start_turn() -> Array[String]:
	var ev: Array[String] = []
	turn += 1
	var p: PlayerState = players[active]
	p.own_turns += 1
	ev.append(_log("--- Turn %d: %s (%s) ---" % [turn, p.label, _fac_name(active)]))

	# 1. Captures: a unit that has held a node since this side's previous turn takes it.
	for n in nodes:
		if n.pending_player != active:
			continue
		var occ: UnitState = get_unit(n.pending_unit)
		if occ == null or occ.owner != active or capture_node_for(occ, occ.cell) != n:
			n.clear_pending()
			continue
		var prev: int = n.owner
		n.owner = active
		n.clear_pending()
		if n.converting_to != "":
			n.converting_to = ""   # the attunement the previous owner paid for is lost
			n.convert_ready = -1
		if n.is_hq:
			ev.append(_log("%s captured the enemy HQ!" % occ.display_name))
			_set_winner(active, "%s captured %s's HQ." % [p.label, players[prev].label])
			return ev
		ev.append(_log("%s captured %s." % [p.label, _node_name(n)]))

	# 1b. Gray adaptive nodes finish attuning.
	for n in nodes:
		if n.owner == active and n.converting_to != "" and p.own_turns >= n.convert_ready:
			n.element = n.converting_to
			n.converting_to = ""
			n.convert_ready = -1
			ev.append(_log("%s is now a %s node." % [_node_name(n), n.element.capitalize()]))

	# 2. Income, once per own turn, from owned, uncontested nodes.
	var first_turn_skip: bool = p.own_turns == 1 and not rules.get_bool(["starting", "income_on_first_turn"], false)
	if not first_turn_skip:
		var inc: int = _pay_income(p)
		ev.append(_log("%s gained %d %s from nodes." % [p.label, inc, resource_label(active)]))

	# 2b. City turrets fire at enemies inside the district.
	ev.append_array(_fire_city_turrets())
	if is_over():
		return ev
	ev.append_array(_fortress_repairs())
	ev.append_array(_hive_heals())
	ev.append_array(_tide_heals())

	# 2c. Fire: this side's own fires go out; enemy fires burn this side's units standing in them.
	for c in burning.keys():
		if int(burning[c]) == active:
			burning.erase(c)
	for u in units_of(active).duplicate():
		if units.has(u.id):
			ev.append_array(_burn_unit(u, "is caught in the fire"))
	if is_over():
		return ev
	# 2d. Ash Eggs whose time has come hatch (and can act this turn).
	for u in units_of(active).duplicate():
		if u.is_egg() and p.own_turns >= u.hatch_turn:
			ev.append(_hatch(u))

	# 3. Refresh this side's units.
	var reactions: int = rules.get_int(["combat", "reactions_per_round"], 1)
	for u in units_of(active):
		if u.is_egg():
			u.ap = 0
			u.reactions = 0
			continue
		if u.status == "upgrading" and p.own_turns >= u.status_ready:
			ev.append(_finish_upgrade(u))
		if u.status == "upgrading":
			u.ap = 0
			u.reactions = 0
			ev.append(_log("%s is still in the hangar (%d more turn%s)." % [u.display_name, upgrade_turns_left(u), "" if upgrade_turns_left(u) == 1 else "s"]))
			continue
		u.ap = u.actions
		u.moves_made = 0
		u.attacks_made = 0
		u.reactions = reactions

	ev.append_array(_check_defeat_all())
	return ev


## Credits node income once per turn. A repeated call in the same turn pays nothing.
func _pay_income(p: PlayerState) -> int:
	if p.income_paid_turn == turn:
		return 0
	var inc: int = income_for(p.index)
	p.resource += inc
	p.income_paid_turn = turn
	return inc


## Provisional defeat rule (see data/milestone_a_scenario.json "defeat_rule").
func can_still_field_commander(pi: int) -> bool:
	if commanders_on_map(pi) > 0:
		return true
	var p: PlayerState = players[pi]
	var allowed: Array = rules.get_value(["deployment", "reserve_spawn_elements"], ["earth"])
	var has_reserve: bool = false
	var has_eligible_node: bool = false
	for s in p.reserve:
		if s["state"] != "reserved":
			continue
		has_reserve = true
		for n in nodes:
			if n.is_hq or n.owner != pi:
				continue
			if n.element in allowed or ("matching_affinity" in allowed and n.element == str(s["affinity"])):
				has_eligible_node = true
	if not has_reserve:
		return false
	if has_eligible_node:
		return true
	return not units_of(pi).is_empty()


func _check_defeat_all() -> Array[String]:
	var ev: Array[String] = []
	if is_over():
		return ev
	for i in players.size():
		if players[i].defeated or can_still_field_commander(i):
			continue
		players[i].defeated = true
		ev.append(_log("%s has no commander left and cannot deploy one." % players[i].label))
	var alive: Array[int] = []
	for i in players.size():
		if not players[i].defeated:
			alive.append(i)
	if alive.size() == 1:
		_set_winner(alive[0], "%s's commanders are all gone." % players[1 - alive[0]].label if players.size() == 2 else "Last side standing.")
	return ev


func _set_winner(pi: int, reason: String) -> void:
	winner = pi
	win_reason = reason
	_log("VICTORY: %s wins. %s" % [players[pi].label, reason])


# ------------------------------------------------------------------ helpers

func _spawn_commander(p: PlayerState, slot: Dictionary, cell: Vector2i, ap: int) -> UnitState:
	var st: Dictionary = rules.commander_stats(p.faction, str(slot["cls"]))
	var def_id: String = ("tera_" + str(slot["cls"])) if p.faction == "tera" else "kaiju_commander"
	var asset: String = str(rules.scenario.get("commander_assets", {}).get(p.faction, ""))
	if p.faction == "tera":
		asset = rules.mech_asset(str(slot["cls"]), 0, str(slot.get("frame", "")))
	var ld: Dictionary = rules.kaiju_line(str(slot.get("line", ""))) if p.faction == "kaiju" else {}
	if not ld.is_empty():
		asset = rules.kaiju_asset(str(slot["line"]), 0)
	var u := _new_unit(p.index, "commander", def_id, str(slot["name"]), cell, st, asset)
	if p.faction == "tera":
		var lo: Variant = slot.get("loadout", null)
		u.loadout = rules.fit_hands((lo as Dictionary).duplicate()) if lo is Dictionary else rules.default_loadout(rules.mech_frame(str(slot["cls"]), str(slot.get("frame", ""))))
		# v0.14.33: weapons locked to the pilot's class.
		u.loadout = rules.fit_class(u.loadout, str((slot.get("oni", {}) as Dictionary).get("native", "")))
		var pt: Variant = slot.get("paint", null)
		u.paint = (pt as Dictionary).duplicate() if pt is Dictionary else {}
		_apply_loadout_stats(u, rules.mech_frame(str(slot["cls"]), str(slot.get("frame", ""))))
		preload("res://scripts/core/oni.gd").deploy(u,slot)
	if not ld.is_empty():
		u.line = str(slot["line"])
		u.fireproof = bool(ld.get("fireproof", false))
		u.scorch = bool(ld.get("scorch", false))
		# Element bird powers (v0.14, PROVISIONAL): see scenario kaiju_lines.<line>.powers.
		var pw: Dictionary = ld.get("powers", {})
		if pw.has("domain"):
			u.domain = str(pw["domain"])
		u.swim_deep = bool(pw.get("swim_deep", u.swim_deep))
		u.flat_move = bool(pw.get("flat_move", false))
		u.move = maxi(1, u.move + int(pw.get("move", 0)))
		u.armor = maxi(0, u.armor + int(pw.get("armor", 0)))
		u.max_hp = maxi(1, u.max_hp + int(pw.get("hp", 0)))
		u.hp = u.max_hp
		u.tide_regen = int(pw.get("tide_regen", 0))
	u.reserve_slot_id = str(slot["id"])
	u.ap = ap
	slot["state"] = "active"
	return u


## Hangar (v0.13): the loadout's stat changes against the line's default loadout.
func _apply_loadout_stats(u: UnitState, frame: String) -> void:
	var b: Dictionary = rules.loadout_bonus(frame, u.loadout)
	var fl: Dictionary = rules.get_value(["hangar", "stat_floor"], {})
	u.max_hp = maxi(int(fl.get("hp", 1)), u.max_hp + int(b["hp"]))
	u.hp = u.max_hp
	u.attack = maxi(int(fl.get("attack", 1)), u.attack + int(b["attack"]))
	u.armor = maxi(int(fl.get("armor", 0)), u.armor + int(b["armor"]))
	u.move = maxi(int(fl.get("move", 1)), u.move + int(b["move"]))
	u.attack_range = maxi(maxi(u.range_min, int(fl.get("range", 1))), u.attack_range + int(b["range"]))
	u.detect = maxi(int(fl.get("detect", 0)), u.detect + int(b["detect"]))


func _spawn_scout(p: PlayerState, cell: Vector2i) -> UnitState:
	var st: Dictionary = rules.get_value(["definitions", "scout"], {})
	var sd: Dictionary = rules.scenario.get("scouts", {}).get(p.faction, {})
	var u := _new_unit(p.index, "scout", "scout", str(sd.get("name", "Scout")), cell, st, str(sd.get("asset", "")))
	u.ap = u.actions
	return u


func _new_unit(owner: int, kind: String, def_id: String, uname: String, cell: Vector2i, st: Dictionary, asset: String = "") -> UnitState:
	var u := UnitState.new()
	u.id = next_unit_id
	next_unit_id += 1
	u.owner = owner
	u.kind = kind
	u.def_id = def_id
	u.display_name = uname
	u.cell = cell
	u.max_hp = int(st.get("hp", 1))
	u.hp = u.max_hp
	u.attack = int(st.get("attack", 1))
	u.armor = int(st.get("armor", 0))
	u.move = int(st.get("move", 1))
	u.attack_range = int(st.get("range", 1))
	u.domain = str(st.get("domain", "land"))
	u.layer = rules.domain_layer(u.domain)
	u.can_capture = rules.domain_can_capture(u.domain)
	u.swim_deep = bool(st.get("swim_deep", false))
	u.actions = int(st.get("actions", rules.get_int(["combat", "ap"], 2)))
	u.max_moves = int(st.get("max_moves", rules.get_int(["combat", "max_moves_per_turn"], 1)))
	u.max_attacks = int(st.get("max_attacks", rules.get_int(["combat", "max_attacks_per_turn"], 1)))
	u.range_min = int(st.get("range_min", 1))
	u.indirect = str(st.get("los", "direct")) == "indirect"
	u.retaliates = bool(st.get("retaliates", true))
	u.reactions = rules.get_int(["combat", "reactions_per_round"], 1)
	u.can_land = bool(st.get("can_land", false))
	u.air_move = u.move
	u.landed_move = int(st.get("landed_move", u.move))
	u.targets.assign(st.get("targets", ["surface"]))
	u.detect = int(st.get("detect", 0))
	u.scorch = bool(st.get("scorch", false))
	u.fireproof = bool(st.get("fireproof", false))
	u.asset = asset if asset != "" else str(st.get("asset", ""))
	if not ResourceLoader.exists("res://" + u.asset) and st.has("fallback_asset"):
		u.asset = str(st["fallback_asset"])   # approved sprite not imported yet: draft stand-in
	units[u.id] = u
	return u


## Takes a destroyed unit off the board. Returns the log lines (empty unless announce is true or
## something special happened, such as a phoenix-line commander collapsing into an Ash Egg).
func _remove_unit(u: UnitState, announce: bool = false) -> Array[String]:
	var ev: Array[String] = []
	_clear_capture_by(u)
	units.erase(u.id)
	var s: Dictionary = players[u.owner].slot(u.reserve_slot_id) if (u.is_commander() or u.is_egg()) else {}
	if u.is_commander() and _can_rekindle(u, s):
		var egg: UnitState = _lay_egg(u, s)
		ev.append(_log("%s fell, and collapsed into a smouldering %s. It hatches again in %d of %s's turns unless the egg is destroyed." % [u.display_name, egg.display_name, egg_turns_left(egg), players[u.owner].label]))
		return ev
	# Creator 2026-12-15: only commanders (TERA mechs, Kaiju) leave a wreck or carcass.
	if u.is_commander() or u.is_egg() or not rules.get_bool(["remains", "commanders_only"], false):
		_leave_remains(u)
	if not s.is_empty():
		s["state"] = "destroyed"
	if announce:
		ev.append(_log("%s was destroyed." % u.display_name))
	return ev


# ------------------------------------------------------------------ Fire Kaiju (Ashwing Brood, v0.10.0)
# Scorch: Fire units set the hex they attack burning until their side's next turn. Burning hexes
# hurt enemy surface units that are not fireproof when they start their turn there or move in.
# Rekindle: a phoenix-line commander's first death leaves an Ash Egg that can hatch again.

func is_burning_for(cell: Vector2i, pi: int) -> bool:
	return burning.has(cell) and int(burning[cell]) != pi


## Burns u if it stands on a hex burning with enemy fire. Returns log lines (may destroy u).
func _burn_unit(u: UnitState, why: String) -> Array[String]:
	var ev: Array[String] = []
	if u.fireproof or u.layer != "surface" or not is_burning_for(u.cell, u.owner):
		return ev
	var dmg: int = rules.get_int(["fire", "scorch", "damage"], 2)
	u.hp -= dmg
	ev.append(_log("%s %s: %d burn damage." % [u.display_name, why, dmg]))
	if u.hp <= 0:
		ev.append_array(_remove_unit(u, true))
		ev.append_array(_check_defeat_all())
	return ev


func _can_rekindle(u: UnitState, slot: Dictionary) -> bool:
	if not bool(rules.kaiju_line(u.line).get("rekindle", false)) or slot.is_empty():
		return false
	return int(slot.get("rekindled", 0)) < rules.get_int(["fire", "rekindle", "uses_per_match"], 1)


func _lay_egg(u: UnitState, slot: Dictionary) -> UnitState:
	var rk: Dictionary = rules.get_value(["fire", "rekindle"], {})
	slot["rekindled"] = int(slot.get("rekindled", 0)) + 1
	var st: Dictionary = {"hp": int(rk.get("egg_hp", 10)), "attack": 0, "armor": int(rk.get("egg_armor", 0)), "move": 0, "range": 0, "actions": 0, "targets": [], "retaliates": false}
	var egg := _new_unit(u.owner, "egg", "ash_egg", "%s's %s" % [u.display_name, str(rk.get("egg_name", "Ash Egg"))], u.cell, st, str(rk.get("egg_asset", "")))
	egg.can_capture = false
	egg.fireproof = true
	egg.line = u.line
	egg.tier = u.tier
	egg.reserve_slot_id = u.reserve_slot_id
	egg.ap = 0
	egg.reactions = 0
	egg.hatch_turn = players[u.owner].own_turns + int(rk.get("hatch_own_turns", 2))
	return egg


## Own turns until an Ash Egg hatches (0 for anything else).
func egg_turns_left(u: UnitState) -> int:
	if not u.is_egg():
		return 0
	return maxi(1, u.hatch_turn - players[u.owner].own_turns)


func _hatch(egg: UnitState) -> String:
	var rk: Dictionary = rules.get_value(["fire", "rekindle"], {})
	var p: PlayerState = players[egg.owner]
	var slot: Dictionary = p.slot(egg.reserve_slot_id)
	var cell: Vector2i = egg.cell
	units.erase(egg.id)
	var stage: int = maxi(0, egg.tier - int(rk.get("stage_loss", 1)))
	var u := _spawn_commander(p, slot, cell, 0)
	var bonus: Dictionary = rules.get_value(["evolution", "kaiju_stage_bonus"], [])[stage] if stage < rules.get_value(["evolution", "kaiju_stage_bonus"], []).size() else {}
	u.max_hp += int(bonus.get("hp", 0))
	u.attack += int(bonus.get("attack", 0))
	u.armor += int(bonus.get("armor", 0))
	u.tier = stage
	u.asset = rules.kaiju_asset(u.line, stage)
	u.hp = maxi(1, int(ceil(u.max_hp * float(rk.get("hp_fraction", 0.5)))))
	return _log("%s hatched from the ashes at %s with %d HP!" % [u.display_name, tier_name(stage, egg.owner), u.hp])


func _node_name(n: NodeState) -> String:
	if n.is_hq:
		return "%s HQ" % str(rules.faction(players[n.home_player].faction).get("short", ""))
	if n.element == "city":
		return "city center (%s)" % n.id
	if n.element == "adaptive":
		return "gray node (%s)" % n.id
	return "%s node (%s)" % [n.element.capitalize(), n.id]


func _log(msg: String, private_to: int = -1) -> String:
	log_lines.append(msg)
	log_private.append(private_to)
	return msg


## The log lines player pi is allowed to read (hidden-unit details stay private).
func log_for(pi: int) -> Array[String]:
	var out: Array[String] = []
	for i in log_lines.size():
		if log_private[i] == -1 or log_private[i] == pi:
			out.append(log_lines[i])
	return out


# ------------------------------------------------------------------ save & resume (v0.11.0)
# The whole match is plain data: terrain, nodes, units, remains, fire, players, research, reserves,
# Kaiju stages, cities and the log. save_state() turns it into a Dictionary of Godot values
# (Vector2i keys and typed arrays included); scripts/core/save_game.gd writes it to disk with
# var_to_str so nothing is lost. The scenario is saved too, so a custom map edited later still
# resumes exactly as it was. Balance (prototype_rules.json) always comes from the current game files.

const SAVE_FORMAT: int = 1


static func _obj_props(o: Object) -> Dictionary:
	var d: Dictionary = {}
	for pr in o.get_property_list():
		if int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = o.get(pr["name"])
			d[pr["name"]] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	return d


static func _apply_props(o: Object, d: Dictionary) -> void:
	for pr in o.get_property_list():
		if not (int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or not d.has(pr["name"]):
			continue
		var cur: Variant = o.get(pr["name"])
		var v: Variant = d[pr["name"]]
		if cur is Array and v is Array:
			(cur as Array).assign(v)   # keeps the typed array the model declares
		elif typeof(cur) == typeof(v) or typeof(cur) == TYPE_NIL:
			o.set(pr["name"], v)
		elif (typeof(cur) == TYPE_INT and typeof(v) == TYPE_FLOAT) or (typeof(cur) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			o.set(pr["name"], v)


# ------------------------------------------------------------------ Lockdown test economy (v0.15-lab)
# ONI's 2026-12-15 direction (design_notes/LOCKDOWN_BATTLE_SPEC_v0_1.md). Only active when v2 has
# the section. Every number lives in data/lockdown_test.json and is PROVISIONAL.

func hq_name(pi: int) -> String:
	return str(v2.get("hq_names", {}).get(players[pi].faction, "HQ"))


## Units a node can support alive at once (Polytopia-style): base + 1 per upgrade level.
func node_cap(n: NodeState) -> int:
	var c: Dictionary = v2.get("node_cap", {})
	return int(c.get("base", 3)) + n.level * int(c.get("per_level", 1))


func node_units(n: NodeState) -> int:
	var c: int = 0
	for u in units.values():
		if u.home_node == n.id:
			c += 1
	return c


func node_upgrade_cost(n: NodeState) -> int:
	var costs: Array = v2.get("node_cap", {}).get("upgrade_costs", [])
	return int(costs[n.level]) if n.level < costs.size() else -1


func node_upgrade_error(node_id: String) -> String:
	if is_over():
		return "The battle is over."
	if not v2.has("node_cap"):
		return "Node upgrades are not part of this game."
	var n: NodeState = node_by_id(node_id)
	if n == null or n.is_hq or n.element == "city":
		return "Only production nodes can be upgraded."
	if n.owner != active:
		return "You must own this node."
	if n.level >= int(v2["node_cap"].get("max_level", 3)):
		return "This node is fully upgraded (%d units)." % node_cap(n)
	var cost: int = node_upgrade_cost(n)
	if cost < 0:
		return "No upgrade cost set."
	if players[active].resource < cost:
		return "Not enough %s (need %d, have %d)." % [resource_label(active), cost, players[active].resource]
	return ""


func cmd_node_upgrade(node_id: String) -> Dictionary:
	var err: String = node_upgrade_error(node_id)
	if err != "":
		return _fail(err)
	var n: NodeState = node_by_id(node_id)
	var cost: int = node_upgrade_cost(n)
	players[active].resource -= cost
	n.level += 1
	return {"ok": true, "error": "", "events": [_log("%s upgraded %s to level %d: it now supports %d units (%d %s)." % [players[active].label, _node_name(n), n.level, node_cap(n), cost, resource_label(active)])]}


## The Kaiju commander whose Evolution Biomass a unit's deeds feed: itself, or the nearest own commander.
func evo_commander_for(u: UnitState) -> UnitState:
	if u == null:
		return null
	if u.is_commander():
		return u
	var best: UnitState = null
	var bd: int = 9999
	for o in units.values():
		if o.owner == u.owner and o.is_commander():
			var d: int = Hex.distance(o.cell, u.cell)
			if d < bd:
				bd = d
				best = o
	return best


func _add_evo_bio(u: UnitState, amount: int, why: String) -> Array[String]:
	var c: UnitState = evo_commander_for(u)
	if c == null or amount <= 0:
		return []
	c.evo_bio += amount
	return [_log("%s gains +%d Evolution Biomass from %s (%d banked)." % [c.display_name, amount, why, c.evo_bio])]


## Kaiju kill rewards (call before the victim is removed, so its carcass knows it already paid).
func credit_kill(killer: UnitState, victim: UnitState) -> Array[String]:
	if not v2.has("evo_bio") or killer == null or victim == null or killer.owner == victim.owner:
		return []
	if players[killer.owner].faction != "kaiju":
		return []
	_paid_bodies[victim.id] = true
	var eb: Dictionary = v2["evo_bio"]
	var big: bool = victim.is_commander() or victim.is_egg()
	return _add_evo_bio(killer, int(eb.get("kill_commander" if big else "kill_unit", 3)), "killing %s" % victim.display_name)


## Kaiju commanders may devour an own support next to them (a sacrifice): no body is left.
func ally_devour_targets(u: UnitState) -> Array:
	var out: Array = []
	if u == null or not v2.has("evo_bio"):
		return out
	for o in units.values():
		if o.owner == u.owner and o.kind == "support" and Hex.distance(o.cell, u.cell) == 1:
			out.append(o)
	return out


func ally_devour_error(uid: int, tid: int) -> String:
	if is_over():
		return "The battle is over."
	if not v2.has("evo_bio"):
		return "Not part of this game."
	var u: UnitState = get_unit(uid)
	var t: UnitState = get_unit(tid)
	if u == null or t == null:
		return "No such unit."
	if u.owner != active:
		return "That unit belongs to the other side."
	if players[u.owner].faction != "kaiju" or not u.is_commander():
		return "Only Kaiju commanders devour their own kind."
	if u.status != "":
		return "This unit is busy."
	if t.owner != u.owner or t.kind != "support" or Hex.distance(t.cell, u.cell) != 1:
		return "Pick one of your own units next to it."
	if u.ap <= 0:
		return "No actions left."
	return ""


func cmd_devour_ally(uid: int, tid: int) -> Dictionary:
	var err: String = ally_devour_error(uid, tid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	var t: UnitState = get_unit(tid)
	_clear_capture_by(t)
	units.erase(t.id)
	u.ap -= 1
	var ev: Array[String] = [_log("%s devoured its own %s." % [u.display_name, t.display_name])]
	ev.append_array(_add_evo_bio(u, int(v2["evo_bio"].get("devour_ally", 2)), "the sacrifice"))
	return {"ok": true, "error": "", "events": ev}


## Gear a TERA wreck can teach when salvaged: a commander's loadout, a support's basic gear.
func _wreck_gear(u: UnitState) -> Array:
	if not v2.has("salvage") or players[u.owner].faction != "tera":
		return []
	var out: Array = []
	if u.is_commander():
		for k in u.loadout.keys():
			if str(u.loadout[k]) != "":
				out.append(str(u.loadout[k]))
	else:
		for lst in v2["salvage"].get("support_gear", {}).values():
			for it in lst:
				out.append(str(it))
	return out


func salvage_error(uid: int, rid: int) -> String:
	if not v2.has("salvage"):
		return "Not part of this game."
	var u: UnitState = get_unit(uid)
	var r: Dictionary = get_remains(rid)
	var err: String = _remains_common_error(u, r)
	if err != "":
		return err
	if players[u.owner].faction != "tera":
		return "Only TERA salvage gear."
	if str(r["kind"]) != "wreck":
		return "Only mech wrecks hold gear."
	var p: PlayerState = players[u.owner]
	for it in r.get("gear", []):
		if not (str(it) in p.salvaged) and not (str(it) in p.gear):
			return ""
	return "Nothing new to learn from this wreck."


func cmd_salvage(uid: int, rid: int) -> Dictionary:
	var err: String = salvage_error(uid, rid)
	if err != "":
		return _fail(err)
	var u: UnitState = get_unit(uid)
	var r: Dictionary = get_remains(rid)
	var p: PlayerState = players[u.owner]
	var names: Array[String] = []
	for it in r.get("gear", []):
		var s: String = str(it)
		if not (s in p.salvaged) and not (s in p.gear):
			p.salvaged.append(s)
			names.append(str(rules.arsenal_item(s).get("name", s)))
	remains.erase(r)
	u.ap -= 1
	return {"ok": true, "error": "", "events": [_log("%s salvaged the wreck of %s: %s can now be researched." % [u.display_name, str(r["name"]), ", ".join(names)])]}


func gear_research_cost() -> int:
	return int(v2.get("salvage", {}).get("research_cost", 6))


func gear_research_error(item_id: String) -> String:
	if is_over():
		return "The battle is over."
	var p: PlayerState = players[active]
	if item_id in p.gear:
		return "Already researched."
	if not (item_id in p.salvaged):
		return "Salvage a wreck that carried it first."
	if p.resource < gear_research_cost():
		return "Not enough %s (need %d, have %d)." % [resource_label(active), gear_research_cost(), p.resource]
	return ""


func cmd_gear_research(item_id: String) -> Dictionary:
	var err: String = gear_research_error(item_id)
	if err != "":
		return _fail(err)
	var p: PlayerState = players[active]
	p.resource -= gear_research_cost()
	p.salvaged.erase(item_id)
	p.gear.append(item_id)
	return {"ok": true, "error": "", "events": [_log("%s researched %s from salvage." % [p.label, str(rules.arsenal_item(item_id).get("name", item_id))])]}


func save_state() -> Dictionary:
	var nd: Array = []
	for n in nodes:
		nd.append(_obj_props(n))
	var ud: Array = []
	var ids: Array = units.keys()
	ids.sort()
	for k in ids:
		ud.append(_obj_props(units[k]))
	var pd: Array = []
	for p in players:
		pd.append(_obj_props(p))
	return {
		"format": SAVE_FORMAT,
		"scenario": rules.scenario.duplicate(true),
		"width": width, "height": height,
		"terrain": terrain.duplicate(),
		"nodes": nd, "units": ud, "players": pd,
		"remains": remains.duplicate(true),
		"burning": burning.duplicate(),
		"next_remains_id": next_remains_id,
		"active": active, "turn": turn,
		"winner": winner, "win_reason": win_reason,
		"log_lines": log_lines.duplicate(), "log_private": log_private.duplicate(),
		"next_unit_id": next_unit_id,
		"v2": v2.duplicate(true),
	}


## Restores a match from save_state(). p_rules supplies the balance; the saved scenario replaces its
## scenario. ai_players re-marks which sides the computer runs (the mode can change on load).
func load_state(p_rules: Rules, d: Dictionary, ai_players: Array = []) -> Dictionary:
	if int(d.get("format", 0)) != SAVE_FORMAT or not d.has("units") or not d.has("players"):
		return _fail("This save is from a different version of the game and cannot be opened.")
	rules = p_rules
	if d.get("scenario") is Dictionary and not (d["scenario"] as Dictionary).is_empty():
		rules.scenario = (d["scenario"] as Dictionary).duplicate(true)
	width = int(d.get("width", 0))
	height = int(d.get("height", 0))
	terrain = (d.get("terrain", {}) as Dictionary).duplicate()
	nodes.clear()
	for nd in d.get("nodes", []):
		var n := NodeState.new()
		_apply_props(n, nd)
		nodes.append(n)
	units.clear()
	for ud in d.get("units", []):
		var u := UnitState.new()
		_apply_props(u, ud)
		units[u.id] = u
	players.clear()
	for i in (d.get("players", []) as Array).size():
		var p := PlayerState.new()
		_apply_props(p, d["players"][i])
		p.is_ai = i in ai_players
		players.append(p)
	remains = (d.get("remains", []) as Array).duplicate(true)
	burning = (d.get("burning", {}) as Dictionary).duplicate()
	next_remains_id = int(d.get("next_remains_id", 1))
	active = int(d.get("active", 0))
	turn = int(d.get("turn", 0))
	winner = int(d.get("winner", -1))
	win_reason = str(d.get("win_reason", ""))
	log_lines.assign(d.get("log_lines", []))
	log_private.assign(d.get("log_private", []))
	next_unit_id = int(d.get("next_unit_id", 1))
	v2 = (d.get("v2", {}) as Dictionary).duplicate(true)
	return {"ok": true, "error": "", "events": []}


func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "events": []}


## Plain-data summary of the whole match (used by tests to prove failed commands change nothing).
func snapshot() -> String:
	var parts: Array[String] = ["a%d t%d w%d" % [active, turn, winner]]
	for p in players:
		parts.append("p%d r%d o%d i%d d%d %s %s" % [p.index, p.resource, p.own_turns, p.income_paid_turn, p.dp_spent, str(p.reserve), str(p.research)])
	for n in nodes:
		parts.append("n%s o%d pp%d pu%d u%d w%s t%s f%s b%s %s>%s@%d" % [n.id, n.owner, n.pending_player, n.pending_unit, n.production_used_turn, n.walls, n.turrets, n.fortress, n.fortress_built, n.element, n.converting_to, n.convert_ready])
	parts.append(str(remains))
	var bk: Array = burning.keys()
	bk.sort()
	parts.append("burn " + str(bk.map(func(c: Vector2i) -> String: return "%s:%d" % [str(c), int(burning[c])])))
	var tk: Array = terrain.keys()
	tk.sort()
	parts.append(str(tk.map(func(c: Vector2i) -> String: return str(terrain[c]))))
	var ids: Array = units.keys()
	ids.sort()
	for k in ids:
		var u: UnitState = units[k]
		parts.append("u%d %s o%d %s %s hp%d/%d at%d ar%d ap%d m%d a%d rv%d t%d %s%d>%d" % [u.id, u.def_id, u.owner, str(u.cell), u.layer, u.hp, u.max_hp, u.attack, u.armor, u.ap, u.moves_made, u.attacks_made, u.revealed_until, u.tier, u.status, u.status_target, u.status_ready] + " %s f%s s%s h%d %s%d" % [u.line, u.fireproof, u.scorch, u.hatch_turn, u.flat_move, u.tide_regen] + " " + str(u.loadout) + str(u.paint))
	return "\n".join(parts)

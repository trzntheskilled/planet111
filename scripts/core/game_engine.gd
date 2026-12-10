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
var players: Array[PlayerState] = []
var active: int = 0
var turn: int = 0                   # counts every player-turn started, from 1
var winner: int = -1
var win_reason: String = ""
var log_lines: Array[String] = []
var log_private: Array[int] = []    # per log line: -1 = everyone may read it, else only that player
var next_unit_id: int = 1


# ------------------------------------------------------------------ setup

## Builds the fixed Milestone A battle from data. ai_players lists player indexes run by the AI.
## presets lets tests override a faction's reserve formation.
func new_match(p_rules: Rules, ai_players: Array = [], presets: Dictionary = {}) -> Dictionary:
	rules = p_rules
	terrain.clear()
	nodes.clear()
	units.clear()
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
		n2.owner = int(nd.get("owner", -1))
		nodes.append(n2)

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
			"dp": dp,
			"cost": rules.reserve_cost(fid, cls),
			"affinity": str(s.get("affinity", "")),
			"state": "reserved",
		})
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
	var occ: UnitState = unit_at(n.cell)
	return occ != null and occ.owner != n.owner and occ.can_capture


func support_count(pi: int) -> int:
	var c: int = 0
	for u in units_of(pi):
		if u.kind == "support":
			c += 1
	return c


func commanders_on_map(pi: int) -> int:
	var c: int = 0
	for u in units_of(pi):
		if u.is_commander():
			c += 1
	return c


func resource_label(pi: int) -> String:
	return str(rules.faction(players[pi].faction).get("resource_label", "resource"))


func _fac_name(pi: int) -> String:
	return str(rules.faction(players[pi].faction).get("name", players[pi].faction))


func is_over() -> bool:
	return winner >= 0


## In-bounds cells the unit can reach this turn (cell -> steps).
## Terrain allowed depends on the unit's movement domain; units block others on the same layer.
func reachable(u: UnitState) -> Dictionary:
	var out: Dictionary = {}
	var frontier: Array[Vector2i] = [u.cell]
	var dist: Dictionary = {u.cell: 0}
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		var d: int = dist[cur]
		if d >= u.move:
			continue
		for nb in Hex.neighbors(cur):
			if dist.has(nb) or not in_bounds(nb):
				continue
			if not rules.can_enter(u.domain, terrain_at(nb)):
				continue
			if unit_at(nb, u.layer) != null:
				continue
			dist[nb] = d + 1
			out[nb] = d + 1
			frontier.append(nb)
	return out


func can_move(u: UnitState) -> bool:
	return u.ap > 0 and u.moves_made < rules.get_int(["combat", "max_moves_per_turn"], 1)


func can_attack(u: UnitState) -> bool:
	return u.ap > 0 and u.attacks_made < rules.get_int(["combat", "max_attacks_per_turn"], 1)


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
	if Hex.distance(u.cell, t.cell) > u.attack_range:
		return "Target is out of range."
	if not (t.layer in u.targets):
		match t.layer:
			"air":
				return "%s cannot hit flying units." % u.display_name
			"submerged":
				return "%s cannot hit submerged units." % u.display_name
			_:
				return "%s cannot hit surface units." % u.display_name
	if u.layer == "submerged" and rules.get_bool(["layers", "submerged_attackers_hit_naval_tiles_only"], true) \
			and not rules.is_naval(terrain_at(t.cell)):
		return "Submerged units can only strike targets on water tiles."
	return ""


func damage_preview(att: UnitState, def: UnitState) -> int:
	var cover: int = rules.terrain_cover(terrain_at(def.cell))
	return maxi(rules.get_int(["combat", "minimum_damage"], 1), att.attack - def.armor - cover)


func income_for(pi: int) -> int:
	var per: int = rules.get_int(["economy", "node_income"], 3)
	var total: int = 0
	for n in nodes:
		if n.owner != pi or is_contested(n):
			continue
		if n.is_hq:
			total += rules.get_int(["economy", "hq_income"], 0)
		else:
			total += per + research_income_bonus(pi, n.element)
	return total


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
	var domain: String = str(st.get("domain", "land"))
	if not rules.can_enter(domain, terrain_at(n.cell)):
		return "This unit needs a harbor or sea tile to launch."
	if support_count(active) >= rules.get_int(["deployment", "support_cap"], 8):
		return "Support cap reached."
	if n.production_used_turn == turn:
		return "This node already produced a unit this turn."
	var layer: String = rules.domain_layer(domain)
	if unit_at(n.cell, layer) != null:
		return "Node tile is occupied%s. Move the unit off the node first." % ("" if layer == "surface" else " (" + layer + " layer)")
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


func deploy_error(node_id: String, slot_id: String) -> String:
	if is_over():
		return "The battle is over."
	var p: PlayerState = players[active]
	var n: NodeState = node_by_id(node_id)
	if n == null:
		return "No such node."
	if n.is_hq:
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
	var ok_elem: bool = n.element in allowed or ("matching_affinity" in allowed and n.element == str(s["affinity"]))
	if not ok_elem:
		return "Needs an Earth node or a %s node." % str(s["affinity"]).capitalize()
	if n.production_used_turn == turn:
		return "This node already produced a unit this turn."
	if unit_at(n.cell) != null:
		return "Node tile is occupied. Move the unit off the node first."
	if p.resource < int(s["cost"]):
		return "Not enough %s (need %d, have %d)." % [resource_label(active), int(s["cost"]), p.resource]
	return ""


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
	var old: NodeState = node_at(u.cell)
	if old != null and old.pending_unit == u.id:
		old.clear_pending()
	u.cell = dest
	u.ap -= 1
	u.moves_made += 1
	var ev: Array[String] = []
	var n: NodeState = node_at(dest)
	if n != null and n.owner != active and u.can_capture and u.layer == "surface":
		n.pending_player = active
		n.pending_unit = u.id
		if n.owner >= 0:
			ev.append(_log("%s moved onto %s. It is contested and will be captured if held until %s's next turn." % [u.display_name, _node_name(n), players[active].label]))
		else:
			ev.append(_log("%s is occupying %s. Hold it until your next turn to capture it." % [u.display_name, _node_name(n)]))
	return {"ok": true, "error": "", "events": ev}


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
	if u.layer == "submerged":
		# Attacking gives the position away until the end of the enemy's next turn.
		u.revealed_until = turn + rules.get_int(["layers", "submerged_attack_reveals_turns"], 1)
	ev.append(_log("%s hit %s for %d damage." % [u.display_name, t.display_name, dmg]))
	if t.hp <= 0:
		_remove_unit(t)
		ev.append(_log("%s was destroyed." % t.display_name))
		ev.append_array(_check_defeat_all())
	return {"ok": true, "error": "", "events": ev}


func cmd_recruit(node_id: String, unit_id: String) -> Dictionary:
	var err: String = recruit_error(node_id, unit_id)
	if err != "":
		return _fail(err)
	var p: PlayerState = players[active]
	var n: NodeState = node_by_id(node_id)
	var entry: Dictionary = rules.catalog_entry(n.element, p.faction, unit_id)
	var st: Dictionary = rules.support_stats(unit_id)
	p.resource -= int(entry["cost"])
	n.production_used_turn = turn
	var u := _new_unit(active, "support", unit_id, str(entry["name"]), n.cell, st)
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
		var occ: UnitState = unit_at(n.cell)
		if occ == null or occ.id != n.pending_unit or occ.owner != active:
			n.clear_pending()
			continue
		var prev: int = n.owner
		n.owner = active
		n.clear_pending()
		if n.is_hq:
			ev.append(_log("%s captured the enemy HQ!" % occ.display_name))
			_set_winner(active, "%s captured %s's HQ." % [p.label, players[prev].label])
			return ev
		ev.append(_log("%s captured %s." % [p.label, _node_name(n)]))

	# 2. Income, once per own turn, from owned, uncontested nodes.
	var first_turn_skip: bool = p.own_turns == 1 and not rules.get_bool(["starting", "income_on_first_turn"], false)
	if not first_turn_skip:
		var inc: int = _pay_income(p)
		ev.append(_log("%s gained %d %s from nodes." % [p.label, inc, resource_label(active)]))

	# 3. Refresh this side's units.
	var ap: int = rules.get_int(["combat", "ap"], 2)
	for u in units_of(active):
		u.ap = ap
		u.moves_made = 0
		u.attacks_made = 0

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
	var u := _new_unit(p.index, "commander", def_id, str(slot["name"]), cell, st, asset)
	u.reserve_slot_id = str(slot["id"])
	u.ap = ap
	slot["state"] = "active"
	return u


func _spawn_scout(p: PlayerState, cell: Vector2i) -> UnitState:
	var st: Dictionary = rules.get_value(["definitions", "scout"], {})
	var sd: Dictionary = rules.scenario.get("scouts", {}).get(p.faction, {})
	var u := _new_unit(p.index, "scout", "scout", str(sd.get("name", "Scout")), cell, st, str(sd.get("asset", "")))
	u.ap = rules.get_int(["combat", "ap"], 2)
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
	u.targets.assign(st.get("targets", ["surface"]))
	u.detect = int(st.get("detect", 0))
	u.asset = asset if asset != "" else str(st.get("asset", ""))
	units[u.id] = u
	return u


func _remove_unit(u: UnitState) -> void:
	var n: NodeState = node_at(u.cell)
	if n != null and n.pending_unit == u.id:
		n.clear_pending()
	if u.is_commander():
		var s: Dictionary = players[u.owner].slot(u.reserve_slot_id)
		if not s.is_empty():
			s["state"] = "destroyed"
	units.erase(u.id)


func _node_name(n: NodeState) -> String:
	if n.is_hq:
		return "%s HQ" % str(rules.faction(players[n.home_player].faction).get("short", ""))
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


func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "events": []}


## Plain-data summary of the whole match (used by tests to prove failed commands change nothing).
func snapshot() -> String:
	var parts: Array[String] = ["a%d t%d w%d" % [active, turn, winner]]
	for p in players:
		parts.append("p%d r%d o%d i%d %s %s" % [p.index, p.resource, p.own_turns, p.income_paid_turn, str(p.reserve), str(p.research)])
	for n in nodes:
		parts.append("n%s o%d pp%d pu%d u%d" % [n.id, n.owner, n.pending_player, n.pending_unit, n.production_used_turn])
	var ids: Array = units.keys()
	ids.sort()
	for k in ids:
		var u: UnitState = units[k]
		parts.append("u%d %s o%d %s %s hp%d ap%d m%d a%d rv%d" % [u.id, u.def_id, u.owner, str(u.cell), u.layer, u.hp, u.ap, u.moves_made, u.attacks_made, u.revealed_until])
	return "\n".join(parts)

extends RefCounted
## LOCKDOWN TEST (v0.15-lab, 2026-12-15). ONI's combat direction after Combat Lab A/B/C:
## an attack that involves a commander makes Containment Pylons (placeholder name) slam down in a
## hexagon around the defender. Every unit inside is locked in. The sides take alternating rounds;
## each locked unit may step a little inside the ring and use one move from its list (range 1-3).
## A side may RETREAT: it leaves one rearguard, and the others get out once the rearguard has
## survived one enemy round. The fight happens on the real map hexes, so its damage stays.
## Move lists grow with Stage / Mk, and gear (TERA) or mutations (Kaiju) add moves.
## Everything is data in data/lockdown_test.json and is PROVISIONAL.

const Rules = preload("res://scripts/core/rules.gd")
const Hex = preload("res://scripts/core/hex.gd")

const DATA_PATH: String = "res://data/lockdown_test.json"

var data: Dictionary = {}
var game: RefCounted = null
var looks: Dictionary = {}          # Kaiju chamber looks by line (mutation moves)
var fight: Dictionary = {}          # the running lockdown, {} when none
var cooldowns: Dictionary = {}      # unit id -> {move id: clock value when ready}
var guard: Dictionary = {}          # unit id -> armour added by a guard move
var clock: int = 0                  # side-rounds played in all lockdowns (cooldowns)
var picked: Dictionary = {}         # unit id -> move id picked in the panel


static func load_data() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func _init(p_looks: Dictionary = {}) -> void:
	data = load_data()
	looks = p_looks


func ring_cfg(key: String, def: Variant) -> Variant:
	return data.get("ring", {}).get(key, def)


## Starts a normal match on the test map with the test economy switched on.
func start(g: RefCounted, ai_players: Array = []) -> Dictionary:
	game = g
	fight = {}
	cooldowns.clear()
	guard.clear()
	picked.clear()
	clock = 0
	var r: Dictionary = g.new_match(Rules.load_scenario_id(str(data.get("scenario", "standard"))), ai_players, {})
	if not r["ok"]:
		return r
	attach(g)
	return r


## Switches the test rules on for a match that was just created (any map, any presets).
func attach(g: RefCounted) -> void:
	game = g
	g.v2 = (data.get("economy", {}) as Dictionary).duplicate(true)
	g.log_lines.append("LOCKDOWN TEST: attacks with a commander start a lockdown battle. All numbers provisional.")
	g.log_private.append(-1)


# ------------------------------------------------------------------ ring

func active() -> bool:
	return not fight.is_empty()


## Does this attack start a lockdown? (default: only when a commander is involved)
func should_lock(att: RefCounted, def: RefCounted) -> bool:
	if active() or att == null or def == null:
		return false
	if str(ring_cfg("trigger", "commander")) == "commander":
		return att.is_commander() or def.is_commander()
	return true


func in_ring(c: Vector2i) -> bool:
	return active() and fight["cells"].has(c)


func is_locked(u: RefCounted) -> bool:
	return u != null and active() and int(u.id) in fight["units"] and game.units.has(u.id)


func locked(side: int = -1) -> Array:
	var out: Array = []
	if not active():
		return out
	for uid in fight["units"]:
		var u = game.get_unit(int(uid))
		if u != null and (side < 0 or u.owner == side):
			out.append(u)
	return out


func withdrawing(u: RefCounted) -> bool:
	return active() and int(u.id) in fight["withdrawing"].get(u.owner, [])


## Pylons down: lock every unit inside the hexagon around the defender (the attacker always).
func begin(att: RefCounted, def: RefCounted) -> Dictionary:
	if active():
		return {"ok": false, "error": "A lockdown is already running.", "events": []}
	var rad: int = int(ring_cfg("radius", 3))
	var cells: Dictionary = {}
	for c in game.terrain.keys():
		if Hex.distance(c, def.cell) <= rad:
			cells[c] = true
	cells[att.cell] = true
	var ids: Array = []
	for u in game.units.values():
		if not cells.has(u.cell) or u.status != "" or u.is_egg():
			continue
		if u != att and u != def and u.lockdown_turn == game.turn:
			continue   # already fought in a lockdown this turn: no second one
		ids.append(u.id)
		u.lockdown_turn = game.turn
	fight = {
		"center": def.cell, "radius": rad, "cells": cells, "units": ids,
		"attacker": att.owner, "side": att.owner, "round": 1,
		"first_target": def.id, "first_attacker": att.id,
		"acted": {}, "withdrawing": {}, "rearguard": {}, "outcome": "",
	}
	var name: String = str(ring_cfg("name", "Containment Pylons"))
	var ev: Array[String] = [game._log("%s slam down around %s: %d units are locked in (%s vs %s)." % [name, def.display_name, ids.size(), _side_name(att.owner), _side_name(def.owner)])]
	return {"ok": true, "error": "", "events": ev}


func _side_name(pi: int) -> String:
	return game.players[pi].label


func max_rounds() -> int:
	return int(ring_cfg("max_rounds", 4))


# ------------------------------------------------------------------ moves

func move_key(u: RefCounted) -> String:
	if u.line != "":
		return u.line
	var sl: Dictionary = game.players[u.owner].slot(u.reserve_slot_id)
	return game.rules.mech_frame(str(sl.get("cls", "medium")), str(sl.get("frame", "")))


## Gear item ids a TERA commander can use: its loadout plus gear researched from salvage.
func gear_of(u: RefCounted) -> Array:
	var out: Array = []
	for k in u.loadout.keys():
		if str(u.loadout[k]) != "":
			out.append(str(u.loadout[k]))
	for it in game.players[u.owner].gear:
		if not (str(it) in out):
			out.append(str(it))
	return out


## Move list: commanders 3 / 4 / 5 by Stage or Mk, plus gear or mutation moves; grunts 2.
func moves_for(u: RefCounted) -> Array:
	if u == null:
		return []
	var fac: String = game.players[u.owner].faction
	if not u.is_commander():
		return data.get("grunt", {}).get(fac, [])
	var all: Array = data.get("moves", {}).get(move_key(u), data.get("moves", {}).get(fac, []))
	var per: Array = data.get("moves_per_tier", [3, 4, 5])
	var out: Array = all.slice(0, int(per[clampi(u.tier, 0, per.size() - 1)]))
	var extra: Array = []
	if fac == "tera":
		var slots: Dictionary = {}
		for it in gear_of(u):
			var idef: Dictionary = game.rules.arsenal_item(it)
			slots["melee" if str(idef.get("kind", "")) == "melee" else str(idef.get("slot", ""))] = true
		for s in ["rifle", "melee", "shield", "backpack", "shoulder"]:
			if slots.has(s) and data.get("gear_moves", {}).has(s):
				extra.append(data["gear_moves"][s])
	else:
		var lk: Dictionary = looks.get(u.line, {})
		for k in ["horns", "spikes", "scars"]:
			var v: String = str(lk.get(k, ""))
			if v != "" and v != "0" and v != "off" and data.get("mutation_moves", {}).has(k):
				extra.append(data["mutation_moves"][k])
	for m in extra:
		var dup: bool = false
		for o in out:
			if str(o["id"]) == str(m["id"]):
				dup = true
		if not dup:
			out.append(m)
	return out


func move_def(u: RefCounted, move_id: String) -> Dictionary:
	for m in moves_for(u):
		if str(m["id"]) == move_id:
			return m
	return {}


func move_range(u: RefCounted, mv: Dictionary) -> Array:
	var rg: Variant = mv.get("range", [1, 1])
	if str(rg) == "unit":
		return [u.range_min, u.attack_range]
	return rg


func is_self(mv: Dictionary) -> bool:
	return mv.has("guard")


## Own rounds until the move is ready again (0 = ready).
func turns_left(u: RefCounted, move_id: String) -> int:
	var ready: int = int(cooldowns.get(u.id, {}).get(move_id, 0))
	return maxi(0, int(ceil(float(ready - clock) / 2.0)))


func _acted(u: RefCounted) -> Dictionary:
	if not fight["acted"].has(u.id):
		fight["acted"][u.id] = {"step": false, "move": false}
	return fight["acted"][u.id]


func can_act(u: RefCounted) -> bool:
	return is_locked(u) and u.owner == int(fight["side"]) and not withdrawing(u) and not (_acted(u)["move"] and _acted(u)["step"])


## Hexes this unit may step to this round: up to "step" hexes, inside the ring, free hexes only.
func step_cells(u: RefCounted) -> Dictionary:
	var out: Dictionary = {}
	if not can_act(u) or _acted(u)["step"] or _acted(u)["move"]:
		return out
	var steps: int = mini(int(ring_cfg("step", 2)), u.move)
	var best: Dictionary = {u.cell: 0}
	var frontier: Array = [u.cell]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_front()
		if int(best[c]) >= steps:
			continue
		for d in Hex.DIRECTIONS:
			var n: Vector2i = c + d
			if best.has(n) or not in_ring(n) or not game.in_bounds(n):
				continue
			if game.rules.move_cost(u.domain, game.terrain_at(n), u.swim_deep) <= 0:
				continue
			if not game._can_pass(u, n):
				continue
			best[n] = int(best[c]) + 1
			frontier.append(n)
	for c in best.keys():
		if c != u.cell and game._can_end(u, c):
			out[c] = best[c]
	return out


func cmd_step(uid: int, cell: Vector2i) -> Dictionary:
	var u = game.get_unit(uid)
	if u == null or not step_cells(u).has(cell):
		return {"ok": false, "error": "It cannot step there (inside the ring, %d hexes)." % int(ring_cfg("step", 2)), "events": []}
	game._clear_capture_by(u)
	u.cell = cell
	_acted(u)["step"] = true
	return {"ok": true, "error": "", "events": []}


func _enemy_at(u: RefCounted, cell: Vector2i) -> RefCounted:
	for o in game.units_at(cell):
		if o.owner != u.owner and is_locked(o):
			return o
	return null


func burst_victims(u: RefCounted, mv: Dictionary) -> Array:
	var out: Array = []
	for o in locked():
		if o.owner != u.owner and Hex.distance(o.cell, u.cell) <= int(mv.get("burst", 1)) and o.layer in u.targets:
			out.append(o)
	return out


func _dash_cell(u: RefCounted, target: Vector2i) -> Vector2i:
	var best := Vector2i(-999, -999)
	var bd: int = 999
	for d in Hex.DIRECTIONS:
		var c: Vector2i = target + d
		if not in_ring(c) or (c != u.cell and not game._can_end(u, c)):
			continue
		if game.rules.move_cost(u.domain, game.terrain_at(c), u.swim_deep) <= 0:
			continue
		var dist: int = Hex.distance(u.cell, c)
		if dist < bd:
			bd = dist
			best = c
	return best


func move_damage(att: RefCounted, def: RefCounted, mv: Dictionary, key: String = "power") -> int:
	var base: int = game.damage_preview(att, def) + int(mv.get(key, 0))
	if int(mv.get("rage", 0)) > 0:
		base += int((att.max_hp - att.hp) / int(mv["rage"]))
	return maxi(game.rules.get_int(["combat", "minimum_damage"], 1), base)


func move_error(u: RefCounted, mv: Dictionary, cell: Vector2i) -> String:
	if not active():
		return "No lockdown is running."
	if mv.is_empty():
		return "Unknown move."
	if not is_locked(u):
		return "That unit is not in the ring."
	if u.owner != int(fight["side"]):
		return "It is the other side's round."
	if withdrawing(u):
		return "It is withdrawing."
	if _acted(u)["move"]:
		return "%s already used a move this round." % u.display_name
	if turns_left(u, str(mv["id"])) > 0:
		return "%s is recharging (%d rounds)." % [mv["name"], turns_left(u, str(mv["id"]))]
	if is_self(mv):
		return ""
	if mv.has("burst"):
		return "" if not burst_victims(u, mv).is_empty() else "No enemies around %s." % u.display_name
	var t: RefCounted = _enemy_at(u, cell)
	if t == null:
		return "No locked enemy there."
	var d: int = Hex.distance(u.cell, t.cell)
	var rg: Array = move_range(u, mv)
	if d < int(rg[0]) or d > int(rg[1]):
		return "Out of range for %s (range %d-%d)." % [mv["name"], int(rg[0]), int(rg[1])]
	if not (t.layer in u.targets):
		return "%s cannot reach that layer." % u.display_name
	if not bool(mv.get("dash", false)) and not u.indirect and not game.has_line_of_sight(u.cell, t.cell):
		return "No line of sight."
	if bool(mv.get("dash", false)) and _dash_cell(u, t.cell) == Vector2i(-999, -999):
		return "No room to land next to the target."
	return ""


## Cells the move can be aimed at -> damage preview (0 for a self move).
func targets_for(u: RefCounted, mv: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if mv.is_empty():
		return out
	if is_self(mv):
		if move_error(u, mv, u.cell) == "":
			out[u.cell] = 0
		return out
	if mv.has("burst"):
		if move_error(u, mv, u.cell) == "":
			for o in burst_victims(u, mv):
				out[o.cell] = move_damage(u, o, mv)
		return out
	for o in locked():
		if o.owner != u.owner and move_error(u, mv, o.cell) == "":
			out[o.cell] = move_damage(u, o, mv)
	return out


## The move the panel has picked for u, else its first ready one.
func current_move(u: RefCounted) -> String:
	var pk: String = str(picked.get(u.id, ""))
	if pk != "" and not move_def(u, pk).is_empty() and turns_left(u, pk) == 0:
		return pk
	for mv in moves_for(u):
		if turns_left(u, str(mv["id"])) == 0 and not is_self(mv):
			return str(mv["id"])
	return ""


func use_move(uid: int, move_id: String, cell: Vector2i) -> Dictionary:
	var u = game.get_unit(uid)
	if u == null:
		return {"ok": false, "error": "No such unit.", "events": []}
	var mv: Dictionary = move_def(u, move_id)
	var err: String = move_error(u, mv, cell)
	if err != "":
		return {"ok": false, "error": err, "events": []}
	var ev: Array[String] = []
	var hits: Array = []
	var from: Vector2i = u.cell
	var cd: int = int(mv.get("cooldown", 0))
	if cd > 0:
		if not cooldowns.has(u.id):
			cooldowns[u.id] = {}
		cooldowns[u.id][str(mv["id"])] = clock + cd * 2
	_acted(u)["move"] = true
	_acted(u)["step"] = true
	ev.append(game._log("%s used %s!" % [u.display_name, mv["name"]]))
	if is_self(mv):
		var g: int = int(mv.get("guard", 0))
		u.armor += g
		guard[u.id] = int(guard.get(u.id, 0)) + g
		ev.append(game._log("%s braces: +%d armour until its side's next round." % [u.display_name, g]))
		return {"ok": true, "error": "", "events": ev, "hits": hits, "from": from, "name": str(mv["name"]), "user": u.display_name}
	var victims: Array = []
	if mv.has("burst"):
		for o in burst_victims(u, mv):
			victims.append([o, move_damage(u, o, mv)])
	else:
		var t: RefCounted = _enemy_at(u, cell)
		if bool(mv.get("dash", false)):
			var dc: Vector2i = _dash_cell(u, t.cell)
			if dc != u.cell:
				game._clear_capture_by(u)
				u.cell = dc
		victims.append([t, move_damage(u, t, mv)])
		if mv.has("splash"):
			for o in locked():
				if o.owner != u.owner and o != t and Hex.distance(o.cell, t.cell) <= int(mv["splash"]) and o.layer in u.targets:
					victims.append([o, move_damage(u, o, mv, "splash_power")])
	if not victims.is_empty():
		var growth:=preload("res://scripts/core/oni.gd").advance(u)
		if growth!="": ev.append(game._log(growth))
	for v in victims:
		var t: RefCounted = v[0]
		var dmg: int = int(v[1])
		t.hp -= dmg
		hits.append({"cell": t.cell, "dmg": dmg, "uid": t.id})
		ev.append(game._log("%s took %d damage." % [t.display_name, dmg]))
		var t_cell: Vector2i = t.cell
		if t.hp <= 0:
			ev.append_array(game.credit_kill(u, t))
			ev.append_array(game._remove_unit(t, true))
		if bool(mv.get("scorch", false)) and game.terrain.has(t_cell):
			game.burning[t_cell] = u.owner
	ev.append_array(game._check_defeat_all())
	return {"ok": true, "error": "", "events": ev, "hits": hits, "from": from, "name": str(mv["name"]), "user": u.display_name}


# ------------------------------------------------------------------ retreat

func retreat_error(side: int, rear_uid: int) -> String:
	if not active():
		return "No lockdown is running."
	if side != int(fight["side"]):
		return "Retreat on your own round."
	if fight["rearguard"].has(side):
		return "Already retreating."
	var mine: Array = locked(side)
	var rear = game.get_unit(rear_uid)
	if rear == null or not (rear in mine):
		return "Pick the unit that stays behind as rearguard first."
	if mine.size() < 2 and not bool(ring_cfg("lone_retreat", false)):
		return "A lone unit cannot retreat: someone has to hold the line."
	return ""


## The others withdraw once the rearguard has survived one enemy round.
func retreat(side: int, rear_uid: int) -> Dictionary:
	var err: String = retreat_error(side, rear_uid)
	if err != "":
		return {"ok": false, "error": err, "events": []}
	var out: Array = []
	for u in locked(side):
		if u.id != rear_uid:
			out.append(u.id)
	fight["withdrawing"][side] = out
	fight["rearguard"][side] = rear_uid
	var rear = game.get_unit(rear_uid)
	return {"ok": true, "error": "", "events": [game._log("%s orders a retreat: %s stays behind as rearguard. The others get out if it survives the next enemy round." % [_side_name(side), rear.display_name])]}


## Free hex just outside the ring for a withdrawing unit, nearest to it.
func exit_cell(u: RefCounted) -> Vector2i:
	var best := Vector2i(-999, -999)
	var bd: int = 9999
	var rad: int = int(fight["radius"])
	for c in game.terrain.keys():
		var dc: int = Hex.distance(c, fight["center"])
		if dc <= rad or dc > rad + 3 or fight["cells"].has(c):
			continue
		if game.unit_at(c, u.layer) != null or not game._can_end(u, c):
			continue
		if game.rules.move_cost(u.domain, game.terrain_at(c), u.swim_deep) <= 0:
			continue
		var d: int = Hex.distance(c, u.cell) * 10 + dc
		if d < bd:
			bd = d
			best = c
	return best


func _release(side: int) -> Array[String]:
	var ev: Array[String] = []
	for uid in fight["withdrawing"].get(side, []):
		var u = game.get_unit(int(uid))
		if u == null:
			continue
		var c: Vector2i = exit_cell(u)
		if c.x == -999:
			ev.append(game._log("%s found no way out of the ring." % u.display_name))
			continue
		game._clear_capture_by(u)
		u.cell = c
		fight["units"].erase(u.id)
		ev.append(game._log("%s withdrew from the ring." % u.display_name))
	fight["withdrawing"].erase(side)
	return ev


# ------------------------------------------------------------------ rounds

## Ends the acting side's round. Returns {events, over}.
func end_side() -> Dictionary:
	var ev: Array[String] = []
	var ended: int = int(fight["side"])
	# A rearguard that survived this enemy round lets the others out.
	for s in fight["rearguard"].keys():
		if int(s) != ended and fight["withdrawing"].has(s):
			if game.units.has(int(fight["rearguard"][s])):
				ev.append_array(_release(int(s)))
			else:
				fight["withdrawing"].erase(s)
				ev.append(game._log("The rearguard fell: the retreat failed and the others are still locked in."))
	clock += 1
	var nxt: int = 1 - ended
	fight["side"] = nxt
	if nxt == int(fight["attacker"]):
		fight["round"] = int(fight["round"]) + 1
	fight["acted"] = {}
	for uid in guard.keys():
		var u = game.get_unit(int(uid))
		if u != null and u.owner == nxt:
			u.armor -= int(guard[uid])
			guard.erase(uid)
	var why: String = end_reason()
	return {"events": ev, "over": why != ""}


func end_reason() -> String:
	if not active():
		return ""
	if game.is_over():
		return "The battle is over."
	var a: int = 0
	var d: int = 0
	for u in locked():
		if u.owner == int(fight["attacker"]):
			a += 1
		else:
			d += 1
	if a == 0 or d == 0:
		var gone: int = int(fight["attacker"]) if a == 0 else 1 - int(fight["attacker"])
		return "%s has no one left in the ring." % _side_name(gone)
	if int(fight["round"]) > max_rounds():
		return "The pylons power down after %d rounds." % max_rounds()
	return ""


## Pylons up. The attacking side's units that fought are spent for this turn.
func finish() -> Array[String]:
	var ev: Array[String] = []
	if not active():
		return ev
	var why: String = end_reason()
	for uid in guard.keys():
		var u = game.get_unit(int(uid))
		if u != null:
			u.armor -= int(guard[uid])
	guard.clear()
	if bool(ring_cfg("spend_actions", true)):
		for u in locked(game.active):
			u.ap = 0
	ev.append(game._log("LOCKDOWN OVER: %s" % (why if why != "" else "the pylons lift.")))
	fight = {}
	return ev


# ------------------------------------------------------------------ computer

func _ai_best(u: RefCounted) -> Dictionary:
	var best: Dictionary = {}
	for mv in moves_for(u):
		var ts: Dictionary = targets_for(u, mv)
		if ts.is_empty():
			continue
		if is_self(mv):
			var near: int = 0
			for o in locked():
				if o.owner != u.owner and Hex.distance(o.cell, u.cell) <= 2:
					near += 1
			var sc0: float = 1.5 * near if u.hp * 2 < u.max_hp else 0.5 * near
			if best.is_empty() or sc0 > float(best["score"]):
				best = {"move": str(mv["id"]), "cell": u.cell, "score": sc0}
			continue
		if mv.has("burst"):
			var tot: float = 0.0
			for c in ts.keys():
				tot += float(ts[c])
			if best.is_empty() or tot > float(best["score"]):
				best = {"move": str(mv["id"]), "cell": u.cell, "score": tot}
			continue
		for c in ts.keys():
			var t: RefCounted = _enemy_at(u, c)
			var sc: float = float(ts[c]) + (100.0 if int(ts[c]) >= t.hp else 0.0) + (20.0 if t.is_commander() else 0.0)
			if best.is_empty() or sc > float(best["score"]):
				best = {"move": str(mv["id"]), "cell": c, "score": sc}
	return best


## The computer's plan for one unit: {step: cell or (-999,-999), move, cell}.
func ai_plan(u: RefCounted) -> Dictionary:
	var none := Vector2i(-999, -999)
	var here: Dictionary = _ai_best(u)
	var plan: Dictionary = {"step": none, "move": str(here.get("move", "")), "cell": here.get("cell", none), "score": float(here.get("score", -1.0))}
	var home: Vector2i = u.cell
	var steps: Dictionary = step_cells(u)
	var nearest: Vector2i = none
	var nd: int = 9999
	for c in steps.keys():
		u.cell = c
		var b: Dictionary = _ai_best(u)
		var md: int = 9999
		for o in locked():
			if o.owner != u.owner:
				md = mini(md, Hex.distance(c, o.cell))
		u.cell = home
		if not b.is_empty() and float(b["score"]) > float(plan["score"]) + 0.5:
			plan = {"step": c, "move": str(b["move"]), "cell": b["cell"], "score": float(b["score"])}
		if md < nd:
			nd = md
			nearest = c
	if str(plan["move"]) == "" and nearest != none:
		plan["step"] = nearest
	return plan


## Should the computer's side retreat? When its locked HP is under a third of the enemy's.
func ai_retreat_pick(side: int) -> int:
	if fight["rearguard"].has(side):
		return -1
	var mine: Array = locked(side)
	if mine.size() < 2:
		return -1
	var my_hp: int = 0
	var their_hp: int = 0
	for u in locked():
		if u.owner == side:
			my_hp += u.hp
		else:
			their_hp += u.hp
	if my_hp * 3 >= their_hp:
		return -1
	var rear = null
	for u in mine:
		if not u.is_commander() and (rear == null or u.hp > rear.hp):
			rear = u
	return rear.id if rear != null else -1

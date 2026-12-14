extends RefCounted
## COMBAT LAB (experiment, 2026-12-14). The creator picked "Readability fix, then test all 3":
## one small map where the same fight (Ashwing Stage III + 2 Fire supports vs Atlas Mk III + 2 TERA
## supports) can be played in three combat styles, to feel which one the game should use:
##   A  today's combat (the normal rules, untouched): the control.
##   B  map combat with Pokemon-style moves: commanders pick one of 4 moves (range, power, cooldown,
##      effects), the camera focuses on the clash, allies next to the target add a support bonus.
##   C  a separate turn-based encounter screen: attacker and defender, plus allies next to each,
##      take turns choosing moves; the result is written back to the map.
## Everything is data in data/combat_lab.json and is PROVISIONAL. The lab never changes the main
## rules engine: it calls the engine's own helpers (damage_preview, _remove_unit...).

const Rules = preload("res://scripts/core/rules.gd")
const Hex = preload("res://scripts/core/hex.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")

const DATA_PATH: String = "res://data/combat_lab.json"
const STYLES: Dictionary = {
	"A": "Today's combat",
	"B": "Map moves",
	"C": "Encounter screen",
}

var style: String = "A"
var data: Dictionary = {}
var game: RefCounted = null
var cooldowns: Dictionary = {}     # unit id -> {move id: game.turn when it is ready again}
var picked: Dictionary = {}        # unit id -> move id chosen in the moves panel (style B)


static func load_data() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


## The lab's rules: the normal prototype rules with the lab scenario.
static func lab_rules() -> Rules:
	var r: Rules = Rules.load_scenario_id("standard")
	r.scenario = r.load_scenario(str(load_data().get("scenario", "res://data/combat_lab_scenario.json")))
	return r


func _init(p_style: String = "A") -> void:
	style = p_style if STYLES.has(p_style) else "A"
	data = load_data()


## Starts the lab match in g: commanders at Stage III / Mk III, plus two supports each.
func start(g: RefCounted, ai_players: Array = []) -> Dictionary:
	game = g
	cooldowns.clear()
	picked.clear()
	var r: Dictionary = g.new_match(lab_rules(), ai_players, {})
	if not r["ok"]:
		return r
	var tier: int = int(data.get("commander_tier", 2))
	for u in g.units.values():
		if u.is_commander():
			for t in range(u.tier + 1, tier + 1):
				u.saved_armor = u.armor
				u.status_target = t
				g._finish_upgrade(u)
			u.hp = u.max_hp
	var sup: Dictionary = data.get("supports", {})
	for pk in sup.keys():
		for s in sup[pk]:
			var cell: Vector2i = Hex.offset_to_axial(int(s["cell"][0]), int(s["cell"][1]))
			var st: Dictionary = g.rules.support_stats(str(s["id"]))
			var nu = g._new_unit(int(pk), "support", str(s["id"]), _catalog_name(g, str(s["id"])), cell, st)
			nu.ap = nu.actions if int(pk) == g.active else 0
	g.log_lines.append("COMBAT LAB, style %s: %s." % [style, STYLES[style]])
	g.log_private.append(-1)
	return r


static func _catalog_name(g: RefCounted, id: String) -> String:
	for el in g.rules.get_value(["catalog"], {}).values():
		if el is Dictionary:
			for side in el.values():
				if side is Array:
					for e in side:
						if e is Dictionary and str(e.get("id", "")) == id:
							return str(e.get("name", id))
	return id


# ------------------------------------------------------------------ moves

## Move list key of a unit: Kaiju commanders by line, TERA commanders by mech line ("atlas").
func move_key(u: RefCounted) -> String:
	if u == null or not u.is_commander():
		return ""
	if u.line != "":
		return u.line
	var sl: Dictionary = game.players[u.owner].slot(u.reserve_slot_id)
	return game.rules.mech_frame(str(sl.get("cls", "medium")), str(sl.get("frame", "")))


## The moves a unit knows (commanders: 2 / 3 / 4 by stage or Mk). Supports have none: they keep
## their one basic attack.
func moves_for(u: RefCounted) -> Array:
	var all: Array = data.get("moves", {}).get(move_key(u), [])
	if all.is_empty():
		return []
	var per: Array = data.get("moves_per_tier", [2, 3, 4])
	var n: int = int(per[clampi(u.tier, 0, per.size() - 1)])
	return all.slice(0, n)


func move_def(u: RefCounted, move_id: String) -> Dictionary:
	for m in moves_for(u):
		if str(m["id"]) == move_id:
			return m
	return {}


## Own turns until the move can be used again (0 = ready).
func turns_left(u: RefCounted, move_id: String) -> int:
	var ready: int = int(cooldowns.get(u.id, {}).get(move_id, 0))
	return maxi(0, int(ceil(float(ready - game.turn) / 2.0)))


func _set_cooldown(u: RefCounted, mv: Dictionary) -> void:
	var cd: int = int(mv.get("cooldown", 0))
	if cd <= 0:
		return
	if not cooldowns.has(u.id):
		cooldowns[u.id] = {}
	cooldowns[u.id][str(mv["id"])] = game.turn + cd * 2


## +1 damage per other ally standing next to the target (max +2): "nearby allies support".
func support_bonus(att: RefCounted, def_cell: Vector2i) -> int:
	var n: int = 0
	for o in game.units.values():
		if o.owner == att.owner and o.id != att.id and Hex.distance(o.cell, def_cell) == 1:
			n += 1
	return mini(n * int(data.get("support_bonus_per_ally", 1)), int(data.get("support_bonus_max", 2)))


func move_damage(att: RefCounted, def: RefCounted, mv: Dictionary, power_key: String = "power", with_support: bool = true) -> int:
	var base: int = game.damage_preview(att, def) + int(mv.get(power_key, 0))
	if with_support:
		base += support_bonus(att, def.cell)
	return maxi(game.rules.get_int(["combat", "minimum_damage"], 1), base)


## Why u cannot use mv on the unit in cell ("" = it can).
func move_error(u: RefCounted, mv: Dictionary, cell: Vector2i) -> String:
	if mv.is_empty():
		return "Unknown move."
	if u.owner != game.active:
		return "That unit belongs to the other side."
	if not game.can_attack(u):
		return "This unit cannot attack again this turn."
	if turns_left(u, str(mv["id"])) > 0:
		return "%s is recharging (%d turns)." % [mv["name"], turns_left(u, str(mv["id"]))]
	if mv.has("burst"):
		return "" if not burst_victims(u, mv).is_empty() else "No enemies around %s." % u.display_name
	var t: RefCounted = _enemy_at(u, cell)
	if t == null:
		return "No enemy there."
	var d: int = Hex.distance(u.cell, t.cell)
	var rg: Array = mv.get("range", [1, 1])
	if d < int(rg[0]) or d > int(rg[1]):
		return "Out of range for %s (range %d-%d)." % [mv["name"], int(rg[0]), int(rg[1])]
	if not (t.layer in u.targets):
		return "%s cannot reach that layer." % u.display_name
	if not bool(mv.get("dash", false)) and not game.has_line_of_sight(u.cell, t.cell):
		return "No line of sight."
	if bool(mv.get("dash", false)) and _dash_cell(u, t.cell) == Vector2i(-999, -999):
		return "No room to land next to the target."
	return ""


func _enemy_at(u: RefCounted, cell: Vector2i) -> RefCounted:
	for o in game.units_at(cell):
		if o.owner != u.owner and game.is_visible_to(o, u.owner):
			return o
	return null


func burst_victims(u: RefCounted, mv: Dictionary) -> Array:
	var out: Array = []
	for o in game.units.values():
		if o.owner != u.owner and Hex.distance(o.cell, u.cell) <= int(mv.get("burst", 1)) and o.layer in u.targets:
			out.append(o)
	return out


## Free hex next to the target, closest to the attacker; (-999,-999) when there is none.
func _dash_cell(u: RefCounted, target: Vector2i) -> Vector2i:
	var best := Vector2i(-999, -999)
	var bd: int = 999
	for d in Hex.DIRECTIONS:
		var c: Vector2i = target + d
		if not game.in_bounds(c) or (game.unit_at(c, u.layer) != null and c != u.cell):
			continue
		if not game._can_end(u, c):
			continue
		var dist: int = Hex.distance(u.cell, c)
		if dist < bd:
			bd = dist
			best = c
	return best


## Cells the move can be aimed at, with its damage preview (for the red hexes).
func targets_for(u: RefCounted, mv: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if mv.is_empty():
		return out
	if mv.has("burst"):
		if move_error(u, mv, u.cell) == "":
			for o in burst_victims(u, mv):
				out[o.cell] = move_damage(u, o, mv)
		return out
	for o in game.units.values():
		if o.owner != u.owner and move_error(u, mv, o.cell) == "":
			out[o.cell] = move_damage(u, o, mv)
	return out


## Uses move mv of unit uid aimed at cell. Returns {ok, error, events, hits: [{cell, dmg}], from}.
func use_move(uid: int, move_id: String, cell: Vector2i) -> Dictionary:
	var u: RefCounted = game.get_unit(uid)
	if u == null:
		return {"ok": false, "error": "No such unit.", "events": []}
	var mv: Dictionary = move_def(u, move_id)
	var err: String = move_error(u, mv, cell)
	if err != "":
		return {"ok": false, "error": err, "events": []}
	var ev: Array[String] = []
	var hits: Array = []
	var from: Vector2i = u.cell
	var victims: Array = []   # [unit, damage]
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
				ev.append(game._log("%s dived to %s." % [u.display_name, str(dc)]))
		victims.append([t, move_damage(u, t, mv)])
		if mv.has("splash"):
			for o in game.units.values():
				if o.owner != u.owner and o != t and Hex.distance(o.cell, t.cell) <= int(mv["splash"]) and o.layer in u.targets:
					victims.append([o, move_damage(u, o, mv, "splash_power", false)])
	u.ap -= 1
	u.attacks_made += 1
	_set_cooldown(u, mv)
	ev.append(game._log("%s used %s!" % [u.display_name, mv["name"]]))
	var single: bool = victims.size() == 1 and not mv.has("burst")
	for v in victims:
		var t: RefCounted = v[0]
		var dmg: int = int(v[1])
		t.hp -= dmg
		hits.append({"cell": t.cell, "dmg": dmg, "uid": t.id})
		ev.append(game._log("%s took %d damage." % [t.display_name, dmg]))
		var t_cell: Vector2i = t.cell
		if t.hp <= 0:
			ev.append_array(game._remove_unit(t, true))
		elif single and game.can_retaliate(t, u):
			var back: int = game.damage_preview(t, u)
			t.reactions -= 1
			u.hp -= back
			ev.append(game._log("%s hit back for %d." % [t.display_name, back]))
			if u.hp <= 0:
				ev.append_array(game._remove_unit(u, true))
		if bool(mv.get("scorch", false)) and game.terrain.has(t_cell):
			game.burning[t_cell] = u.owner
			ev.append(game._log("The ground at %s is burning." % str(t_cell)))
	ev.append_array(game._check_defeat_all())
	return {"ok": true, "error": "", "events": ev, "hits": hits, "from": from, "name": str(mv["name"]), "user": u.display_name}


## AI: the best ready move it can use right now, {} if none. {move, cell, score}.
func ai_pick(u: RefCounted) -> Dictionary:
	var best: Dictionary = {}
	for mv in moves_for(u):
		var ts: Dictionary = targets_for(u, mv)
		if ts.is_empty():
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


# ------------------------------------------------------------------ encounter (style C)

## The two sides of an encounter: the attacker and the defender, each with allies next to them.
func encounter_sides(att: RefCounted, def: RefCounted) -> Array:
	var cfg: Dictionary = data.get("encounter", {})
	var rad: int = int(cfg.get("ally_radius", 1))
	var cap: int = int(cfg.get("max_per_side", 3))
	var a: Array = [att]
	var d: Array = [def]
	for o in game.units.values():
		if o == att or o == def or o.status != "":
			continue
		if o.owner == att.owner and Hex.distance(o.cell, att.cell) <= rad and a.size() < cap:
			a.append(o)
		elif o.owner == def.owner and Hex.distance(o.cell, def.cell) <= rad and d.size() < cap:
			d.append(o)
	return [a, d]


## Moves usable inside an encounter: a commander's moves, or a support's one basic attack.
func encounter_moves(u: RefCounted) -> Array:
	var ms: Array = moves_for(u)
	if not ms.is_empty():
		return ms
	return [{"id": "basic", "name": "Attack", "range": [1, 9], "power": 0, "cooldown": 0, "text": "Its normal attack."}]


## Damage of a move inside an encounter: normal damage + power (no range, no support bonus:
## the allies fight in person here).
func encounter_damage(att: RefCounted, def: RefCounted, mv: Dictionary, splash: bool = false) -> int:
	return move_damage(att, def, mv, "splash_power" if splash else "power", false)

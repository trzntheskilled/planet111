extends RefCounted
## A very simple opponent. It only uses the same cmd_* functions a human uses,
## so it can never break a rule the engine enforces.
## Plan each turn: attack if possible -> move toward nodes / enemies -> recruit or deploy -> end turn.

const Hex = preload("res://scripts/core/hex.gd")


func take_turn(g: RefCounted) -> Array[String]:
	var ev: Array[String] = []
	var pi: int = g.active
	for u in g.units_of(pi):
		if g.is_over():
			return ev
		if not g.units.has(u.id):
			continue
		if u.status != "":
			continue   # in the hangar
		ev.append_array(_flight_step(g, u))
		ev.append_array(_try_attack(g, u))
		if g.units.has(u.id) and u.is_commander() and g.upgrade_error(u.id) == "" and g.players[pi].resource >= g.upgrade_cost(u.tier + 1, pi):
			# A mech that is already home and has spare EP gets upgraded instead of acting.
			ev.append_array(g.cmd_upgrade(u.id)["events"])
			continue
		if g.can_move(u) and g.units.has(u.id):
			var dest: Vector2i = _choose_move(g, u)
			if dest != u.cell:
				var r: Dictionary = g.cmd_move(u.id, dest)
				ev.append_array(r["events"])
		if g.units.has(u.id):
			ev.append_array(_try_attack(g, u))
		if g.units.has(u.id) and u.ap > 0:
			# Ripe remains next to it: heal if hurt, otherwise harvest them.
			for r in g.remains_near(u):
				var rid: int = int(r["id"])
				if u.hp * 2 < u.max_hp and g.feed_error(u.id, rid) == "":
					ev.append_array(g.cmd_feed(u.id, rid)["events"])
					break
				if g.harvest_error(u.id, rid) == "":
					ev.append_array(g.cmd_harvest(u.id, rid)["events"])
					break
		if g.units.has(u.id) and u.ap > 0:
			# A Kaiju commander with an action left feeds on a city block next to it.
			for c in g.devour_targets(u):
				if g.devour_error(u, c) == "":
					ev.append_array(g.cmd_devour(u.id, c)["events"])
					break
		if g.units.has(u.id) and u.ap > 0:
			# TERA rebuild a devoured block of a city they hold, keeping some DP for reserve commanders.
			for c in g.rebuild_targets(u):
				if g.rebuild_error(u, c) == "" and g.dp_free(pi) >= g.rules.get_int(["cities", "rebuild_cost_dp"], 1) + 2:
					ev.append_array(g.cmd_rebuild(u.id, c)["events"])
					break
		if g.units.has(u.id) and u.can_land and u.layer == "air":
			# Flyers that can land do so on a node they do not own, to capture it.
			var n = g.node_at(u.cell)
			if n != null and n.owner != pi and g.land_error(u.id) == "":
				ev.append_array(g.cmd_land(u.id)["events"])
	if g.is_over():
		return ev
	ev.append_array(_engineering(g, pi))
	ev.append_array(_attune(g, pi))
	ev.append_array(_produce(g, pi))
	ev.append_array(_research(g, pi))
	ev.append_array(g.cmd_end_turn()["events"])
	return ev


## Gray adaptive nodes (v0.14): attune each one it owns to Earth (every side can build there).
func _attune(g: RefCounted, pi: int) -> Array[String]:
	var ev: Array[String] = []
	for n in g.nodes:
		if n.owner == pi and n.element == "adaptive" and g.attune_error(n.id, "earth") == "":
			ev.append_array(g.cmd_attune(n.id, "earth")["events"])
	return ev


## Landing flyers: land on a node they do not own to capture it; take off again once
## there is nothing left to capture here.
func _flight_step(g: RefCounted, u: RefCounted) -> Array[String]:
	var ev: Array[String] = []
	if not u.can_land:
		return ev
	var n = g.node_at(u.cell)
	if u.layer == "air" and n != null and n.owner != u.owner and g.land_error(u.id) == "":
		ev.append_array(g.cmd_land(u.id)["events"])
	elif u.layer == "surface" and (n == null or n.owner == u.owner) and g.takeoff_error(u.id) == "":
		ev.append_array(g.cmd_takeoff(u.id)["events"])
	return ev


func _try_attack(g: RefCounted, u: RefCounted) -> Array[String]:
	if g.is_over() or not g.units.has(u.id):
		return []
	var best: RefCounted = null
	var best_score: float = -INF
	for t in g.attack_targets(u):
		var dmg: int = g.damage_preview(u, t)
		var score: float = float(dmg)
		if dmg >= t.hp:
			score += 100.0
		if t.is_commander():
			score += 20.0
		if score > best_score:
			best_score = score
			best = t
	if best == null:
		return []
	var res: Dictionary = g.cmd_attack(u.id, best.id)
	var out: Array[String] = []
	out.assign(res["events"])
	if not res["ok"]:
		push_warning("AI attack refused: " + str(res["error"]))
	return out


func _choose_move(g: RefCounted, u: RefCounted) -> Vector2i:
	var pi: int = u.owner
	var here = g.node_at(u.cell)
	# Hold a node we are in the middle of capturing.
	if here != null and here.pending_player == pi and here.pending_unit == u.id:
		return u.cell
	var target: Vector2i = u.cell
	var best_d: int = 1 << 20
	if not u.can_capture and not (u.can_land and u.layer == "air"):
		return _hunt_move(g, u)
	# Nodes we don't own and aren't already capturing.
	for n in g.nodes:
		if n.owner == pi or (n.pending_player == pi and n.pending_unit != u.id):
			continue
		var d: int = Hex.distance(u.cell, n.cell)
		if n.is_hq and u.kind == "scout":
			d += 4
		if d < best_d:
			best_d = d
			target = n.cell
	# A mech with an unlocked, affordable upgrade heads home to the hangar when no enemy is close.
	var wants_hangar: bool = false
	if u.is_commander() and u.tier < g.max_tier(pi):
		# TERA mechs go to the hangar; Kaiju commanders go home to the nest to evolve (no research).
		var tid: String = g.upgrade_research_for(u.tier + 1) if g.players[pi].faction == "tera" else ""
		wants_hangar = (tid == "" or tid in g.players[pi].research) and g.players[pi].resource >= g.upgrade_cost(u.tier + 1, pi)
	if wants_hangar and g.hq_of(pi) != null:
		target = g.hq_of(pi).cell
		best_d = 3
	# Fighters go for nearby enemies.
	if u.kind != "scout":
		for e in g.units.values():
			if e.owner == pi or not g.is_visible_to(e, pi):
				continue
			var d2: int = Hex.distance(u.cell, e.cell) - 1
			if d2 < best_d and d2 <= 4:
				best_d = d2
				target = e.cell
	var reach: Dictionary = g.reachable(u)
	var best_cell: Vector2i = u.cell
	var best_cd: int = Hex.distance(u.cell, target)
	var on_own_node: bool = here != null and here.owner == pi and not here.is_hq
	var keys: Array = reach.keys()
	keys.sort()
	for c in keys:
		var cd: int = Hex.distance(c, target)
		if cd < best_cd or (on_own_node and best_cell == u.cell):
			best_cd = cd
			best_cell = c
	return best_cell


## Units that cannot capture (air, ships, submarines) close in on enemies they can hit,
## using only what this side can see.
func _hunt_move(g: RefCounted, u: RefCounted) -> Vector2i:
	var pi: int = u.owner
	var target: Vector2i = u.cell
	var best_d: int = 1 << 20
	for e in g.units.values():
		if e.owner == pi or not g.is_visible_to(e, pi) or not (e.layer in u.targets):
			continue
		var d: int = Hex.distance(u.cell, e.cell)
		if d < best_d:
			best_d = d
			target = e.cell
	if target == u.cell:
		var hq = g.hq_of(1 - pi) if g.players.size() == 2 else null
		if hq != null:
			target = hq.cell
	var reach: Dictionary = g.reachable(u)
	var best_cell: Vector2i = u.cell
	var best_cd: int = Hex.distance(u.cell, target)
	var keys: Array = reach.keys()
	keys.sort()
	for c in keys:
		var cd: int = absi(Hex.distance(c, target) - u.attack_range)
		if cd < absi(best_cd - u.attack_range):
			best_cd = Hex.distance(c, target)
			best_cell = c
	return best_cell


## Research when there is spare money: basic first, then advanced, for elements this side owns.
## TERA only: after the opening, buy the next hangar tier before spending on new units.
func _engineering(g: RefCounted, pi: int) -> Array[String]:
	var p = g.players[pi]
	var ev: Array[String] = []
	if p.faction != "tera":
		return ev
	# Fortify cities it holds: walls, then turrets.
	for n in g.city_nodes():
		for kind in ["walls", "turrets"]:
			if g.city_upgrade_error(n.id, kind) == "" and p.resource >= int(g.city_upgrade_def(kind).get("cost", 999)) + 4:
				ev.append_array(g.cmd_city_upgrade(n.id, kind)["events"])
				return ev
	if p.own_turns < 5:
		return ev
	for t in g.rules.techs_for(p.faction):
		var tid: String = str(t["id"])
		if str(t.get("element", "")) == "engineering" and g.research_error(tid) == "" and p.resource >= int(t["cost"]) + 4:
			ev.append_array(g.cmd_research(tid)["events"])
			return ev
	return ev


func _research(g: RefCounted, pi: int) -> Array[String]:
	var p = g.players[pi]
	var owned: Dictionary = {}
	for n in g.nodes:
		if n.owner == pi and not n.is_hq:
			owned[n.element] = true
	for t in g.rules.techs_for(p.faction):
		var tid: String = str(t["id"])
		if str(t.get("element", "")) == "engineering":
			if g.research_error(tid) == "" and p.resource >= int(t["cost"]) + 12:
				var ev2: Array[String] = []
				ev2.append_array(g.cmd_research(tid)["events"])
				return ev2
			continue
		if not owned.has(str(t.get("element", ""))):
			continue
		if g.research_error(tid) == "" and p.resource >= int(t["cost"]) + 8:
			var ev: Array[String] = []
			ev.append_array(g.cmd_research(tid)["events"])
			return ev
	return []


func _non_capturers(g: RefCounted, pi: int) -> int:
	var c: int = 0
	for u in g.units_of(pi):
		if u.kind == "support" and not u.can_capture and not u.can_land:
			c += 1
	return c


func _produce(g: RefCounted, pi: int) -> Array[String]:
	var ev: Array[String] = []
	var p = g.players[pi]
	# Mix the army: air and sea nodes get first pick of the support cap.
	var order: Array = []
	for n in g.nodes:
		if n.element == "wind" or n.element == "water":
			order.append(n)
	for n in g.nodes:
		if not (n in order):
			order.append(n)
	for n in order:
		if n.owner != pi or n.is_hq:
			continue
		# Commanders first: bring back a commander if none is on the map, otherwise when affordable.
		var deployed: bool = false
		for s in p.reserve:
			if s["state"] == "reserved" and g.deploy_error(n.id, s["id"]) == "":
				if g.commanders_on_map(pi) == 0 or p.resource >= int(s["cost"]) + 5:
					ev.append_array(g.cmd_deploy_reserve(n.id, s["id"])["events"])
					deployed = true
					break
		if deployed:
			continue
		var options: Array = g.rules.catalog_for(n.element, p.faction).duplicate()
		options.reverse()   # advanced unit first when it is unlocked
		for entry in options:
			var st: Dictionary = g.rules.support_stats(str(entry["id"]))
			var capturer: bool = g.rules.domain_can_capture(str(st.get("domain", "land"))) or bool(st.get("can_land", false))
			if not capturer and _non_capturers(g, pi) >= 4:
				continue   # keep the army able to take objectives
			if g.recruit_error(n.id, str(entry["id"])) == "":
				ev.append_array(g.cmd_recruit(n.id, str(entry["id"]))["events"])
				break
	return ev

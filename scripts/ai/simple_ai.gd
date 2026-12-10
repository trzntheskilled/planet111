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
		ev.append_array(_try_attack(g, u))
		if g.can_move(u) and g.units.has(u.id):
			var dest: Vector2i = _choose_move(g, u)
			if dest != u.cell:
				var r: Dictionary = g.cmd_move(u.id, dest)
				ev.append_array(r["events"])
		if g.units.has(u.id):
			ev.append_array(_try_attack(g, u))
	if g.is_over():
		return ev
	ev.append_array(_produce(g, pi))
	ev.append_array(g.cmd_end_turn()["events"])
	return ev


func _try_attack(g: RefCounted, u: RefCounted) -> Array[String]:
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
	return g.cmd_attack(u.id, best.id)["events"]


func _choose_move(g: RefCounted, u: RefCounted) -> Vector2i:
	var pi: int = u.owner
	var here = g.node_at(u.cell)
	# Hold a node we are in the middle of capturing.
	if here != null and here.pending_player == pi and here.pending_unit == u.id:
		return u.cell
	var target: Vector2i = u.cell
	var best_d: int = 1 << 20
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
	# Fighters go for nearby enemies.
	if u.kind != "scout":
		for e in g.units.values():
			if e.owner == pi:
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


func _produce(g: RefCounted, pi: int) -> Array[String]:
	var ev: Array[String] = []
	var p = g.players[pi]
	for n in g.nodes:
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
		for entry in g.rules.catalog_for(n.element, p.faction):
			if g.recruit_error(n.id, str(entry["id"])) == "":
				ev.append_array(g.cmd_recruit(n.id, str(entry["id"]))["events"])
				break
	return ev

extends RefCounted
## Player-made maps from the map builder: checking, saving, loading, and turning them into
## battle rules. A custom map uses the standard battle's rules, rosters and unit stats, and
## replaces only the "map" section (terrain rows, HQs, nodes, starting units).

const Hex = preload("res://scripts/core/hex.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Storage = preload("res://scripts/front_end/storage.gd")

const DIR: String = "maps"
const PREFIX: String = "custom:"
const MIN_W: int = 8
const MAX_W: int = 20
const MIN_H: int = 6
const MAX_H: int = 12
const NODE_ELEMENTS: Array[String] = ["earth", "fire", "wind", "water", "adaptive"]   # adaptive = gray node (v0.14)


## An all-plains map with the standard battle's terrain legend.
static func blank(rules: Rules, w: int, h: int) -> Dictionary:
	var rows: Array = []
	for r in h:
		rows.append(".".repeat(w))
	var legend: Dictionary = rules.scenario.get("map", {}).get("legend", {"." : "plains"})
	return {"legend": legend.duplicate(true), "rows": rows, "hq": [], "nodes": [], "starting_units": []}


## A copy of a built-in scenario's map (its set pieces stay while their hexes are untouched).
static func from_rules(rules: Rules) -> Dictionary:
	return rules.scenario.get("map", {}).duplicate(true)


static func char_for(legend: Dictionary, terrain: String) -> String:
	for k in legend.keys():
		if str(legend[k]) == terrain:
			return str(k)
	return "."


static func terrain_at(map: Dictionary, col: int, row: int) -> String:
	var rows: Array = map.get("rows", [])
	if row < 0 or row >= rows.size() or col < 0 or col >= str(rows[row]).length():
		return ""
	return str(map.get("legend", {}).get(str(rows[row])[col], "plains"))


static func set_terrain(map: Dictionary, col: int, row: int, terrain: String) -> void:
	var rows: Array = map["rows"]
	var line: String = rows[row]
	rows[row] = line.substr(0, col) + char_for(map["legend"], terrain) + line.substr(col + 1)


## Checks a map and fills in what the builder leaves automatic (node ids, water-node docks,
## starting units next to each HQ). Returns { ok, errors, warnings, map }.
static func validate(src: Dictionary, rules: Rules) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var map: Dictionary = src.duplicate(true)
	var rows: Array = map.get("rows", [])
	var h: int = rows.size()
	var w: int = str(rows[0]).length() if h > 0 else 0
	if h < MIN_H or h > MAX_H or w < MIN_W or w > MAX_W:
		errors.append("Map must be %d-%d wide and %d-%d tall (this one is %dx%d)." % [MIN_W, MAX_W, MIN_H, MAX_H, w, h])
	for r in rows:
		if str(r).length() != w:
			errors.append("Every row must be the same width.")
			break
	var legend: Dictionary = map.get("legend", {})
	for r in rows:
		for ch in str(r):
			if not legend.has(ch):
				errors.append("Unknown terrain letter '%s'." % ch)
				return _result(errors, warnings, map)
	if not errors.is_empty():
		return _result(errors, warnings, map)

	var land := func(c: Vector2i) -> bool:
		var t: String = terrain_at(map, c.x, c.y)
		return t != "" and rules.can_enter("ground", t)
	var water := func(c: Vector2i) -> bool:
		var t: String = terrain_at(map, c.x, c.y)
		return t != "" and rules.is_water(t)

	var taken: Dictionary = {}   # offset cell -> what is there
	var hq_cell: Dictionary = {}  # player -> offset cell
	for hq in map.get("hq", []):
		var pl: int = int(hq.get("player", -1))
		var c := Vector2i(int(hq["cell"][0]), int(hq["cell"][1]))
		if pl < 0 or pl > 1:
			errors.append("HQ has no owner.")
			continue
		if hq_cell.has(pl):
			errors.append("Player %d has two HQs." % (pl + 1))
			continue
		if not land.call(c):
			errors.append("Player %d's HQ must be on land you can walk on." % (pl + 1))
		hq_cell[pl] = c
		taken[c] = "hq"
		hq["id"] = "hq_tera" if pl == 0 else "hq_kaiju"
	for pl in 2:
		if not hq_cell.has(pl):
			errors.append("Place an HQ for Player %d (%s)." % [pl + 1, "TERA" if pl == 0 else "Kaiju"])

	var owned: Array[int] = [0, 0]
	var neutral_cells: Array[Vector2i] = []
	for nd in map.get("nodes", []):
		var c := Vector2i(int(nd["cell"][0]), int(nd["cell"][1]))
		var el: String = str(nd.get("element", ""))
		nd["id"] = "%s_%d_%d" % [el, c.x, c.y]
		nd.erase("dock")
		if not (el in NODE_ELEMENTS):
			errors.append("Unknown node element '%s'." % el)
			continue
		if taken.has(c):
			errors.append("Two things share the hex at column %d, row %d." % [c.x + 1, c.y + 1])
			continue
		taken[c] = "node"
		if not land.call(c):
			errors.append("The %s node at column %d, row %d must be on walkable land." % [el.capitalize(), c.x + 1, c.y + 1])
			continue
		if el == "adaptive":
			# Gray node: may later be attuned to Water when it has water next to it (its dock).
			nd["adaptive"] = true
			var gdock: Vector2i = _first_neighbor(c, w, h, water)
			if gdock.x >= 0:
				nd["dock"] = [gdock.x, gdock.y]
		if el == "water":
			var dock: Vector2i = _first_neighbor(c, w, h, water)
			if dock.x < 0:
				errors.append("The Water node at column %d, row %d needs water next to it (its dock)." % [c.x + 1, c.y + 1])
			else:
				nd["dock"] = [dock.x, dock.y]
		var o: int = int(nd.get("owner", -1))
		if o == 0 or o == 1:
			owned[o] += 1
		else:
			nd["owner"] = -1
			neutral_cells.append(c)
	for pl in 2:
		if owned[pl] == 0:
			errors.append("Player %d needs a starting node (place a node with owner Player %d)." % [pl + 1, pl + 1])

	# Starting commander and scout: the first free walkable hexes around each HQ.
	var starts: Array = []
	for pl in 2:
		if not hq_cell.has(pl):
			continue
		var spots: Array[Vector2i] = _free_spots(hq_cell[pl], w, h, land, taken, 2)
		if spots.size() < 2:
			errors.append("Player %d's HQ needs two free walkable hexes nearby for the starting commander and scout." % (pl + 1))
			continue
		taken[spots[0]] = "unit"
		taken[spots[1]] = "unit"
		starts.append({"player": pl, "kind": "commander", "cell": [spots[0].x, spots[0].y]})
		starts.append({"player": pl, "kind": "scout", "cell": [spots[1].x, spots[1].y]})
	map["starting_units"] = starts

	# Keep a multi-hex set piece (like the 6-hex mountain massif) only while every one of its
	# hexes still has its terrain and nothing was placed on it; otherwise drop the painting.
	var kept: Array = []
	for sp in map.get("set_pieces", []):
		var intact: bool = true
		for sc in sp.get("cells", []):
			var cc := Vector2i(int(sc[0]), int(sc[1]))
			if terrain_at(map, cc.x, cc.y) != str(sp.get("terrain", "")) or taken.has(cc):
				intact = false
		if intact:
			kept.append(sp)
	map["set_pieces"] = kept
	var lone: int = 0
	for row in h:
		for col in w:
			if terrain_at(map, col, row) == "mountain":
				var in_piece: bool = false
				for sp2 in kept:
					for sc2 in sp2.get("cells", []):
						if int(sc2[0]) == col and int(sc2[1]) == row:
							in_piece = true
				if not in_piece:
					lone += 1
	if lone > 0:
		warnings.append("%d painted mountain hex(es) show as rocky hills for now. Big multi-hex mountain art comes from set pieces." % lone)

	# Every side must be able to walk to at least one neutral node (no swimming needed).
	if errors.is_empty():
		for pl in 2:
			var reach: Dictionary = _walk_from(hq_cell[pl], w, h, land)
			var any_neutral: bool = false
			for c in neutral_cells:
				if reach.has(c):
					any_neutral = true
			if not neutral_cells.is_empty() and not any_neutral:
				errors.append("Player %d cannot walk to any neutral node. Open a land path." % (pl + 1))
			if not reach.has(hq_cell[1 - pl]):
				warnings.append("There is no land path between the two HQs. Ground units can't reach the enemy HQ.")
		if neutral_cells.is_empty():
			warnings.append("No neutral nodes: there is nothing to capture in the middle.")
	return _result(errors, warnings, map)


static func _result(errors: Array[String], warnings: Array[String], map: Dictionary) -> Dictionary:
	var uniq: Array[String] = []
	for w in warnings:
		if not (w in uniq):
			uniq.append(w)
	return {"ok": errors.is_empty(), "errors": errors, "warnings": uniq, "map": map}


static func _neighbors_offset(c: Vector2i, w: int, h: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for nb in Hex.neighbors(Hex.offset_to_axial(c.x, c.y)):
		var o: Vector2i = Hex.axial_to_offset(nb)
		if o.x >= 0 and o.y >= 0 and o.x < w and o.y < h:
			out.append(o)
	return out


static func _first_neighbor(c: Vector2i, w: int, h: int, pred: Callable) -> Vector2i:
	for o in _neighbors_offset(c, w, h):
		if pred.call(o):
			return o
	return Vector2i(-1, -1)


static func _free_spots(center: Vector2i, w: int, h: int, land: Callable, taken: Dictionary, need: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {center: true}
	var frontier: Array[Vector2i] = [center]
	for ring in 2:
		var nxt: Array[Vector2i] = []
		for c in frontier:
			for o in _neighbors_offset(c, w, h):
				if seen.has(o):
					continue
				seen[o] = true
				nxt.append(o)
				if land.call(o) and not taken.has(o):
					out.append(o)
					if out.size() >= need:
						return out
		frontier = nxt
	return out


static func _walk_from(start: Vector2i, w: int, h: int, land: Callable) -> Dictionary:
	var seen: Dictionary = {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		for o in _neighbors_offset(c, w, h):
			if not seen.has(o) and land.call(o):
				seen[o] = true
				frontier.append(o)
	return seen


# ------------------------------------------------------------------ saving and loading

static func slug(name: String) -> String:
	var s: String = ""
	for ch in name.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			s += ch
		elif s != "" and not s.ends_with("_"):
			s += "_"
	s = s.trim_suffix("_")
	return s if s != "" else "my_map"


static func save(name: String, map: Dictionary) -> String:
	var id: String = slug(name)
	var data: Dictionary = {"schema_version": 1, "name": name.strip_edges() if name.strip_edges() != "" else "My Map", "map": map}
	if Storage.save_json(DIR.path_join(id + ".json"), data):
		return PREFIX + id
	return ""


static func load_map(scenario_id: String) -> Dictionary:
	if not scenario_id.begins_with(PREFIX):
		return {}
	return Storage.load_json(DIR.path_join(scenario_id.trim_prefix(PREFIX) + ".json"))


static func delete(scenario_id: String) -> void:
	Storage.remove(DIR.path_join(scenario_id.trim_prefix(PREFIX) + ".json"))


## [{ id: "custom:<slug>", name }] for every saved map.
static func list_saved() -> Array:
	var out: Array = []
	for f in Storage.list(DIR):
		var data: Dictionary = Storage.load_json(DIR.path_join(f))
		if data.has("map"):
			out.append({"id": PREFIX + f.trim_suffix(".json"), "name": str(data.get("name", f)) + " (custom)"})
	return out


## Battle rules for any scenario id, built-in or custom. Returns null if a custom map is broken.
static func rules_for(scenario_id: String) -> Rules:
	if not scenario_id.begins_with(PREFIX):
		return Rules.load_scenario_id(scenario_id)
	var data: Dictionary = load_map(scenario_id)
	var rules: Rules = Rules.load_scenario_id("standard")
	if data.is_empty():
		return null
	var v: Dictionary = validate(data.get("map", {}), rules)
	if not v["ok"]:
		return null
	rules.scenario["map"] = v["map"]
	rules.scenario["id"] = scenario_id
	rules.scenario["title"] = str(data.get("name", "Custom map"))
	return rules

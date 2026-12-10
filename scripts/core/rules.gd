extends RefCounted
## Loads the editable balancing files. Nothing in the engine hardcodes balance:
## change data/prototype_rules.json or data/milestone_a_scenario.json instead.

const RULES_PATH := "res://data/prototype_rules.json"
const SCENARIO_PATH := "res://data/milestone_a_scenario.json"

var proto: Dictionary = {}
var scenario: Dictionary = {}
var load_error: String = ""


static func load_default() -> RefCounted:
	var r = load("res://scripts/core/rules.gd").new()
	r.load_files(RULES_PATH, SCENARIO_PATH)
	return r


func load_files(rules_path: String, scenario_path: String) -> bool:
	proto = _read_json(rules_path)
	scenario = _read_json(scenario_path)
	return load_error == ""


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		load_error = "Cannot open " + path
		push_error(load_error)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		load_error = "Invalid JSON in " + path
		push_error(load_error)
		return {}
	return parsed


## Safe nested lookup: rules.get_value(["combat", "ap"], 2)
func get_value(path: Array, fallback: Variant = null) -> Variant:
	var cur: Variant = proto
	for key in path:
		if typeof(cur) != TYPE_DICTIONARY or not (cur as Dictionary).has(key):
			return fallback
		cur = cur[key]
	return cur


func get_int(path: Array, fallback: int = 0) -> int:
	return int(get_value(path, fallback))


func get_bool(path: Array, fallback: bool = false) -> bool:
	return bool(get_value(path, fallback))


func faction(fid: String) -> Dictionary:
	return scenario.get("factions", {}).get(fid, {})


func terrain_def(t: String) -> Dictionary:
	return scenario.get("terrain", {}).get(t, {})


func terrain_cover(t: String) -> int:
	var key: Variant = terrain_def(t).get("cover_key", null)
	if key == null:
		return 0
	return get_int(["combat", str(key)], 0)


func is_passable(t: String) -> bool:
	return bool(terrain_def(t).get("passable", false))


func catalog_for(element: String, fid: String) -> Array:
	var ck: String = str(faction(fid).get("catalog_key", fid))
	return get_value(["catalog", element, ck], [])


func catalog_entry(element: String, fid: String, unit_id: String) -> Dictionary:
	for e in catalog_for(element, fid):
		if str(e.get("id", "")) == unit_id:
			return e
	return {}


func production_enabled(element: String) -> bool:
	return element in (get_value(["map", "milestone_a_enabled_production"], []) as Array)


## DP value of a commander class ("light"/"medium"/"heavy" for TERA, size for Kaiju).
func commander_dp(fid: String, cls: String) -> int:
	if fid == "tera":
		return get_int(["deployment", "tera_dp", cls], 99)
	return get_int(["deployment", "kaiju_dp", cls], 99)


func reserve_cost(fid: String, cls: String) -> int:
	var key: String = cls
	if fid == "tera" and cls == "medium":
		key = "medium_tera"
	return get_int(["deployment", "reserve_cost", key], 999)


func commander_stats(fid: String, cls: String) -> Dictionary:
	if fid == "tera":
		return get_value(["definitions", "tera_" + cls], {})
	# Only one Kaiju commander stat block exists in the provisional data so far.
	return get_value(["definitions", "kaiju_commander"], {})

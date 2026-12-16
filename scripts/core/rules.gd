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
	scenario = load_scenario(scenario_path)
	return load_error == ""


## Loads one of the scenarios listed in prototype_rules.json "scenarios" by id.
static func load_scenario_id(scenario_id: String) -> RefCounted:
	var r = load("res://scripts/core/rules.gd").new()
	r.proto = r._read_json(RULES_PATH)
	var path: String = SCENARIO_PATH
	for sc in r.get_value(["scenarios"], []):
		if str(sc.get("id", "")) == scenario_id:
			path = str(sc.get("file", SCENARIO_PATH))
	r.scenario = r.load_scenario(path)
	return r


## A scenario file may name a "base" scenario. The base is loaded first and every
## top-level key in this file replaces the base's key ("map" is merged one level deeper).
func load_scenario(path: String) -> Dictionary:
	var sc: Dictionary = _read_json(path)
	if not sc.has("base"):
		return sc
	var base: Dictionary = load_scenario(str(sc["base"]))
	for k in sc.keys():
		if k == "map" and base.has("map"):
			var m: Dictionary = (base["map"] as Dictionary).duplicate(true)
			for mk in (sc["map"] as Dictionary).keys():
				m[mk] = sc["map"][mk]
			base["map"] = m
		elif k == "terrain" and base.has("terrain"):
			var t: Dictionary = (base["terrain"] as Dictionary).duplicate(true)
			for tk in (sc["terrain"] as Dictionary).keys():
				t[tk] = sc["terrain"][tk]
			base["terrain"] = t
		elif k != "base":
			base[k] = sc[k]
	return base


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


## Land units may stand here (ground movement cost above zero).
func is_passable(t: String) -> bool:
	return int(terrain_def(t).get("ground_cost", 0)) > 0


## "shallow", "deep" or "" for dry land.
func water_kind(t: String) -> String:
	return str(terrain_def(t).get("water", ""))


func is_water(t: String) -> bool:
	return water_kind(t) != ""


func blocks_los(t: String) -> bool:
	return bool(terrain_def(t).get("blocks_los", false))


func catalog_for(element: String, fid: String) -> Array:
	if fid == "kaiju" and scenario.get("brood_catalog", {}).has(element):
		return scenario["brood_catalog"][element].duplicate(true)
	var ck: String = str(faction(fid).get("catalog_key", fid))
	var out: Array = (get_value(["catalog", element, ck], []) as Array).duplicate()
	if get_bool(["layers", "submerged_enabled"], false):
		out.append_array(get_value(["deferred_catalog", element, ck], []))
	return out


func catalog_entry(element: String, fid: String, unit_id: String) -> Dictionary:
	for e in catalog_for(element, fid):
		if str(e.get("id", "")) == unit_id:
			return e
	return {}


func production_enabled(element: String) -> bool:
	return element in (get_value(["map", "milestone_a_enabled_production"], []) as Array) \
		or element in (get_value(["map", "milestone_b_enabled_production"], []) as Array)


func domain_def(domain: String) -> Dictionary:
	return get_value(["layers", "domains", domain], {})


func domain_layer(domain: String) -> String:
	return str(domain_def(domain).get("layer", "surface"))


func domain_can_capture(domain: String) -> bool:
	return bool(domain_def(domain).get("can_capture", domain == "land"))


## Movement points a unit of this domain spends to enter terrain t. 0 means it cannot enter.
## Creator-approved B1 costs: open ground 1, forest/hills/rubble 2, mountains and intact
## buildings block ground units, flight costs 1 everywhere, water costs 1 for swimmers.
func move_cost(domain: String, t: String, swim_deep: bool = false) -> int:
	if t == "":
		return 0
	var water: String = water_kind(t)
	match str(domain_def(domain).get("move", "ground")):
		"air":
			return 1
		"water":
			return 1 if water != "" else 0
		"amphibious":
			if water == "shallow":
				return 1
			if water == "deep":
				return 1 if swim_deep else 0
			return int(terrain_def(t).get("ground_cost", 0))
		_:
			if water != "":
				return 0
			return int(terrain_def(t).get("ground_cost", 0))


## True when a unit of this movement domain may stand on terrain t.
func can_enter(domain: String, t: String, swim_deep: bool = false) -> bool:
	return move_cost(domain, t, swim_deep) > 0


func support_stats(unit_id: String) -> Dictionary:
	var st: Dictionary = scenario.get("support_stats", {}).get(unit_id, {})
	if st.is_empty() and get_bool(["layers", "submerged_enabled"], false):
		st = scenario.get("deferred_support_stats", {}).get(unit_id, {})
	return st


func techs_for(fid: String) -> Array:
	var out: Array = []
	for t in get_value(["research", "techs"], []):
		if str(t.get("faction", "")) == fid:
			out.append(t)
	return out


func tech(tech_id: String) -> Dictionary:
	for t in get_value(["research", "techs"], []):
		if str(t.get("id", "")) == tech_id:
			return t
	return {}


## DP value of a commander class ("light"/"medium"/"heavy" for TERA, size for Kaiju).
func commander_dp(fid: String, cls: String) -> int:
	if fid == "tera":
		return get_int(["deployment", "tera_dp", cls], 99)
	return get_int(["deployment", "kaiju_dp", cls], 99)


## Battle sprite for a TERA mech: its line (frame, or the chassis default) at engineering tier (0 = Mk I).
func mech_asset(cls: String, tier: int, frame: String = "") -> String:
	var f: String = frame
	if not (f in get_value(["mech_sprites", "frames"], [])):
		f = str(get_value(["mech_sprites", "frame_by_chassis", cls], "biomech"))
	return str(get_value(["mech_sprites", "path"], "assets/units/mechs_v1/%s_mk%d.png")) % [f, clampi(tier, 0, 2) + 1]


## The mech line a commander uses: the slot's own frame, else the chassis default.
func mech_frame(cls: String, frame: String = "") -> String:
	if frame in get_value(["mech_sprites", "frames"], []):
		return frame
	return str(get_value(["mech_sprites", "frame_by_chassis", cls], "biomech"))


## Arsenal item definition (v0.12), {} when unknown.
func arsenal_item(item_id: String) -> Dictionary:
	return get_value(["arsenal", "items", item_id], {})


## Default loadout of a mech line: { backpack, shoulder, shield, rifle } item ids.
func default_loadout(frame: String) -> Dictionary:
	var d: Dictionary = get_value(["arsenal", "default_loadout", frame], {})
	return fit_hands(d.duplicate())


## Creator 2026-12-15: rifles take both hands. A loadout with a two-handed rifle has no shield
## (a sword shares the rifle's hand slot, so it is never carried with one either).
func fit_hands(lo: Dictionary) -> Dictionary:
	if bool(arsenal_item(str(lo.get("rifle", ""))).get("two_handed", false)) and str(lo.get("shield", "")) != "":
		lo["shield"] = ""
	return lo


## Creator 2026-12-16 (v0.14.33): hand weapons and shields are locked to the pilot's class
## (melee / assault / heavy / sniper, data arsenal.class_items). A hand item the class can't
## use becomes the class default; a shield the class can't use comes off. "" role = no lock.
func class_allows(role: String, slot: String, item: String) -> bool:
	if role == "" or item == "":
		return true
	var allowed: Variant = get_value(["arsenal", "class_items", role, slot], null)
	return not (allowed is Array) or item in (allowed as Array)


func fit_class(lo: Dictionary, role: String) -> Dictionary:
	if role == "" or not (get_value(["arsenal", "class_items"], {}) as Dictionary).has(role):
		return fit_hands(lo)
	for slot in get_value(["arsenal", "class_items", role], {}):
		if not class_allows(role, slot, str(lo.get(slot, ""))):
			lo[slot] = str(get_value(["arsenal", "class_default", role, slot], ""))
	# A class whose only weapon is a required mount (Bastion's back launcher) always has it.
	for slot in ["backpack"]:
		var allowed: Variant = get_value(["arsenal", "class_items", role, slot], null)
		if allowed is Array and not (allowed as Array).is_empty() and str(lo.get(slot, "")) == "":
			lo[slot] = str(get_value(["arsenal", "class_default", role, slot], ""))
	return fit_hands(lo)


## Mech lines a chassis may use in the Hangar (v0.13).
func frames_for_chassis(cls: String) -> Array:
	return get_value(["hangar", "frames_by_chassis", cls], [get_value(["mech_sprites", "frame_by_chassis", cls], "biomech")])


## Stat changes of a loadout on a mech line: its items minus the line's default items, so the
## default loadout changes nothing. Keys: hp, attack, armor, move, range, detect.
func loadout_bonus(frame: String, loadout: Dictionary) -> Dictionary:
	var out: Dictionary = {"hp": 0, "attack": 0, "armor": 0, "move": 0, "range": 0, "detect": 0}
	var base: Dictionary = default_loadout(frame)
	for slot in get_value(["arsenal", "slots"], []):
		for pair in [[str(loadout.get(slot, "")), 1], [str(base.get(slot, "")), -1]]:
			var stt: Dictionary = arsenal_item(pair[0]).get("stats", {})
			for k in stt.keys():
				if out.has(k):
					out[k] = int(out[k]) + int(stt[k]) * int(pair[1])
	return out


## Plain words for a stat change, e.g. "+1 ATK, -1 MOV" ("" when nothing changes).
static func bonus_text(b: Dictionary) -> String:
	var names: Dictionary = {"hp": "HP", "attack": "ATK", "armor": "ARM", "move": "MOV", "range": "RNG", "detect": "DETECT"}
	var bits: Array[String] = []
	for k in names.keys():
		var v: int = int(b.get(k, 0))
		if v != 0:
			bits.append("%+d %s" % [v, names[k]])
	return ", ".join(bits)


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


## A named Kaiju commander line from the scenario (e.g. "ashwing"); {} when unknown or blank.
func kaiju_line(line_id: String) -> Dictionary:
	if line_id == "":
		return {}
	return scenario.get("kaiju_lines", {}).get(line_id, {})


## Battle sprite for a Kaiju commander line at an evolution stage (0 = Stage I).
## Falls back to the generic stage art, then to the scenario's Kaiju commander sprite.
func kaiju_asset(line_id: String, stage: int) -> String:
	var arts: Array = kaiju_line(line_id).get("stage_assets", get_value(["evolution", "kaiju_stage_assets"], []))
	if not arts.is_empty():
		return str(arts[clampi(stage, 0, arts.size() - 1)])
	return str(scenario.get("commander_assets", {}).get("kaiju", ""))


extends RefCounted
## The player's own TERA pilot roster, made in the pilot creator.
## Saved to user://pilots/tera_roster.json. When it is valid it replaces the default
## "Four Horsemen" formation at the start of every battle. The DP rules are the engine's own
## (GameEngine.build_reserve), so the creator can never save a roster the battle would reject.

const PilotKit = preload("res://scripts/ui/pilot_kit.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")

const FILE: String = "pilots/tera_roster.json"
const OPTIONS_PATH: String = "res://data/pilot_options.json"

static var _options: Dictionary = {}
static var _look_cache: Dictionary = {}
static var _cache_loaded: bool = false


static func options() -> Dictionary:
	if _options.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(OPTIONS_PATH))
		_options = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	return _options


## A fresh pilot with a random look, using rng so tests can be repeatable.
static func new_pilot(rng: RandomNumberGenerator, callsign: String = "") -> Dictionary:
	var o: Dictionary = options()
	var look: Dictionary = {}
	for layer in o.get("portrait_layers", []):
		var choices: Array = layer[1]
		look[str(layer[0])] = choices[rng.randi() % choices.size()]
	var extras: Array = o.get("portrait_extras", [])
	look["extras"] = [extras[rng.randi() % extras.size()]] if not extras.is_empty() and rng.randf() < 0.3 else []
	var classes: Array = o.get("oni_classes", [])
	var attrs: Array = o.get("attributes", ["earth"])
	var attr: String = str(attrs[rng.randi() % attrs.size()])
	return {
		"id": "pilot_%08x" % rng.randi(),
		"callsign": callsign if callsign != "" else "Pilot %d" % (rng.randi() % 900 + 100),
		"oni_class": str(classes[rng.randi() % classes.size()]["id"]) if not classes.is_empty() else "",
		"attribute": attr,
		"affinity": attr if attr in o.get("deploy_affinities", []) else "earth",
		"chassis": "light",
		"look": look,
	}


## Starting roster for the creator: the scenario's Four Horsemen as editable pilots.
static func default_roster(rules: Rules) -> Dictionary:
	var preset: Dictionary = rules.scenario.get("presets", {}).get("tera", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = 111
	var pilots: Array = []
	for s in preset.get("slots", []):
		var p: Dictionary = new_pilot(rng)
		p["id"] = str(s["id"])
		p["look"] = PilotKit.starter(p["id"])
		var cs: String = str(s.get("pilot", s["id"]))
		p["callsign"] = cs.replace(" (placeholder Oni pilot)", "")
		p["chassis"] = str(s.get("chassis", "light"))
		p["affinity"] = str(s.get("affinity", "earth"))
		p["attribute"] = p["affinity"]
		if str(s.get("frame", "")) != "":
			p["frame"] = str(s["frame"])
		pilots.append(p)
	return {
		"schema_version": 1,
		"name": str(preset.get("name", "Four Horsemen")),
		"active": str(preset.get("active_slot", "")),
		"pilots": pilots,
	}


## Turns a roster into the formation format GameEngine.new_match expects.
static func to_preset(roster: Dictionary) -> Dictionary:
	var slots: Array = []
	for p in roster.get("pilots", []):
		slots.append({
			"id": str(p.get("id", "")),
			"pilot": str(p.get("callsign", "")),
			"chassis": str(p.get("chassis", "")),
			"affinity": str(p.get("affinity", "earth")),
		})
		# Hangar (v0.13): mech line, arsenal loadout and paint.
		for k in ["frame", "loadout", "paint", "rig"]:
			if p.has(k):
				slots[-1][k] = p[k]
	return {"id": "custom_roster", "name": str(roster.get("name", "My Squad")), "active_slot": str(roster.get("active", "")), "slots": slots}


## Returns { ok, errors: Array[String], dp: int, cap: int }.
static func validate(roster: Dictionary, rules: Rules) -> Dictionary:
	var o: Dictionary = options()
	var errors: Array[String] = []
	var pilots: Array = roster.get("pilots", [])
	var cap: int = rules.get_int(["deployment", "cap_dp"], 6)
	var dp: int = 0
	for p in pilots:
		dp += rules.commander_dp("tera", str(p.get("chassis", "")))
	if pilots.is_empty():
		errors.append("Add at least one pilot.")
	if pilots.size() > int(o.get("max_pilots", 6)):
		errors.append("Too many pilots (max %d)." % int(o.get("max_pilots", 6)))
	var names: Dictionary = {}
	var max_len: int = int(o.get("callsign_max_length", 16))
	for p in pilots:
		var cs: String = str(p.get("callsign", "")).strip_edges()
		if cs == "":
			errors.append("Every pilot needs a callsign.")
		elif cs.length() > max_len:
			errors.append("Callsign '%s' is longer than %d letters." % [cs, max_len])
		elif names.has(cs.to_lower()):
			errors.append("Two pilots are called '%s'." % cs)
		names[cs.to_lower()] = true
		if not (str(p.get("affinity", "")) in o.get("deploy_affinities", [])):
			errors.append("%s has no deployment node type." % cs)
		errors.append_array(hangar_errors(p, rules))
	if dp > cap:
		errors.append("Roster uses %d DP but the cap is %d. Pick lighter chassis or fewer pilots." % [dp, cap])
	var active_found: bool = false
	for p in pilots:
		if str(p.get("id", "")) == str(roster.get("active", "")):
			active_found = true
	if not pilots.is_empty() and not active_found:
		errors.append("Choose which pilot starts on the field.")
	if errors.is_empty():
		# Final word goes to the battle engine's own formation check.
		var g := GameEngine.new()
		g.rules = rules
		var chk: Dictionary = g.build_reserve("tera", to_preset(roster))
		if not chk["ok"]:
			errors.append(str(chk["error"]))
	return {"ok": errors.is_empty(), "errors": errors, "dp": dp, "cap": cap}


## Hangar checks for one pilot: the mech line fits the chassis, items exist and sit in their own
## slot, paint uses real colours. Pilots never opened in the Hangar have none of these keys.
static func hangar_errors(p: Dictionary, rules: Rules) -> Array[String]:
	var errs: Array[String] = []
	var cs: String = str(p.get("callsign", "?"))
	if p.has("frame") and not (str(p["frame"]) in rules.frames_for_chassis(str(p.get("chassis", "")))):
		errs.append("%s: the %s line does not fit a %s chassis." % [cs, str(p["frame"]), str(p.get("chassis", ""))])
	var lo: Variant = p.get("loadout", {})
	if lo is Dictionary:
		for slot in (lo as Dictionary).keys():
			var item: String = str(lo[slot])
			if item != "" and str(rules.arsenal_item(item).get("slot", "")) != str(slot):
				errs.append("%s: %s does not fit the %s slot." % [cs, item, str(slot)])
	else:
		errs.append("%s: damaged loadout." % cs)
	var pt: Variant = p.get("paint", {})
	if pt is Dictionary:
		for piece in (pt as Dictionary).keys():
			if not Color.html_is_valid(str(pt[piece])):
				errs.append("%s: bad paint colour." % cs)
	return errs


static func save(roster: Dictionary) -> bool:
	var ok: bool = Storage.save_json(FILE, roster)
	_cache_loaded = false
	return ok


static func load_saved() -> Dictionary:
	return Storage.load_json(FILE)


static func clear_saved() -> void:
	Storage.remove(FILE)
	_cache_loaded = false


## The formation to use in battle: the saved roster when it is valid, otherwise {} (= scenario default).
static func battle_presets(rules: Rules) -> Dictionary:
	var r: Dictionary = load_saved()
	if r.is_empty() or not validate(r, rules)["ok"]:
		return {}
	return {"tera": to_preset(r)}


## Portrait layers chosen in the creator for a pilot id, or {} for pilots not made there.
static func look_for(pilot_id: String) -> Dictionary:
	if not _cache_loaded:
		_look_cache.clear()
		for p in load_saved().get("pilots", []):
			_look_cache[str(p.get("id", ""))] = p
		_cache_loaded = true
	return _look_cache.get(pilot_id, {}).get("look", {})

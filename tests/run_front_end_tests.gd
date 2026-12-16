extends SceneTree
## Headless tests for the pilot creator and map builder logic (no window needed):
##   godot --headless --path . -s res://tests/run_front_end_tests.gd
## They save into user://test_front_end/ and delete it afterwards, never touching real saves.

const Rules = preload("res://scripts/core/rules.gd")
const Hex = preload("res://scripts/core/hex.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")
const PilotKit = preload("res://scripts/ui/pilot_kit.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	Storage.root = "user://test_front_end"
	_wipe()
	var tests: Array[String] = [
		"test_default_roster_matches_four_horsemen", "test_roster_validation", "test_roster_save_load_and_battle",
		"test_portrait_lookup", "test_standard_map_roundtrip", "test_map_validation_errors",
		"test_custom_map_save_play", "test_water_node_dock_and_walk_check", "test_atomic_save", "test_pilot_kit_v2",
	]
	for t in tests:
		current = t
		var before: int = failed
		call(t)
		print(("  ok    " if failed == before else "  FAIL  ") + t)
	_wipe()
	print("\n%d checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _wipe() -> void:
	for sub in ["pilots", "maps", ""]:
		var d := DirAccess.open(Storage.path(sub))
		if d == null:
			continue
		for f in d.get_files():
			d.remove(f)
	DirAccess.remove_absolute(Storage.path("pilots"))
	DirAccess.remove_absolute(Storage.path("maps"))


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("    [%s] %s" % [current, msg])


func rules() -> Rules:
	return Rules.load_default()


# ------------------------------------------------------------------ pilots

func test_default_roster_matches_four_horsemen() -> void:
	var r: Rules = rules()
	var roster: Dictionary = PilotRoster.default_roster(r)
	check(roster["pilots"].size() == 4, "four pilots")
	check(PilotRoster.validate(roster, r)["ok"], "default roster valid")
	check(PilotRoster.validate(roster, r)["dp"] == 6, "6 DP")
	for p in roster["pilots"]:
		check(not str(p["callsign"]).contains("placeholder"), "callsign cleaned")
		for layer in ["face", "hair", "skin", "background", "extras"]:
			check(p["look"].has(layer), "look has " + layer)
		check(PilotKit.is_v2(p["look"]), "default pilots use pilot kit v2")


func test_roster_validation() -> void:
	var r: Rules = rules()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var roster: Dictionary = {"name": "T", "pilots": [], "active": ""}
	check(not PilotRoster.validate(roster, r)["ok"], "empty roster rejected")
	var a: Dictionary = PilotRoster.new_pilot(rng, "Kestrel")
	a["chassis"] = "heavy"
	var b: Dictionary = PilotRoster.new_pilot(rng, "Ember")
	b["chassis"] = "heavy"
	roster["pilots"] = [a, b]
	roster["active"] = a["id"]
	check(PilotRoster.validate(roster, r)["ok"], "two heavies = 6 DP ok")
	var c: Dictionary = PilotRoster.new_pilot(rng, "Spare")
	roster["pilots"].append(c)
	var v: Dictionary = PilotRoster.validate(roster, r)
	check(not v["ok"] and v["dp"] == 7, "7 DP rejected")
	roster["pilots"].pop_back()
	b["callsign"] = "kestrel"
	check(not PilotRoster.validate(roster, r)["ok"], "duplicate callsign rejected")
	b["callsign"] = ""
	check(not PilotRoster.validate(roster, r)["ok"], "blank callsign rejected")
	b["callsign"] = "Ember"
	roster["active"] = "nobody"
	check(not PilotRoster.validate(roster, r)["ok"], "missing active pilot rejected")
	roster["active"] = a["id"]
	b["affinity"] = "void"
	check(not PilotRoster.validate(roster, r)["ok"], "bad deployment node rejected")
	b["affinity"] = "fire"
	var six: Array = []
	for i in 7:
		var p: Dictionary = PilotRoster.new_pilot(rng, "P%d" % i)
		six.append(p)
	roster["pilots"] = six
	roster["active"] = six[0]["id"]
	check(not PilotRoster.validate(roster, r)["ok"], "more than max pilots rejected")


func test_roster_save_load_and_battle() -> void:
	var r: Rules = rules()
	check(PilotRoster.battle_presets(r).is_empty(), "no saved roster -> scenario default")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var a: Dictionary = PilotRoster.new_pilot(rng, "Kestrel")
	a["chassis"] = "medium"
	var b: Dictionary = PilotRoster.new_pilot(rng, "Ember")
	b["chassis"] = "light"
	b["affinity"] = "fire"
	var roster: Dictionary = {"schema_version": 1, "name": "Night Watch", "active": b["id"], "pilots": [a, b]}
	check(PilotRoster.save(roster), "saved")
	var back: Dictionary = PilotRoster.load_saved()
	check(back["name"] == "Night Watch" and back["pilots"].size() == 2, "loaded back")
	var presets: Dictionary = PilotRoster.battle_presets(r)
	check(presets.has("tera"), "saved roster used in battle")
	var g := GameEngine.new()
	var res: Dictionary = g.new_match(Rules.load_default(), [], presets)
	check(res["ok"], "battle starts with custom roster: " + str(res.get("error", "")))
	var tera = g.players[0]
	check(tera.preset_name == "Night Watch", "roster name shown")
	check(tera.slot(b["id"])["state"] == "active" and tera.slot(a["id"])["state"] == "reserved", "chosen pilot starts, other in reserve")
	check(g.commanders_on_map(0) == 1, "only one commander on the field")
	var cmd = null
	for u in g.units_of(0):
		if u.kind == "commander":
			cmd = u
	check(cmd != null and cmd.display_name == "Ember", "commander carries the callsign")
	# A broken save falls back to the default roster instead of blocking play.
	roster["pilots"][0]["callsign"] = ""
	PilotRoster.save(roster)
	check(PilotRoster.battle_presets(r).is_empty(), "invalid saved roster ignored")
	PilotRoster.clear_saved()
	check(PilotRoster.load_saved().is_empty(), "cleared")


func test_portrait_lookup() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var a: Dictionary = PilotRoster.new_pilot(rng, "Kestrel")
	a["chassis"] = "medium"
	a["look"]["hair"] = "cobalt"
	PilotRoster.save({"name": "x", "active": a["id"], "pilots": [a]})
	check(PilotRoster.look_for(a["id"]).get("hair", "") == "cobalt", "portrait found by pilot id")
	check(PilotRoster.look_for("tera_vanguard").is_empty(), "unknown id -> no custom look")
	check(ResourceLoader.exists("res://" + str(PilotKit.look_def(str(a["look"]["face"]))["file"])), "face file exists")
	check(not a.has("mech"), "no auto-cut mech parts stored on pilots (superseded art)")
	PilotRoster.clear_saved()


# ------------------------------------------------------------------ maps

func test_standard_map_roundtrip() -> void:
	var r: Rules = rules()
	var m: Dictionary = CustomMaps.from_rules(r)
	var v: Dictionary = CustomMaps.validate(m, r)
	check(v["ok"], "standard map passes the builder check: " + str(v["errors"]))
	check(v["map"]["starting_units"].size() == 4, "four starting units placed")
	check(v["map"]["set_pieces"].size() == 1, "the 6-hex mountain massif is kept in a copy")
	check(v["warnings"].is_empty(), "no lone-mountain warning on the standard map: " + str(v["warnings"]))
	var m2: Dictionary = m.duplicate(true)
	CustomMaps.set_terrain(m2, 4, 6, "plains")
	var v2: Dictionary = CustomMaps.validate(m2, r)
	check(v2["map"]["set_pieces"].is_empty(), "painting over the massif drops its art")
	check(str(v2["warnings"]).contains("mountain"), "lone mountain hexes get a note")
	var g := GameEngine.new()
	var rr: Rules = Rules.load_default()
	rr.scenario["map"] = v["map"]
	var res: Dictionary = g.new_match(rr)
	check(res["ok"], "engine accepts the checked map")
	check(g.commanders_on_map(0) == 1 and g.commanders_on_map(1) == 1, "one commander each")


func test_map_validation_errors() -> void:
	var r: Rules = rules()
	var m: Dictionary = CustomMaps.blank(r, 12, 8)
	check(not CustomMaps.validate(m, r)["ok"], "blank map rejected (no HQs)")
	m["hq"] = [{"player": 0, "cell": [1, 4]}, {"player": 1, "cell": [10, 3]}]
	var v: Dictionary = CustomMaps.validate(m, r)
	check(not v["ok"] and str(v["errors"]).contains("starting node"), "needs owned starting nodes")
	m["nodes"] = [{"element": "earth", "cell": [2, 6], "owner": 0}, {"element": "earth", "cell": [9, 1], "owner": 1},
		{"element": "fire", "cell": [6, 4], "owner": -1}]
	v = CustomMaps.validate(m, r)
	check(v["ok"], "minimal valid map: " + str(v["errors"]))
	m["nodes"].append({"element": "fire", "cell": [6, 4], "owner": -1})
	check(not CustomMaps.validate(m, r)["ok"], "two nodes on one hex rejected")
	m["nodes"].pop_back()
	CustomMaps.set_terrain(m, 1, 4, "mountain")
	check(not CustomMaps.validate(m, r)["ok"], "HQ on mountain rejected")
	CustomMaps.set_terrain(m, 1, 4, "plains")
	m["hq"].append({"player": 0, "cell": [3, 3]})
	check(not CustomMaps.validate(m, r)["ok"], "two HQs for one player rejected")
	m["hq"].pop_back()
	m["nodes"].append({"element": "void", "cell": [5, 5], "owner": -1})
	check(not CustomMaps.validate(m, r)["ok"], "unsupported element rejected")
	m["nodes"].pop_back()
	# Wall the TERA HQ in with ocean: no room for starting units, no path to neutral nodes.
	for c in [[0, 3], [1, 3], [2, 4], [1, 5], [0, 5], [0, 4], [2, 3], [2, 5], [0, 2], [1, 2], [2, 2], [3, 3], [3, 4], [3, 5], [1, 6], [0, 6], [3, 2]]:
		CustomMaps.set_terrain(m, c[0], c[1], "ocean")
	check(not CustomMaps.validate(m, r)["ok"], "boxed-in HQ rejected")


func test_water_node_dock_and_walk_check() -> void:
	var r: Rules = rules()
	var m: Dictionary = CustomMaps.blank(r, 12, 8)
	m["hq"] = [{"player": 0, "cell": [1, 4]}, {"player": 1, "cell": [10, 3]}]
	m["nodes"] = [{"element": "earth", "cell": [2, 6], "owner": 0}, {"element": "earth", "cell": [9, 1], "owner": 1},
		{"element": "water", "cell": [6, 4], "owner": -1}]
	check(not CustomMaps.validate(m, r)["ok"], "water node without water rejected")
	CustomMaps.set_terrain(m, 7, 4, "shallow")
	var v: Dictionary = CustomMaps.validate(m, r)
	check(v["ok"], "water node next to water ok: " + str(v["errors"]))
	var wn: Dictionary = {}
	for n in v["map"]["nodes"]:
		if n["element"] == "water":
			wn = n
	check(wn.has("dock") and wn["dock"] == [7, 4], "dock auto-placed on the water hex")
	# Split the map with an ocean column: a warning about HQs, error if no neutral node reachable.
	for row in 8:
		CustomMaps.set_terrain(m, 5, row, "ocean")
	v = CustomMaps.validate(m, r)
	check(not v["ok"], "TERA side cut off from every neutral node is rejected")


func test_custom_map_save_play() -> void:
	var r: Rules = rules()
	var m: Dictionary = CustomMaps.from_rules(r)
	CustomMaps.set_terrain(m, 6, 0, "forest")
	var id: String = CustomMaps.save("Neo Tokyo Test #1", m)
	check(id == "custom:neo_tokyo_test_1", "slug id: " + id)
	var listed: Array = CustomMaps.list_saved()
	check(listed.size() == 1 and listed[0]["id"] == id, "listed")
	var rr: Rules = CustomMaps.rules_for(id)
	check(rr != null, "rules built for custom map")
	check(rr.scenario["title"] == "Neo Tokyo Test #1", "title kept")
	var g := GameEngine.new()
	check(g.new_match(rr)["ok"], "battle starts on custom map")
	check(g.terrain_at(Hex.offset_to_axial(6, 0)) == "forest", "edited terrain is in the battle")
	check(CustomMaps.rules_for("standard") != null, "built-in ids still work")
	var broken: Dictionary = CustomMaps.blank(r, 12, 8)
	CustomMaps.save("Broken", broken)
	check(CustomMaps.rules_for("custom:broken") == null, "broken custom map refused, not crashed")
	CustomMaps.delete(id)
	CustomMaps.delete("custom:broken")
	check(CustomMaps.list_saved().is_empty(), "deleted")


func test_atomic_save() -> void:
	check(Storage.save_json("maps/a.json", {"x": 1}), "save")
	check(Storage.save_json("maps/a.json", {"x": 2}), "overwrite")
	check(int(Storage.load_json("maps/a.json")["x"]) == 2, "new value")
	check(not FileAccess.file_exists(Storage.path("maps/a.json.tmp")), "no temp file left")
	Storage.remove("maps/a.json")


func test_pilot_kit_v2() -> void:
	var ids: Array = PilotKit.look_ids()
	check(ids.size() == 8, "8 approved looks")
	for id in ids:
		var ld: Dictionary = PilotKit.look_def(str(id))
		for k in ["file", "hair_mask", "skin_mask"]:
			check(ResourceLoader.exists("res://" + str(ld[k])), "%s %s exists" % [id, k])
	var base: Dictionary = {"face": "look_1", "hair": "none", "skin": "none", "background": "plain", "extras": []}
	var plain: Image = PilotKit.compose(base).get_image()
	check(plain.get_width() == 128 and plain.get_height() == 128, "portrait is 128x128")
	var hair: Dictionary = base.duplicate(true)
	hair["hair"] = "jade"
	var green: Image = PilotKit.compose(hair).get_image()
	var mask: Image = load("res://" + str(PilotKit.look_def("look_1")["hair_mask"])).get_image()
	mask.convert(Image.FORMAT_RGBA8)
	var changed_in: int = 0
	var changed_out: int = 0
	for y in 128:
		for x in 128:
			var diff: bool = not plain.get_pixel(x, y).is_equal_approx(green.get_pixel(x, y))
			if mask.get_pixel(x, y).r > 0.5:
				changed_in += int(diff)
			else:
				changed_out += int(diff)
	check(changed_in > 500 and changed_out == 0, "hair recolour changes only hair pixels (%d in, %d out)" % [changed_in, changed_out])
	var ex: Dictionary = base.duplicate(true)
	ex["extras"] = ["scar"]
	check(PilotKit.compose(ex).get_image().get_data() != plain.get_data(), "an extra is drawn on the portrait")
	var bg: Dictionary = base.duplicate(true)
	bg["background"] = "hangar"
	check(PilotKit.compose(bg).get_image().get_pixel(1, 1) != plain.get_pixel(1, 1), "background art behind the face")
	var old: Dictionary = {"background": "a", "clothing": "c", "face": "b", "eyes": "a", "brows": "d", "hair": "f"}
	var n1: Dictionary = PilotKit.normalize(old)
	check(PilotKit.is_v2(n1) and n1 == PilotKit.normalize(old), "a v1 look maps to one fixed v2 look")
	check(PilotKit.compose(old) != null, "v1 looks still draw")

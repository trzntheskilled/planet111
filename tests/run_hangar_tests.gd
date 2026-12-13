extends SceneTree
## TERA TEK Hangar tests (v0.13.0), headless:
##   godot --headless --path . -s res://tests/run_hangar_tests.gd
## Loadout stats, roster validation, and that a Hangar roster reaches the battle. Saves go to
## user://test_hangar/ and are deleted afterwards.

const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const Hangar = preload("res://scripts/front_end/hangar.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	Storage.root = "user://test_hangar"
	_wipe()
	var tests: Array[String] = ["test_default_loadout_changes_nothing", "test_swaps_change_stats", "test_floors",
		"test_validation", "test_hangar_screen_flow", "test_battle_uses_hangar", "test_saved_battle_keeps_loadout"]
	for t in tests:
		current = t
		var before: int = failed
		call(t)
		print(("  ok    " if failed == before else "  FAIL  ") + t)
	_wipe()
	print("\n%d checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func _wipe() -> void:
	for sub in ["pilots", "hangar", "saves"]:
		var d := DirAccess.open(Storage.path(sub))
		if d != null:
			for f in d.get_files():
				d.remove(f)
	PilotRoster.clear_saved()


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("    [%s] %s" % [current, msg])


func test_default_loadout_changes_nothing() -> void:
	var r: Rules = Rules.load_default()
	for f in r.get_value(["mech_sprites", "frames"], []):
		var b: Dictionary = r.loadout_bonus(str(f), r.default_loadout(str(f)))
		var zero: bool = true
		for k in b.keys():
			zero = zero and int(b[k]) == 0
		check(zero, "%s standard loadout = no stat change" % f)
	for it in (r.get_value(["arsenal", "items"], {}) as Dictionary).values():
		check((it as Dictionary).has("stats"), "every item has (provisional) stats")


func test_swaps_change_stats() -> void:
	var r: Rules = Rules.load_default()
	var lo: Dictionary = r.default_loadout("biomech")   # rail sniper, tower shield, power drum, radar
	lo["rifle"] = "rifle_plasma"
	var b: Dictionary = r.loadout_bonus("biomech", lo)
	check(int(b["attack"]) == 2 and int(b["armor"]) == -1 and int(b["range"]) == -1, "rail sniper -> plasma: +2 ATK, -1 ARM, -1 RNG")
	lo["shield"] = ""
	b = r.loadout_bonus("biomech", lo)
	check(int(b["armor"]) == -3 and int(b["move"]) == 1, "dropping the tower shield: -2 ARM more, +1 MOV back")
	check(Rules.bonus_text({"attack": 2, "armor": -1}) == "+2 ATK, -1 ARM", "stat text")


func test_floors() -> void:
	var g := GameEngine.new()
	var preset: Dictionary = {"tera": {"active_slot": "a", "slots": [{"id": "a", "pilot": "Glass", "chassis": "light", "frame": "droid", "affinity": "earth",
		"loadout": {"rifle": "", "shield": "", "backpack": "", "shoulder": ""}}]}}
	check(g.new_match(Rules.load_default(), [], preset)["ok"], "match with a bare mech")
	for u in g.units_of(0):
		if u.is_commander():
			check(u.armor >= 0 and u.attack >= 1 and u.move >= 1 and u.attack_range >= 1, "stats never drop below the floors")
			check(u.hp == u.max_hp, "starts at full HP")


func test_validation() -> void:
	var r: Rules = Rules.load_default()
	var ro: Dictionary = PilotRoster.default_roster(r)
	check(PilotRoster.validate(ro, r)["ok"], "default roster valid")
	var p: Dictionary = ro["pilots"][0]
	p["frame"] = "atlas"   # heavy line on a medium chassis
	check(not PilotRoster.validate(ro, r)["ok"], "line must fit the chassis")
	p["frame"] = r.frames_for_chassis(str(p["chassis"]))[0]
	p["loadout"] = {"rifle": "shield_tower"}
	check(not PilotRoster.validate(ro, r)["ok"], "a shield cannot go in the rifle slot")
	p["loadout"] = {"rifle": "rifle_shotgun"}
	p["paint"] = {"body": "not a colour"}
	check(not PilotRoster.validate(ro, r)["ok"], "paint must be a colour")
	p["paint"] = {"body": "#80c8ff"}
	check(PilotRoster.validate(ro, r)["ok"], "good loadout and paint pass")


func test_hangar_screen_flow() -> void:
	var h := Hangar.new()
	root.add_child(h)
	h.open()
	check(h.visible and (h.roster["pilots"] as Array).size() == 4, "opens on the default roster")
	h.pick_pilot(0)
	var p: Dictionary = h._pilot()
	var lines: Array = h.rules.frames_for_chassis(str(p["chassis"]))
	h.set_line(str(lines[-1]))
	check(str(p["frame"]) == str(lines[-1]), "line switch within the chassis")
	h.set_line("atlas" if str(p["chassis"]) != "heavy" else "droid")
	check(str(p["frame"]) == str(lines[-1]), "a line outside the chassis is refused")
	h.set_item("rifle", "rifle_shotgun")
	h.set_item("rifle", "shield_tower")
	check(str(h.loadout_of(p)["rifle"]) == "rifle_shotgun", "wrong-slot item refused")
	h.set_item("backpack", "")
	h.set_paint("rifle", "#ff8a7a")
	check(str(h.paint_of(p)["rifle"]) == "#ff8a7a" and h.dirty, "paint one piece")
	check(h.keep_loadout("Red shotgun"), "keep a named loadout")
	check(h.keep_loadout("Red shotgun") and h.saved_loadouts.size() == 1, "same name updates instead of duplicating")
	h.pick_pilot(2)
	h.apply_loadout(0)
	var p2: Dictionary = h._pilot()
	check(str(h.loadout_of(p2)["rifle"]) == "rifle_shotgun" and str(h.paint_of(p2)["rifle"]) == "#ff8a7a", "apply a kept loadout to another pilot")
	check(str(p2["frame"]) in h.rules.frames_for_chassis(str(p2["chassis"])), "applied line still fits that pilot's chassis")
	h.reset_paint()
	check(h.paint_of(p2).is_empty(), "factory colours")
	check(h.save_hangar() and not PilotRoster.load_saved().is_empty(), "SAVE HANGAR writes the roster")
	check((Storage.load_json(Hangar.LOADOUTS_FILE).get("loadouts", []) as Array).size() == 1, "kept loadouts on disk")
	var h2 := Hangar.new()
	root.add_child(h2)
	h2.open()
	check(h2.saved_loadouts.size() == 1 and str(h2.loadout_of(h2.roster["pilots"][0])["rifle"]) == "rifle_shotgun", "reopening shows the saved hangar")
	h2.delete_loadout(0)
	check(h2.saved_loadouts.is_empty(), "delete a kept loadout")
	h.free()
	h2.free()


func test_battle_uses_hangar() -> void:
	var r: Rules = Rules.load_default()
	var ro: Dictionary = PilotRoster.load_saved()
	var p: Dictionary = ro["pilots"][0]
	ro["active"] = str(p["id"])
	PilotRoster.save(ro)
	var g := GameEngine.new()
	check(g.new_match(r, [], PilotRoster.battle_presets(r))["ok"], "battle starts with the hangar roster")
	var cmd = null
	for u in g.units_of(0):
		if u.is_commander():
			cmd = u
	var frame: String = str(p["frame"])
	var base: Dictionary = r.commander_stats("tera", str(p["chassis"]))
	var b: Dictionary = r.loadout_bonus(frame, p["loadout"])
	check(cmd != null and cmd.loadout == p["loadout"] and cmd.paint == p.get("paint", {}), "commander carries the hangar loadout and paint")
	check(cmd.attack == maxi(1, int(base["attack"]) + int(b["attack"])) and cmd.max_hp == maxi(1, int(base["hp"]) + int(b["hp"])), "loadout stats applied")
	check(cmd.asset.contains("/%s_mk1" % frame), "commander uses the chosen mech line art")


func test_saved_battle_keeps_loadout() -> void:
	var r: Rules = Rules.load_default()
	var g := GameEngine.new()
	g.new_match(r, [], PilotRoster.battle_presets(r))
	SaveGame.save(g, "slot_1", "standard", "hotseat")
	var res: Dictionary = SaveGame.load_slot("slot_1")
	check(res["ok"] and (res["game"] as GameEngine).snapshot() == g.snapshot(), "loadouts and paint survive save/load")

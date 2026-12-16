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
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	Storage.root = "user://test_hangar"
	_wipe()
	var tests: Array[String] = ["test_default_loadout_changes_nothing", "test_swaps_change_stats", "test_floors",
		"test_validation", "test_hangar_screen_flow", "test_battle_uses_hangar", "test_saved_battle_keeps_loadout", "test_colour_schemes"]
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
	check(str(lo.get("shield", "x")) == "", "rifles take both hands: default loadouts carry no shield")
	check(r.fit_hands({"rifle": "rifle_plasma", "shield": "shield_tower"})["shield"] == "", "a rifle drops the shield")
	check(r.fit_hands({"rifle": "sword_katana", "shield": "shield_tower"})["shield"] == "shield_tower", "a sword keeps the shield")
	lo["rifle"] = "sword_katana"
	lo["shield"] = "shield_tower"
	b = r.loadout_bonus("biomech", lo)
	check(int(b["armor"]) == 2 and int(b["move"]) == 0, "katana + tower shield: +2 ARM, MOV even (%s)" % str(b))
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
	var by_class: Dictionary = {}
	for i in (h.roster["pilots"] as Array).size():
		by_class[h.class_of(h.roster["pilots"][i])] = i
	check(by_class.has("melee") and by_class.has("assault") and by_class.has("heavy") and by_class.has("sniper"), "default roster has one pilot per class")
	# Vanguard (melee): weapon + shield, no guns.
	h.pick_pilot(int(by_class["melee"]))
	var pm: Dictionary = h._pilot()
	h.set_item("rifle", "sword_chain")
	h.set_item("rifle", "shield_tower")
	check(str(h.loadout_of(pm)["rifle"]) == "sword_chain", "wrong-slot item refused")
	h.set_item("shield", "shield_buckler")
	check(str(h.loadout_of(pm)["shield"]) == "shield_buckler" and str(h.loadout_of(pm)["rifle"]) == "sword_chain", "a sword goes with the shield")
	h.set_item("rifle", "rifle_shotgun")
	check(str(h.loadout_of(pm)["rifle"]) == "sword_chain", "Vanguard can't take a gun")
	# Warden (assault): swords or assault rifles, no shield.
	h.pick_pilot(int(by_class["assault"]))
	var p1: Dictionary = h._pilot()
	h.set_item("rifle", "rifle_shotgun")
	check(str(h.loadout_of(p1)["rifle"]) == "rifle_shotgun", "Warden takes an assault gun")
	h.set_item("shield", "shield_buckler")
	check(str(h.loadout_of(p1)["shield"]) == "", "Warden can't take a shield")
	h.set_item("rifle", "rifle_gatling")
	check(str(h.loadout_of(p1)["rifle"]) == "rifle_shotgun", "Warden can't take the Bastion gatling")
	h.set_item("rifle", "sword_katana")
	check(str(h.loadout_of(p1)["rifle"]) == "sword_katana", "Warden takes a sword")
	h.set_item("rifle", "rifle_shotgun")
	h.set_item("backpack", "")
	h.set_paint("rifle", "#ff8a7a")
	check(str(h.paint_of(p1)["rifle"]) == "#ff8a7a" and h.dirty, "paint one piece")
	check(h.keep_loadout("Red shotgun"), "keep a named loadout")
	check(h.keep_loadout("Red shotgun") and h.saved_loadouts.size() == 1, "same name updates instead of duplicating")
	# Bastion (heavy): a kept Warden loadout falls back to the heavy weapon.
	h.pick_pilot(int(by_class["heavy"]))
	h.apply_loadout(0)
	var p2: Dictionary = h._pilot()
	check(str(h.loadout_of(p2)["rifle"]) == "" and str(h.loadout_of(p2)["backpack"]) == "bp_missile_rack" and str(h.paint_of(p2)["rifle"]) == "#ff8a7a", "kept loadout on a Bastion: fists + back missiles, same paint")
	check(str(p2["frame"]) in h.rules.frames_for_chassis(str(p2["chassis"])), "applied line still fits that pilot's chassis")
	h.set_item("rifle", "rifle_rocket")
	check(str(h.loadout_of(p2)["rifle"]) == "", "Bastion holds no hand weapon (fists only)")
	h.set_item("backpack", "bp_jumpjet")
	check(str(h.loadout_of(p2)["backpack"]) == "bp_missile_rack", "Bastion keeps its missile launcher")
	h.pick_pilot(int(by_class["sniper"]))
	h.set_item("rifle", "rifle_antimat")
	check(str(h.loadout_of(h._pilot())["rifle"]) == "rifle_antimat", "Lancer takes the giant rifle")
	h.set_item("rifle", "rifle_shotgun")
	check(str(h.loadout_of(h._pilot())["rifle"]) == "rifle_antimat", "Lancer can't take a shotgun")
	h.pick_pilot(int(by_class["heavy"]))
	h.reset_paint()
	check(h.paint_of(p2).is_empty(), "factory colours")
	check(h.save_hangar() and not PilotRoster.load_saved().is_empty(), "SAVE HANGAR writes the roster")
	check((Storage.load_json(Hangar.LOADOUTS_FILE).get("loadouts", []) as Array).size() == 1, "kept loadouts on disk")
	var h2 := Hangar.new()
	root.add_child(h2)
	h2.open()
	check(h2.saved_loadouts.size() == 1 and str(h2.loadout_of(h2.roster["pilots"][int(by_class["assault"])])["rifle"]) == "rifle_shotgun", "reopening shows the saved hangar")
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


func test_colour_schemes() -> void:
	_wipe()
	var h := Hangar.new()
	root.add_child(h)
	h.open()
	var schemes: Array = h.rules.get_value(["hangar", "schemes"], [])
	check(schemes.size() >= 6, "scheme presets in data")
	var crimson: Dictionary = {}
	for sc in schemes:
		if str(sc["id"]) == "crimson_guard":
			crimson = sc
	h.pick_pilot(0)
	h.roster["active"] = str(h._pilot()["id"])
	h.set_scheme(crimson)
	var pt: Dictionary = h.paint_of(h._pilot())
	check(str(pt.get("primary", "")) == str(crimson["primary"]) and str(pt.get("lights", "")) == str(crimson["lights"]), "pilot mech wears the scheme")
	h.set_scheme_color("accent", "")
	check(not h.paint_of(h._pilot()).has("accent") and h.paint_of(h._pilot()).has("primary"), "one part back to as drawn")
	h.set_mode("units")
	var ids: Array = h.unit_ids()
	check(ids.size() >= 6 and not ("tera_earth_2" in ids and "tera_earth_1" in ids), "one entry per TERA unit type")
	h.pick_unit("tera_earth_1")
	h.set_scheme(crimson)
	check(h.unit_schemes.has("tera_earth_1") and h.unit_schemes.has("tera_earth_2"), "both Sentinel tiers take the scheme")
	h.scheme_all_units()
	check(h.unit_schemes.has("tera_droid_a") and str(h.unit_schemes["tera_droid_a"]["primary"]) == str(crimson["primary"]), "use on every unit type")
	check(h.save_hangar(), "save")
	check(Hangar.load_unit_schemes().has("tera_droid_b"), "unit schemes on disk")
	var r: Rules = Rules.load_default()
	var g := GameEngine.new()
	g.new_match(r, [], PilotRoster.battle_presets(r))
	var cmd = null
	for u in g.units_of(0):
		if u.is_commander():
			cmd = u
	check(str(cmd.paint.get("primary", "")) == str(crimson["primary"]), "the battle mech carries its scheme")
	# Recolour itself: hazard gold changes, transparent stays transparent, cached.
	var t: Texture2D = load("res://assets/units/droids_v1/droid_a.png")
	var t2: Texture2D = PaintSwap.swap(t, {"accent": "#40a0ff", "primary": "#7a2a30"})
	check(t2 != t and PaintSwap.swap(t, {"accent": "#40a0ff", "primary": "#7a2a30"}) == t2, "swapped texture cached")
	check(PaintSwap.swap(t, {}) == t, "no scheme = original art")
	var a: Image = t.get_image()
	var b: Image = t2.get_image()
	a.convert(Image.FORMAT_RGBA8)
	var gold_before: int = 0
	var gold_after: int = 0
	var alpha_same: bool = true
	for y in a.get_height():
		for x in a.get_width():
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			alpha_same = alpha_same and is_equal_approx(ca.a, cb.a)
			if ca.a > 0 and ca.h > 0.07 and ca.h < 0.18 and ca.s > 0.45 and ca.v > 0.3:
				gold_before += 1
			if cb.a > 0 and cb.h > 0.07 and cb.h < 0.18 and cb.s > 0.45 and cb.v > 0.3:
				gold_after += 1
	check(gold_before > 10 and gold_after == 0 and alpha_same, "gold stripes recoloured, shape unchanged (%d -> %d)" % [gold_before, gold_after])
	h.free()

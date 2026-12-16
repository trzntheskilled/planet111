extends SceneTree
## Art wiring tests (v0.12.0), headless:
##   godot --headless --path . -s res://tests/run_art_tests.gd
## Every sprite, animation strip and arsenal item named in the data exists and has the size the
## data says, and new units come out of the engine with the right art and loadouts.

const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	var tests: Array[String] = ["test_support_sprites", "test_kaiju_stage_anims", "test_arsenal", "test_commander_loadouts", "test_anim_frames", "test_atlas_anims", "test_unit_anims"]
	for t in tests:
		current = t
		var before: int = failed
		call(t)
		print(("  ok    " if failed == before else "  FAIL  ") + t)
	print("\n%d checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("    [%s] %s" % [current, msg])


func _tex(path: String) -> Texture2D:
	if not ResourceLoader.exists("res://" + path):
		return null
	return load("res://" + path) as Texture2D


func _check_strip(an: Dictionary, what: String) -> void:
	var t: Texture2D = _tex(str(an.get("sheet", "")))
	check(t != null, "%s sheet exists (%s)" % [what, an.get("sheet", "")])
	if t == null:
		return
	var n: int = int(an.get("frames", 1))
	check(t.get_width() >= n * int(an["w"]) and t.get_height() >= (int(an.get("row", 0)) + 1) * int(an["h"]), "%s sheet holds %d frames of %dx%d" % [what, n, int(an["w"]), int(an["h"])])
	check((an.get("ms", []) as Array).size() == n, "%s has one timing per frame" % what)


func test_support_sprites() -> void:
	var r: Rules = Rules.load_default()
	var ss: Dictionary = r.scenario.get("support_stats", {})
	for id in ss.keys():
		var a: String = str(ss[id].get("asset", ""))
		check(_tex(a) != null or _tex(str(ss[id].get("fallback_asset", ""))) != null, "%s art (or its stand-in) exists: %s" % [id, a])
		var sp: Variant = ss[id].get("sprite", null)
		if sp is Dictionary:
			var t: Texture2D = _tex(a)
			if t != null:
				check(t.get_width() == int(sp["cell"][0]) and t.get_height() == int(sp["cell"][1]), "%s still is %s px" % [id, str(sp["cell"])])
			for k in (sp.get("anims", {}) as Dictionary).keys():
				_check_strip(sp["anims"][k], "%s %s" % [id, k])
	check(str(ss["kaiju_fire_1"]["asset"]).ends_with("emberkin.png") and str(ss["kaiju_fire_2"]["asset"]).ends_with("ashbellow.png"), "Emberkin and Ashbellow use their own art")
	# v0.14.13: creator-approved Art Standard v2.1 redraws, 96 cell drawn 1:1 (old anims kept as anims_v1).
	for id in ["tera_droid_a", "tera_droid_b", "tera_droid_c", "kaiju_earth_1", "kaiju_earth_2", "kaiju_wind_2", "kaiju_water_2"]:
		var sp: Dictionary = ss[id]["sprite"]
		check(str(ss[id]["asset"]).begins_with("assets/units/units_v21/") and int(sp["scale"]) == 1 and int(sp["cell"][0]) == 96 and int(sp["feet"][1]) == 93, "%s: v2.1 sprite, 96 cell 1:1, feet 93" % id)
		check(str((sp.get("anims", {}) as Dictionary).get("idle", {}).get("sheet", "")).begins_with("assets/units/units_anim_v21/") and (sp.get("anims_v1", {}) as Dictionary).size() == 3, "%s: rebuilt v2.1 strips (old ones kept as anims_v1)" % id)


func test_kaiju_stage_anims() -> void:
	var r: Rules = Rules.load_default()
	var ln: Dictionary = r.kaiju_line("ashwing")
	for a in ln.get("stage_assets", []):
		check(_tex(str(a)) != null, "stage art exists: " + str(a))
	var sa: Array = ln.get("stage_anims", [])
	check(sa.size() == 3, "anims for all three stages")
	for st in sa.size():
		for k in ["idle", "walk", "attack"]:
			check((sa[st] as Dictionary).has(k), "Stage %d has %s" % [st + 1, k])
			if (sa[st] as Dictionary).has(k):
				_check_strip(sa[st][k], "Stage %d %s" % [st + 1, k])
				check(int(sa[st][k]["h"]) == int(ln["stage_native"][st]["size"]), "Stage %d %s frames match the stage cell" % [st + 1, k])


func test_arsenal() -> void:
	var r: Rules = Rules.load_default()
	var items: Dictionary = r.get_value(["arsenal", "items"], {})
	check(items.size() == 24, "24 arsenal items (16 + 4 swords + 4 class weapons)")
	for id in items.keys():
		check(_tex(str(items[id]["asset"])) != null, "item art " + id)
		check(str(items[id]["slot"]) in r.get_value(["arsenal", "slots"], []), "item slot " + id)
	for f in r.get_value(["mech_sprites", "frames"], []):
		for mk in [1, 2, 3]:
			check(_tex(str(r.get_value(["arsenal", "empty_path"], "")) % [f, mk]) != null, "empty-hand %s Mk %d" % [f, mk])
		check(r.get_value(["arsenal", "mounts", f], {}).size() == 4, "mount points for " + str(f))
		var lo: Dictionary = r.default_loadout(str(f))
		check(lo.size() == 4, "default loadout for " + str(f))
		check(str(lo["shield"]) == "" and bool(r.arsenal_item(str(lo["rifle"])).get("two_handed", false)), "%s carries a two-handed rifle and no shield" % f)
		for slot in lo.keys():
			if str(lo[slot]) != "":
				check(str(r.arsenal_item(str(lo[slot])).get("slot", "")) == slot, "%s %s fits its slot" % [f, slot])


func test_commander_loadouts() -> void:
	var g := GameEngine.new()
	g.new_match(Rules.load_default())
	for u in g.units.values():
		if u.is_commander() and g.players[u.owner].faction == "tera":
			check(u.loadout.size() == 4, "TERA commander arrives with its line's loadout")
		if u.is_commander() and g.players[u.owner].faction == "kaiju":
			check(u.loadout.is_empty(), "Kaiju carry no arsenal")


func test_anim_frames() -> void:
	var b := BoardView.new()
	var an: Dictionary = {"frames": 4, "ms": [100, 100, 100, 100], "loop": true}
	check(b._anim_frame(an, 0.0) == 0 and b._anim_frame(an, 0.15) == 1 and b._anim_frame(an, 0.45) == 0, "loops wrap")
	an["loop"] = false
	check(b._anim_frame(an, 9.0) == 3, "one-off actions hold their last frame")
	check(b._mech_parts("assets/units/mechs_v1/atlas_mk2.png") == ["atlas", 2], "mech line + Mk from the sprite path")
	check(b._mech_parts("assets/units/droids_v1/droid_a.png").is_empty(), "basic droids carry no arsenal")
	b.free()


func test_atlas_anims() -> void:
	const MechDraw = preload("res://scripts/ui/mech_draw.gd")
	var r: Rules = Rules.load_default()
	for line in ["atlas", "droid", "biomech", "angular"]:
		var la: Dictionary = r.get_value(["arsenal", "line_anims", line], {})
		check(not la.is_empty(), "%s has animation strips" % line)
		for mk in [1, 2, 3]:
			for kind in ["idle", "walk", "attack"]:
				var t: Texture2D = _tex(str(la["sheet"]) % [mk, kind])
				check(t != null and t.get_width() == 256 and t.get_height() == 64, "%s Mk %d %s: 4 frames of 64x64" % [line, mk, kind])
				check((la["ms"][kind] as Array).size() == 4 and (la["mount_offsets"][kind] as Array).size() == 4, "%s %s timings and mount offsets" % [line, kind])
		check(_tex(str(la["muzzle"]["sheet"])) != null, "%s muzzle flash exists" % line)
	check(MechDraw.anim_frame(r, "atlas", "idle", 0.0) == 0 and MechDraw.anim_frame(r, "atlas", "idle", 1.08) == 0, "idle loops (1.08 s)")
	check(MechDraw.anim_frame(r, "atlas", "attack", 9.0) == 3, "attack holds its last frame")
	check(MechDraw.anim_frame(r, "nonexistent", "idle", 0.0) == -1, "lines without strips stay still")


func test_unit_anims() -> void:
	var r: Rules = Rules.load_default()
	var n: int = 0
	for id in ["tera_droid_a", "tera_droid_b", "tera_droid_c", "tera_earth_1", "tera_fire_1", "kaiju_earth_1", "kaiju_wind_2", "tera_wind_2", "kaiju_water_2", "tera_water_2"]:
		var sp: Dictionary = r.support_stats(id).get("sprite", {})
		# v2.1 units keep their old strips in anims_v1 / muzzle_v1 until they are rebuilt.
		var an: Dictionary = sp.get("anims", {})
		var cw: int = int(sp.get("cell", [64, 64])[0])
		for kind in ["idle", "walk", "attack"]:
			var a: Dictionary = an.get(kind, {})
			var t: Texture2D = _tex(str(a.get("sheet", "")))
			check(t != null and t.get_width() == cw * 4 and t.get_height() == cw and int(a.get("w", 0)) == cw and (a.get("ms", []) as Array).size() == 4, "%s %s strip: 4 frames of %dx%d" % [id, kind, cw, cw])
		check(not bool(an.get("attack", {}).get("loop", true)), "%s attack plays once" % id)
		if sp.has("muzzle"):
			n += 1
			check(_tex(str(sp["muzzle"]["sheet"])) != null and (sp["muzzle"]["at"] as Array).size() == 2, "%s muzzle flash point" % id)
	check(n == 7, "the seven gun units have a muzzle flash (got %d)" % n)

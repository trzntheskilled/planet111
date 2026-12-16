extends SceneTree
## Save & Resume tests (v0.11.0), headless:
##   godot --headless --path . -s res://tests/run_save_tests.gd
## Saves go to user://test_saves/ and are deleted afterwards, never touching real saves.

const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const SimpleAI = preload("res://scripts/ai/simple_ai.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")

var passed: int = 0
var failed: int = 0
var current: String = ""


func _init() -> void:
	Storage.root = "user://test_saves"
	_wipe()
	var tests: Array[String] = [
		"test_roundtrip_fresh", "test_roundtrip_every_scenario_midgame", "test_resume_plays_identically",
		"test_slot_files", "test_latest_and_over", "test_bad_files", "test_ai_flags_follow_mode",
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
	var d := DirAccess.open(Storage.path("saves"))
	if d != null:
		for f in d.get_files():
			d.remove(f)
	DirAccess.remove_absolute(Storage.path("saves"))


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("    [%s] %s" % [current, msg])


func _game(sid: String, ai: Array = [0, 1]) -> GameEngine:
	var g := GameEngine.new()
	var r: Dictionary = g.new_match(CustomMaps.rules_for(sid), ai)
	check(r["ok"], "new match %s: %s" % [sid, str(r.get("error", ""))])
	return g


## Round trip through the same text a save file holds.
func _clone(g: GameEngine, ai: Array = [0, 1]) -> GameEngine:
	var text: String = Marshalls.variant_to_base64(g.save_state())
	var g2 := GameEngine.new()
	var r: Dictionary = g2.load_state(Rules.load_default(), Marshalls.base64_to_variant(text), ai)
	check(r["ok"], "load_state: " + str(r.get("error", "")))
	return g2


func _scenario_ids() -> Array[String]:
	var out: Array[String] = []
	for sc in Rules.load_default().get_value(["scenarios"], []):
		out.append(str(sc["id"]))
	return out


func _play(g: GameEngine, turns: int) -> void:
	var ai := SimpleAI.new()
	for i in turns:
		if g.is_over():
			return
		ai.take_turn(g)


func test_roundtrip_fresh() -> void:
	var g := _game("standard")
	var g2 := _clone(g)
	check(g.snapshot() == g2.snapshot(), "fresh match snapshot survives save/load")
	check(g2.log_lines == g.log_lines, "log survives")


func test_roundtrip_every_scenario_midgame() -> void:
	for sid in _scenario_ids():
		var g := _game(sid)
		for step in 6:
			_play(g, 3)
			var g2 := _clone(g)
			check(g.snapshot() == g2.snapshot(), "%s after %d turns: snapshot matches" % [sid, (step + 1) * 3])
			# research, reserves and Kaiju lines are part of the snapshot; spot-check typed fields too
			for i in g.players.size():
				check(g2.players[i].research == g.players[i].research, "%s research p%d" % [sid, i])
				check(g2.players[i].reserve == g.players[i].reserve, "%s reserve p%d" % [sid, i])
			for k in g.units.keys():
				check(g2.units.has(k) and g2.units[k].targets == g.units[k].targets and g2.units[k].domain == g.units[k].domain, "%s unit %d fields" % [sid, k])


func test_resume_plays_identically() -> void:
	for sid in _scenario_ids():
		var g := _game(sid)
		_play(g, 8)
		var g2 := _clone(g)
		_play(g, 14)
		_play(g2, 14)
		check(g.snapshot() == g2.snapshot(), "%s: a resumed battle plays out exactly like the original" % sid)
		check(g.next_unit_id == g2.next_unit_id, "%s: unit ids continue" % sid)


func test_slot_files() -> void:
	var g := _game("standard", [1])
	g.cmd_end_turn()
	check(SaveGame.save(g, "slot_2", "standard", "ai_kaiju"), "save to slot 2")
	check(not SaveGame.save(g, "slot_99", "standard", "ai_kaiju"), "unknown slot refused")
	var h: Dictionary = SaveGame.info("slot_2")
	check(not h.is_empty() and str(h["mode"]) == "ai_kaiju" and int(h["turn"]) == g.turn, "header readable")
	check(not h.has("state"), "info() leaves out the match itself")
	check(not SaveGame.has_save("slot_1"), "slot 1 still empty")
	var r: Dictionary = SaveGame.load_slot("slot_2")
	check(r["ok"], "load slot 2")
	if r["ok"]:
		check((r["game"] as GameEngine).snapshot() == g.snapshot(), "file round trip matches")
		check(str(r["mode"]) == "ai_kaiju" and str(r["scenario_id"]) == "standard", "mode and map remembered")
	SaveGame.remove("slot_2")
	check(not SaveGame.has_save("slot_2"), "slot removed")


func test_latest_and_over() -> void:
	_wipe()
	check(SaveGame.latest_slot() == "", "no saves -> no CONTINUE")
	var g := _game("standard")
	SaveGame.save(g, "slot_1", "standard", "hotseat")
	OS.delay_msec(1100)
	_play(g, 2)
	SaveGame.save(g, SaveGame.AUTO, "standard", "hotseat")
	check(SaveGame.latest_slot() == SaveGame.AUTO, "newest save wins")
	g.winner = 0
	g.win_reason = "test"
	OS.delay_msec(1100)
	SaveGame.save(g, "slot_3", "standard", "hotseat")
	check(SaveGame.latest_slot() == SaveGame.AUTO, "finished battles are not offered to CONTINUE")


func test_bad_files() -> void:
	Storage.save_json("saves/slot_4.json", {"state": "not a match"})
	check(not SaveGame.load_slot("slot_4")["ok"], "damaged save refused")
	Storage.save_json("saves/slot_5.json", {"state": Marshalls.variant_to_base64({"format": 99})})
	var r: Dictionary = SaveGame.load_slot("slot_5")
	check(not r["ok"] and str(r["error"]).contains("version"), "future-format save refused politely")


func test_ai_flags_follow_mode() -> void:
	var g := _game("standard", [])
	SaveGame.save(g, "slot_1", "standard", "ai_tera")
	var r: Dictionary = SaveGame.load_slot("slot_1")
	check(r["ok"] and (r["game"] as GameEngine).players[0].is_ai and not (r["game"] as GameEngine).players[1].is_ai, "ai_tera: computer runs TERA after loading")

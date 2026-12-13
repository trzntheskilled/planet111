extends SceneTree
## Animation UI tests (v0.12.0). Needs a window:  godot --path . -s res://tests/run_anim_ui_tests.gd

const Storage = preload("res://scripts/front_end/storage.gd")

var passed: int = 0
var failed: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  ok    " + msg)
	else:
		failed += 1
		printerr("  FAIL  " + msg)


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		print("UI tests need a window. Run without --headless. Skipped.")
		quit(2)
		return
	Storage.root = "user://test_anim_ui"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.autosave_enabled = false
	main._start("ai_kaiju")
	await process_frame
	var g = main.game
	var cmd = null
	for u in g.units_of(0):
		if u.is_commander():
			cmd = u
	var dests: Array = g.reachable(cmd).keys()
	dests.erase(cmd.cell)
	var dest: Vector2i = dests[0]
	g.cmd_move(cmd.id, dest)
	main._refresh()
	var act: Dictionary = main.board.current_action(cmd.id)
	check(act.get("kind", "") == "walk" and act["from"] != dest, "a move plays a walk from the old hex")
	await create_timer(float(act.get("dur", 0.4)) + 0.2).timeout
	check(main.board.current_action(cmd.id).is_empty(), "the walk ends on the new hex")

	# Emberkin next to the commander attacks: its attack strip plays once.
	var em = g._new_unit(1, "support", "kaiju_fire_1", "Emberkin", dest + Vector2i(1, 0), g.rules.support_stats("kaiju_fire_1"))
	main._refresh()
	check(main.board.unit_anims(em).has("idle"), "Emberkin has idle / walk / attack strips")
	em.ap = 2
	em.attacks_made = 0
	main._refresh()
	g.active = 1
	var r: Dictionary = g.cmd_attack(em.id, cmd.id)
	g.active = 0
	main._refresh()
	check(r["ok"] and main.board.current_action(em.id).get("kind", "") == "attack", "an attack plays the attack strip")
	var dur: float = float(main.board.current_action(em.id).get("dur", 0))
	check(absf(dur - 0.86) < 0.01, "attack lasts as long as its frames (0.86 s)")
	await create_timer(dur + 0.2).timeout
	check(main.board.current_action(em.id).is_empty(), "then it returns to idle")
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

extends SceneTree
## Hollow Earth ritual chamber tests (v0.14.8). Needs a window:
##   godot --path . -s res://tests/run_chamber_tests.gd
## Looks per Kaiju line (wings module, hide / glow / wing colours), saving, and that battles use them.

const Storage = preload("res://scripts/front_end/storage.gd")
const KaijuLook = preload("res://scripts/ui/kaiju_look.gd")
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")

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
	Storage.root = "user://test_chamber"
	Storage.remove(KaijuLook.FILE)
	# Layers: all 4 elements x 3 stages, same size as the stage sprites.
	var sizes: Array = [96, 128, 160]
	for el in KaijuLook.ELEMENTS:
		for t in 3:
			var ps: Array = KaijuLook.layer_paths(el, t, el)
			var ok: bool = true
			for pth in ps:
				var tx: Texture2D = load("res://" + str(pth)) if ResourceLoader.exists("res://" + str(pth)) else null
				ok = ok and tx != null and tx.get_width() == sizes[t]
			check(ok, "%s stage %d body + wings layers (%d px)" % [el, t + 1, sizes[t]])
	check(not KaijuLook.needs_layers({"hide": "#141418"}, "fire"), "colour-only look keeps the animated art")
	check(KaijuLook.needs_layers({"wings": "water"}, "fire") and not KaijuLook.needs_layers({"wings": "fire"}, "fire"), "other element wings need the layers")
	var mix: Texture2D = KaijuLook.compose("fire", 2, {"wings": "wind"})
	check(mix != null and mix.get_width() == 160, "Stage III fire body with wind wings")
	var t0: Texture2D = load("res://assets/units/kaiju_v2/ashwing_s1_fire.png")
	var blue: Texture2D = PaintSwap.swap(t0, {"glow": "#40a0ff"})
	check(blue != t0 and blue.get_image().get_pixel(0, 0).a == t0.get_image().get_pixel(0, 0).a, "blue fire bird recolour")

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	check(main.menu_root.chamber_btn != null, "menu has the HOLLOW EARTH button")
	main.menu_root.chamber_btn.pressed.emit()
	await process_frame
	var ch = main.chamber
	check(ch.visible and not main.menu_root.visible, "the chamber opens")
	ch.pick_line("ashwing")
	ch.set_stage(2)
	check(ch.dais.tex != null and ch.dais.tex.get_width() == 160, "Stage III Ashwing on the dais")
	ch.set_color("glow", "#40a0ff")
	check(str(ch.look().get("glow", "")) == "#40a0ff" and ch.dais.tex != null, "glow colour")
	ch.set_wings("water")
	check(str(ch.look().get("wings", "")) == "water" and ch.dais.tex.get_width() == 160, "water wings on Ashwing")
	ch.set_wings("fire")
	check(not ch.look().has("wings"), "its own wings again")
	ch.set_mutation("horns", "2")
	ch.set_color("horns_color", "#ffd040")
	ch.set_mutation("spikes", "3")
	ch.set_mutation("scars", "1")
	check(str(ch.look().get("horns", "")) == "2" and ch.buttons.has("color:horns_color:1"), "horns grow, with their own colour row")
	var plain: Dictionary = {"wings": "fire"}
	var muts: Dictionary = {"horns": "2", "spikes": "3", "scars": "1"}
	check(KaijuLook.compose("fire", 2, muts).get_image().get_data() != KaijuLook.compose("fire", 2, plain).get_image().get_data(), "mutations change the Kaiju")
	var gold: Dictionary = muts.duplicate()
	gold["horns_color"] = "#ffd040"
	check(KaijuLook.compose("fire", 2, gold).get_image().get_data() != KaijuLook.compose("fire", 2, muts).get_image().get_data(), "horn colour recolours the horns")
	for kind in KaijuLook.MUTATIONS:
		for t in 3:
			for o in ["1", "2", "3"]:
				var mp: String = KaijuLook.mutation_path(kind, t, o)
				check(ResourceLoader.exists("res://" + mp), "%s exists" % mp)
	ch.set_wings("wind")
	ch.pick_line("stonewing")
	ch.set_color("hide", "#d8d8e0")
	await create_timer(0.2).timeout
	var shot: String = OS.get_environment("CHAMBER_SHOT")
	if shot != "":
		ch.pick_line("ashwing")
		await create_timer(0.2).timeout
		root.get_texture().get_image().save_png(shot)
	check(ch.save() and KaijuLook.load_all().has("ashwing") and KaijuLook.load_all().has("stonewing"), "BIND THE RITUAL saves both looks")
	ch.buttons["back"].pressed.emit()
	await process_frame
	check(main.menu_root.visible, "Back returns to the menu")
	main.autosave_enabled = false
	main._start("ai_tera")
	await process_frame
	check(main.board.kaiju_looks.has("ashwing") and str(main.board.kaiju_looks["ashwing"]["wings"]) == "wind", "the battle uses the chamber looks")
	await create_timer(0.3).timeout
	if OS.get_environment("CHAMBER_SHOT2") != "":
		for u in main.game.units_of(1):
			if u.is_commander():
				main._follow_cell(u.cell, true)
		await create_timer(0.3).timeout
		root.get_texture().get_image().save_png(OS.get_environment("CHAMBER_SHOT2"))
	ch.pick_line("ashwing")
	ch.reset_look()
	check(not ch.looks.has("ashwing"), "natural colours")
	Storage.remove(KaijuLook.FILE)
	print("\n%d UI checks passed, %d failed." % [passed, failed])
	quit(0 if failed == 0 else 1)

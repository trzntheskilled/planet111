extends SceneTree
const Leads = preload("res://scripts/front_end/lead_designs.gd")
const Game = preload("res://scripts/core/game_engine.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Brood = preload("res://scripts/front_end/brood_pick.gd")

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var menu = scene.menu_root
	menu.show_new_battle()
	await process_frame
	for i in range(Leads.BEASTS.size() - 1):
		menu.roster_row.get_child(i % menu.roster_row.get_child_count()).pressed.emit()
		menu.mech_row.get_child(menu.mech_row.get_child_count() - 2 + i % 2).pressed.emit()
		menu.kaiju_grid.get_child(4 + i).pressed.emit()
		var beast: String = Leads.BEASTS[i + 1]
		var mech: String = Leads.MECHS[menu.mech_choice]
		assert(menu.selected_line() == Leads.LINES[beast])
		scene._start("hotseat", i % 2 == 0)
		await process_frame
		var game = scene.game
		var copy := Game.new()
		assert(copy.load_state(Rules.load_default(), game.save_state(), [])["ok"])
		for g in [game, copy]:
			for side in 2:
				var found := false
				for unit in g.units_of(side):
					if not unit.is_commander():
						continue
					if side == 0:
						assert(unit.reserve_slot_id == menu.pilot_id)
					if side == 1:
						assert(unit.line == Leads.LINES[beast])
						if beast == "tentacle":
							assert(g.rules.kaiju_line(unit.line)["element"] == "void" and unit.tide_regen == 0)
						if beast == "leviathan":
							assert(g.rules.kaiju_line(unit.line)["element"] == "water" and unit.swim_deep)
					var id: String = mech if side == 0 else beast
					for tier in 3:
						unit.tier = tier
						var path := Leads.sprite(g, unit)
						assert(path.ends_with("/%s_%d.png" % [id, tier]))
						assert(load("res://" + path) != null)
					found = true
				assert(found)
		print("Verified ", mech, " / ", beast)
		scene._show_menu()
		menu.show_new_battle()
	for i in 4:
		menu.kaiju_grid.get_child(i).pressed.emit()
		menu.roster_row.get_child(i % menu.roster_row.get_child_count()).pressed.emit()
		menu.mech_row.get_child(0).pressed.emit()
		scene._start("hotseat", i % 2 == 1)
		await process_frame
		for u in scene.game.units_of(0):
			if u.is_commander():
				assert(u.reserve_slot_id == menu.pilot_id)
				assert(scene.game.players[0].slot(u.reserve_slot_id)["frame"] == menu.frame_id)
		for u in scene.game.units_of(1):
			if u.is_commander():
				assert(u.line == Brood.ORDER[i])
		scene._show_menu()
		menu.show_new_battle()
	print("LEAD TESTS PASSED")
	quit()

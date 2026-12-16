extends SceneTree
const Rules = preload("res://scripts/core/rules.gd")
const Game = preload("res://scripts/core/game_engine.gd")
const Broods = preload("res://scripts/core/broods.gd")
const Storage = preload("res://scripts/front_end/storage.gd")

func _init() -> void:
	call_deferred("run")

func run() -> void:
	Storage.root = "user://test_broods"
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var menu = scene.menu_root
	menu.show_new_battle()
	var portal = menu.portal
	for f in Broods.FACTIONS:
		menu.portal_btn.pressed.emit()
		portal._switch(f)
		assert(portal.art.visible and portal.art.texture != null)
		if f in ["void","energy"]:
			for tier in 3:
				portal.leaders.get_child(0).get_child(tier+1).pressed.emit()
				assert(portal.unit_name.text == ("Tentacle" if f == "void" else "Solar Lion") and portal.active_stage == tier)
		if f not in ["void","energy"]:
			for alt in [false, true]:
				for tier in 3:
					portal.leaders.get_child(int(alt)).get_child(tier+1).pressed.emit()
					assert(portal.active_stage == tier and portal.variant == alt)
					assert(portal.hero.texture != null)
					var preview := Game.new()
					assert(preview.new_match(Rules.load_default())["ok"])
					var slot := {"id":"preview","line":Broods.LINES[f],"name":"Preview","cls":"medium"}
					var unit = preview._spawn_commander(preview.players[1], slot, Vector2i.ZERO, 2)
					if tier > 0:
						unit.status_target = tier
						unit.saved_armor = unit.armor
						preview._finish_upgrade(unit)
					var expected := [unit.max_hp,unit.attack,unit.armor,unit.move,unit.get("attack_range"),unit.actions]
					for j in 6:
						assert(portal.stats[j].text == str(expected[j]),str([f,tier,j,expected[j],portal.stats[j].text]))
		portal._leader(true)
		var palette := {}
		for i in 6:
			portal.buttons[i].pressed.emit()
			for n in portal.choices.size():
				portal.profiles.get_child(n).pressed.emit()
				var st = portal.rules.support_stats(portal.choices[n]["id"])
				assert(portal.stats[0].text == str(int(st.hp)))
				assert(portal.stats[1].text == str(int(st.attack)))
				assert(portal.stats[2].text == str(int(st.armor)))
				assert(portal.stats[3].text == str(int(st.move)))
				assert(portal.stats[4].text.ends_with(str(int(st.range))))
				assert(portal.stats[5].text == str(int(st.get("actions",2))))
			portal._paint(Color("#29f0bc"))
			var path := Broods.asset(f,i)
			assert(portal.hero.texture.get_image().get_data() != load("res://" + path).get_image().get_data())
			palette[path] = portal.colors[path]
		portal.apply_button.pressed.emit()
		assert(menu.brood_faction() == f)
		assert(Storage.load_json(Broods.FILE) == menu.brood_colors)
		for i in 6:
			var g := Game.new()
			var rules := Rules.load_default()
			Broods.apply(rules,f,palette)
			assert(g.new_match(rules)["ok"])
			g.active = 1
			g.players[1].resource = 100
			var element: String = ["fire","water","earth","wind","fire","earth"][i]
			var id: String = "kaiju_" + Broods.ELEMENTS[i] + "_1"
			var n = null
			for node in g.nodes:
				if node.element == element and not node.is_hq and (element != "water" or node.has_dock()):
					n = node
					break
			assert(n != null,element)
			n.owner = 1
			for u in g.units.values().duplicate():
				if u.cell in [n.cell,n.dock]:
					g.units.erase(u.id)
			var next: int = g.next_unit_id
			var result := g.cmd_recruit(n.id,id)
			assert(result["ok"],str(result))
			var copy := Game.new()
			assert(copy.load_state(Rules.load_default(),g.save_state())["ok"])
			assert(copy.units[next].asset == Broods.asset(f,i))
			assert(copy.units[next].display_name == Broods.NAMES[f][i])
			assert(copy.rules.scenario["brood_colors"] == palette)
			assert(copy.rules.catalog_entry(element,"kaiju",id)["name"] == Broods.NAMES[f][i])
		print(f, " six recruits and saves passed")
	print("BROOD TESTS PASSED")
	quit()

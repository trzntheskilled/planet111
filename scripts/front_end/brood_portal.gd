extends Control
const Broods = preload("res://scripts/core/broods.gd")
const S = preload("res://scripts/front_end/fe_style.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
signal chosen(faction: String, use_variant: bool, colors: Dictionary)
var faction := "fire"
var variant := false
var index := 0
var colors: Dictionary = {}
var art: TextureRect
var gallery: Control
var specimen: TextureRect
var caption: Label
var halo: TextureRect
var tabs: HBoxContainer
const Rules = preload("res://scripts/core/rules.gd")
const Leads = preload("res://scripts/front_end/lead_designs.gd")
var leaders: VBoxContainer
var rules: Rules
var base_rules: Rules
var stats: Array[Label] = []
var profiles: HBoxContainer
var choices: Array = []
var reset: Button
var color_label: Label
var active_stage := -1
var profile_index := 0
var cards: HBoxContainer
var hero: TextureRect
var title: Label
var unit_name: Label
var source: Label
var hint: Label
var picker: ColorPickerButton
var buttons: Array[Button] = []
var portraits: Array[TextureRect] = []
var apply_button: Button


func _at(c: Control, x: int, y: int, w: int, h: int) -> void:
	add_child(c)
	c.position = Vector2(x,y)
	c.size = Vector2(w,h)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("#0b111f")
	add_child(S.full_rect(bg))
	art = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(S.full_rect(art))
	gallery = Control.new()
	_at(gallery, 350, 60, 930, 490)
	halo = TextureRect.new()
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color.TRANSPARENT])
	glow.width = 512
	glow.height = 256
	halo.texture = glow
	gallery.add_child(S.full_rect(halo))
	specimen = TextureRect.new()
	specimen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	specimen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	specimen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	specimen.position = Vector2(273, 0)
	specimen.size = Vector2(384,384)
	gallery.add_child(specimen)
	caption = S.heading("", 28)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0,407)
	caption.size = Vector2(930,50)
	gallery.add_child(caption)
	var panel := ColorRect.new()
	panel.color = Color("#0c1023e8")
	_at(panel, 0, 0, 348, 720)
	_at(S.label("KAIJU   /   FACTION PORTALS", 14, S.GOLD), 26, 21, 300, 24)
	title = S.heading("", 32)
	_at(title, 24, 47, 310, 48)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_at(tabs, 365, 15, 889, 40)
	_at(S.label("COMMANDERS    /    PREVIEW STAGE", 13, S.TEXT_DIM), 24, 90, 310, 22)
	leaders = VBoxContainer.new()
	leaders.add_theme_constant_override("separation", 4)
	_at(leaders, 24, 116, 304, 104)
	unit_name = S.heading("", 22)
	_at(unit_name, 23, 224, 300, 32)
	source = S.label("", 14, S.GOLD)
	_at(source, 24, 256, 300, 22)
	hero = TextureRect.new()
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_at(hero, 226, 218, 96, 62)
	profiles = HBoxContainer.new()
	_at(profiles, 22, 282, 300, 34)
	for j in 6:
		var x := 22 + (j % 3) * 102
		var y := 327 + (j / 3) * 58
		var tile := ColorRect.new()
		tile.color = Color("#1b2943")
		_at(tile, x, y, 96, 53)
		var tag := S.label(["HP","ATTACK","ARMOR","MOVE","RANGE","ACTIONS"][j], 11, S.TEXT_DIM)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_at(tag, x, y + 3, 96, 16)
		var value := S.label("", 21, S.TEXT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_at(value, x, y + 18, 96, 31)
		stats.append(value)
	hint = S.label("", 14, S.TEXT_DIM, true)
	_at(hint, 24, 446, 303, 55)
	color_label = S.label("UNIT COLOR", 12, S.TEXT_DIM)
	_at(color_label, 24, 507, 298, 21)
	picker = ColorPickerButton.new()
	picker.edit_alpha = false
	picker.color_changed.connect(_paint)
	_at(picker, 24, 531, 147, 40)
	reset = S.plate_button("Original", 142, 40)
	reset.pressed.connect(func() -> void:
		colors.erase(Broods.asset(faction,index))
		_select(index, profile_index))
	_at(reset, 182, 531, 142, 40)
	apply_button = S.gold_button("USE BROOD", 296, 48)
	apply_button.pressed.connect(_apply)
	_at(apply_button, 25, 605, 296, 48)
	var back := S.plate_button("Cancel", 296, 39)
	back.pressed.connect(hide)
	_at(back, 25, 662, 296, 39)
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	_at(cards, 364, 555, 896, 148)
	for i in 6:
		var b := Button.new()
		b.custom_minimum_size = Vector2(142,148)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_select.bind(i))
		cards.add_child(b)
		buttons.append(b)
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.position = Vector2(20,0)
		pic.size = Vector2(102,97)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		portraits.append(pic)
		for j in 2:
			var label := S.label("", 15 if j == 0 else 12, S.TEXT if j == 0 else S.GOLD)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = Vector2(0,97+22*j)
			label.size = Vector2(142,22)
			b.add_child(label)


func open(group: String, use_variant: bool, saved: Dictionary, scenario: Rules = null) -> void:
	base_rules = scenario if scenario != null else Rules.load_default()
	colors = saved.duplicate(true)
	variant = use_variant
	show()
	_switch(group)


func _switch(group: String) -> void:
	faction = group
	rules = Rules.new()
	rules.proto = base_rules.proto
	rules.scenario = base_rules.scenario.duplicate(true)
	Broods.apply(rules, group, colors)
	art.visible = ResourceLoader.exists("res://assets/ui/realms/%s.png" % group)
	art.texture = load("res://assets/ui/realms/%s.png" % group) if art.visible else null
	art.offset_left = 39 if group in ["water","wind"] else 0
	art.offset_right = art.offset_left
	art.offset_top = 22 if group in ["earth","wind"] else 0
	art.offset_bottom = art.offset_top
	if group in ["void","energy"]:
		variant = true
	gallery.visible = not art.visible
	halo.modulate = Color({"earth":"805328","water":"145a80","wind":"246566","void":"52298a"}.get(group,"10131c"))
	title.text = group.to_upper() + (" REALM" if art.visible else " BROOD")
	for row in [tabs, leaders]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	for id in Broods.FACTIONS:
		var tab := S.gold_button(id.capitalize(), 119, 40) if id == group else S.plate_button(id.capitalize(), 119, 40)
		tab.pressed.connect(_switch.bind(id))
		tabs.add_child(tab)
	_build_leaders()
	for i in 6:
		buttons[i].get_child(1).text = Broods.NAMES[group][i]
		buttons[i].get_child(2).text = Broods.ELEMENTS[i].to_upper()
		portraits[i].texture = Broods.texture(Broods.asset(group,i), colors)
	_select(0)


func _leader(alt: bool) -> void:
	_stage(alt, 0)


func _build_leaders() -> void:
	for child in leaders.get_children():
		leaders.remove_child(child)
		child.queue_free()
	var group := faction
	for alt in [false, true]:
		if faction in ["void","energy"] and not alt:
			continue
		var row := HBoxContainer.new()
		leaders.add_child(row)
		var selected: bool = alt == variant
		var name_text := _commander_name(alt)
		var pick := S.gold_button(name_text, 125, 48) if selected else S.plate_button(name_text, 125, 48)
		pick.add_theme_font_size_override("font_size", 14)
		pick.pressed.connect(_leader.bind(alt))
		row.add_child(pick)
		for tier in 3:
			var b := Button.new()
			b.custom_minimum_size = Vector2(54,48)
			b.icon = load("res://" + _stage_path(alt, tier))
			b.expand_icon = true
			var numeral := S.label(["I","II","III"][tier], 10, S.TEXT)
			numeral.add_theme_color_override("font_outline_color", Color.BLACK)
			numeral.add_theme_constant_override("outline_size", 4)
			numeral.position = Vector2(4,32)
			numeral.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(numeral)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.tooltip_text = name_text + "   /   Stage " + ["I","II","III"][tier]
			b.pressed.connect(_stage.bind(alt,tier))
			row.add_child(b)
	_mark_stage()


func _commander_name(alt: bool) -> String:
	if alt:
		return Leads.title(Leads.BEASTS[Broods.LEADS[faction]])
	return str(rules.kaiju_line(Broods.LINES[faction]).get("name", faction.capitalize()))


func _stage_path(alt: bool, tier: int) -> String:
	if alt:
		return "assets/units/leads/%s_%d.png" % [Leads.BEASTS[Broods.LEADS[faction]], tier]
	return rules.kaiju_asset(Broods.LINES[faction], tier)


func _mark_stage() -> void:
	for row in leaders.get_children():
		if not row is HBoxContainer:
			continue
		for j in 3:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("#1b2943")
			box.set_corner_radius_all(5)
			var selected := j == active_stage and (faction in ["void","energy"] or row.get_index() == int(variant))
			box.border_color = S.GOLD if selected else Color("#394863")
			box.set_border_width_all(2 if selected else 1)
			row.get_child(j+1).add_theme_stylebox_override("normal",box)


func _clear_profiles() -> void:
	for b in profiles.get_children():
		profiles.remove_child(b)
		b.queue_free()


func _show_stats(st: Dictionary) -> void:
	var low := int(st.get("range_min",1))
	var high := int(st.get("range",1))
	var reach := str(high) if low == high else "%d–%d" % [low,high]
	var values := [st["hp"],st["attack"],st["armor"],st["move"],reach,st.get("actions",rules.get_int(["combat","ap"],2))]
	for i in 6:
		stats[i].text = str(values[i]) if i == 4 else str(int(values[i]))


func _stage(alt: bool, tier: int) -> void:
	if faction not in ["void","energy"]:
		variant = alt
	active_stage = tier
	_build_leaders()
	_clear_profiles()
	_highlight(-1)
	picker.hide()
	reset.hide()
	color_label.hide()
	var line: String = Broods.LINES[faction]
	var powers: Dictionary = rules.kaiju_line(line).get("powers",{})
	var st := rules.commander_stats("kaiju","medium").duplicate(true)
	for key in ["hp","armor","move"]:
		st[key] = maxi(0 if key == "armor" else 1, int(st[key]) + int(powers.get(key,0)))
	var bonuses: Array = rules.get_value(["evolution","kaiju_stage_bonus"],[])
	for key in ["hp","attack","armor"]:
		if tier < bonuses.size():
			st[key] += int(bonuses[tier].get(key,0)) - int(bonuses[0].get(key,0))
	_show_stats(st)
	unit_name.text = _commander_name(alt)
	source.text = faction.capitalize() + "   /   Stage " + ["I","II","III"][tier]
	hero.texture = load("res://" + _stage_path(alt,tier))
	specimen.texture = hero.texture
	caption.text = unit_name.text.to_upper() + "    /    " + source.text.to_upper()
	hint.text = "Commander  ·  " + str(powers.get("domain",st.get("domain","land"))).capitalize() + "\nBattles start at Stage I."
	profiles.add_child(S.label("EVOLUTION PREVIEW", 12, S.TEXT_DIM))


func _profile(which: int) -> void:
	profile_index = which
	_clear_profiles()
	for n in choices.size():
		var option: Dictionary = choices[n]
		var text: String = option["node"].capitalize() + (" II" if option["advanced"] else " I")
		var btn := S.gold_button(text,94,33) if n == which else S.plate_button(text,94,33)
		btn.add_theme_font_size_override("font_size",13)
		btn.pressed.connect(_profile.bind(n))
		profiles.add_child(btn)
	var choice: Dictionary = choices[which]
	var st := rules.support_stats(choice["id"])
	_show_stats(st)
	hint.text = "%s node  ·  %d Biomass  ·  %s\n%s" % [choice["node"].capitalize(),choice["cost"],str(st.get("domain","land")).capitalize(),"Requires research" if choice["advanced"] else "Basic recruit"]


func _select(i: int, profile: int = 0) -> void:
	index = i
	active_stage = -1
	_mark_stage()
	picker.show()
	reset.show()
	color_label.show()
	var path := Broods.asset(faction,i)
	unit_name.text = Broods.NAMES[faction][i]
	source.text = faction.capitalize() + "  ×  " + Broods.ELEMENTS[i].capitalize()
	choices.clear()
	for node in ["wind","fire","earth","water"]:
		for entry in rules.catalog_for(node,"kaiju"):
			if rules.support_stats(entry["id"]).get("asset","") == path:
				choices.append({"node":node,"id":entry["id"],"cost":entry["cost"],"advanced":entry.get("requires_research") != null})
	_profile(profile)
	picker.color = Color.from_string(colors.get(path, "#ffffff"), Color.WHITE)
	hero.texture = Broods.texture(path, colors)
	portraits[i].texture = hero.texture
	specimen.texture = hero.texture
	caption.text = unit_name.text.to_upper() + "    /    " + source.text.to_upper()
	_highlight(i)


func _highlight(i: int) -> void:
	for j in 6:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#282133f5") if j == i else Color("#101427f5")
		box.border_color = S.GOLD if j == i else Color("#49516a")
		box.set_border_width_all(2 if j == i else 1)
		box.set_corner_radius_all(7)
		buttons[j].add_theme_stylebox_override("normal", box)
		var hover := box.duplicate() as StyleBoxFlat
		hover.border_color = S.CYAN
		buttons[j].add_theme_stylebox_override("hover", hover)


func _paint(color: Color) -> void:
	var path := Broods.asset(faction,index)
	colors[path] = "#" + color.to_html(false)
	hero.texture = Broods.texture(path, colors, false)
	portraits[index].texture = hero.texture
	specimen.texture = hero.texture


func _apply() -> void:
	if not Storage.save_json(Broods.FILE, colors):
		hint.text = "Colors could not be saved. Please try again."
		return
	chosen.emit(faction, variant, colors.duplicate(true))
	hide()

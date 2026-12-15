extends Control
## Main menu v1 (art thread, approved 2026-12-15): key art, logo and an 8-button column
## (Continue, NEW BATTLE, Load Game, Hangar & Pilots, Hollow Earth, Map Builder, How to Play
## with settings, Quit). NEW BATTLE opens a setup page: mode, map, Kaiju brood, Create Pilots,
## roster and map preview. COMBAT LAB buttons sit behind a developer toggle (F9). It only calls
## back into the main screen; no rules live here.

signal play_pressed(mode: String)
signal pilots_pressed
signal builder_pressed
signal map_cycle_pressed
signal continue_pressed
signal load_pressed
signal hangar_pressed
signal chamber_pressed
signal lab_pressed(style: String, lab_mode: String)   # COMBAT LAB experiment (2026-12-14)
signal brood_pressed

const Rules = preload("res://scripts/core/rules.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")
const PilotPortrait = preload("res://scripts/ui/pilot_portrait.gd")
const MapCanvas = preload("res://scripts/front_end/map_canvas.gd")
const S = preload("res://scripts/front_end/fe_style.gd")
const BroodPick = preload("res://scripts/front_end/brood_pick.gd")

var map_button: Button
var roster_title: Label
var roster_row: HBoxContainer
var map_preview: MapCanvas
var map_title: Label
var howto: Control
var version_label: Label
var continue_btn: Button
var load_btn: Button
var hangar_btn: Button
var chamber_btn: Button
var lab_side: String = "ai_kaiju"     # lab: you play TERA (ai_kaiju) or Kaiju (ai_tera)
var lab_buttons: Dictionary = {}
var brood_button: Button
var dev_btn: Button = null
var grid_btn: Button = null


const Storage = preload("res://scripts/front_end/storage.gd")
const ART: String = "res://assets/ui/menu_v1/"

var page_main: Control              # key art + the 8-button column (menu v1, approved 2026-12-15)
var page_new: Control               # NEW BATTLE setup: mode, map, Kaiju, roster + map preview
var new_battle_btn: Button
var pilots_btn: Button
var lab_row: HBoxContainer
var lockdown_btns: Dictionary = {}   # mode -> Button (LOCKDOWN TEST, test hooks)
var main_buttons: Dictionary = {}   # label -> Button (tests)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = S.BG
	add_child(S.full_rect(bg))
	# Key art (640x360 whole-pixel art, shown at 2x) behind both pages.
	var art := TextureRect.new()
	art.texture = load(ART + "menu_bg_640x360.png")
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(S.full_rect(art))
	page_main = Control.new()
	page_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(S.full_rect(page_main))
	page_new = Control.new()
	page_new.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_new.visible = false
	add_child(S.full_rect(page_new))
	_build_main_page()
	_build_new_battle_page()
	_build_howto()
	_update_lab_row()


## Menu v1 button: the art thread's 9-slice skins (drawn at 2x), game font.
static func menu_button(text: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	var w: float = 348.0 if primary else 320.0
	var h: float = 60.0 if primary else 54.0
	b.custom_minimum_size = Vector2(w, h)
	b.size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 22 if primary else 20)
	var skins: Dictionary = {"normal": "button_primary" if primary else "button_normal", "hover": "button_primary" if primary else "button_hover",
		"pressed": "button_primary" if primary else "button_pressed", "hover_pressed": "button_primary" if primary else "button_pressed",
		"focus": "", "disabled": "button_primary" if primary else "button_normal"}
	for k in skins.keys():
		if skins[k] == "":
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
			continue
		var sb := StyleBoxTexture.new()
		sb.texture = load(ART + str(skins[k]) + "_2x.png")
		sb.texture_margin_top = 22
		sb.texture_margin_bottom = 22
		sb.texture_margin_left = 30
		sb.texture_margin_right = 30
		if primary and k == "hover":
			sb.modulate_color = Color(1.15, 1.12, 1.05)
		if k == "disabled":
			sb.modulate_color = Color(0.5, 0.5, 0.55)
		b.add_theme_stylebox_override(k, sb)
	if primary:
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, Color("#1e140a"))
	else:
		b.add_theme_color_override("font_color", Color("#ebebf0"))
		b.add_theme_color_override("font_hover_color", Color("#ffffff"))
		b.add_theme_color_override("font_pressed_color", S.CYAN)
		b.add_theme_color_override("font_disabled_color", Color("#6a6a78"))
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		b.add_theme_constant_override("outline_size", 4)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return b


func _build_main_page() -> void:
	# Dark gradient behind the column (alpha 230 -> 0 across 0..440 px), as in the mock.
	var grad := Gradient.new()
	grad.set_color(0, Color(10 / 255.0, 10 / 255.0, 18 / 255.0, 0.9))
	grad.set_color(1, Color(10 / 255.0, 10 / 255.0, 18 / 255.0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 64
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 440
	page_main.add_child(shade)
	var logo := TextureRect.new()
	logo.texture = load(ART + "logo_240_2x.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.position = Vector2(28, 24)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_main.add_child(logo)
	var items: Array = [
		["CONTINUE", false, func() -> void: continue_pressed.emit()],
		["NEW BATTLE", true, func() -> void: show_new_battle()],
		["LOAD GAME", false, func() -> void: load_pressed.emit()],
		["HANGAR & PILOTS", false, func() -> void: hangar_pressed.emit()],
		["HOLLOW EARTH", false, func() -> void: chamber_pressed.emit()],
		["MAP BUILDER", false, func() -> void: builder_pressed.emit()],
		["HOW TO PLAY", false, func() -> void: howto.visible = true],
		["QUIT", false, func() -> void: get_tree().quit()],
	]
	var y: float = 156.0
	for it in items:
		var b := menu_button(str(it[0]), bool(it[1]))
		b.position = Vector2(30.0 if it[1] else 44.0, y)
		b.pressed.connect(it[2])
		page_main.add_child(b)
		main_buttons[str(it[0])] = b
		y += 64.0 if it[1] else 58.0
	continue_btn = main_buttons["CONTINUE"]
	new_battle_btn = main_buttons["NEW BATTLE"]
	load_btn = main_buttons["LOAD GAME"]
	hangar_btn = main_buttons["HANGAR & PILOTS"]
	hangar_btn.tooltip_text = "TERA TEK Hangar: each pilot's mech, weapons, paint and unit colours. Create pilots from NEW BATTLE > Edit pilots."
	chamber_btn = main_buttons["HOLLOW EARTH"]
	chamber_btn.tooltip_text = "Ritual chamber: change your Kaiju's wings, mutations and colours."
	version_label = S.label("v%s  ·  Planet 111 Studio  ·  local play" % str(ProjectSettings.get_setting("application/config/version", "")), 14, Color("#9696aa"))
	version_label.position = Vector2(32, 686)
	version_label.mouse_filter = Control.MOUSE_FILTER_STOP
	version_label.tooltip_text = ""
	version_label.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.double_click:
			set_dev_lab(not dev_lab()))
	page_main.add_child(version_label)
	# COMBAT LAB (experiment): hidden unless the developer toggle is on (F9, double-click the version
	# line, or How to Play > Settings).
	lab_row = HBoxContainer.new()
	lab_row.add_theme_constant_override("separation", 6)
	lab_row.position = Vector2(44, 640)
	var tips: Dictionary = {
		"A": "COMBAT LAB A: today's combat (the control).",
		"B": "COMBAT LAB B: commanders pick 1 of 4 moves on the map; the camera focuses on the clash.",
		"C": "COMBAT LAB C: fights open a turn-based encounter screen; allies next to each side join.",
	}
	for st in ["A", "B", "C"]:
		var lb := S.plate_button("LAB " + st, 70, 36)
		lb.add_theme_font_size_override("font_size", 13)
		lb.tooltip_text = tips[st] + " Experimental, numbers provisional."
		lb.pressed.connect(func() -> void: lab_pressed.emit(st, lab_side))
		lab_row.add_child(lb)
		lab_buttons[st] = lb
	var side_btn := S.plate_button("You: TERA", 96, 36)
	side_btn.add_theme_font_size_override("font_size", 13)
	side_btn.pressed.connect(func() -> void:
		lab_side = "ai_tera" if lab_side == "ai_kaiju" else "ai_kaiju"
		side_btn.text = "You: Kaiju" if lab_side == "ai_tera" else "You: TERA")
	lab_row.add_child(side_btn)
	lab_buttons["side"] = side_btn
	page_main.add_child(lab_row)


func _unhandled_key_input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and ev.keycode == KEY_F9:
		set_dev_lab(not dev_lab())


static func dev_lab() -> bool:
	return bool(Storage.load_json("settings.json").get("dev_lab", false))


func set_dev_lab(on: bool) -> void:
	var d: Dictionary = Storage.load_json("settings.json")
	d["dev_lab"] = on
	Storage.save_json("settings.json", d)
	_update_lab_row()


func _update_lab_row() -> void:
	if lab_row != null:
		lab_row.visible = dev_lab()
	if dev_btn != null:
		dev_btn.text = "Developer: Combat Lab buttons %s" % ("ON" if dev_lab() else "OFF")


func show_new_battle() -> void:
	page_main.visible = false
	page_new.visible = true


func show_main() -> void:
	page_new.visible = false
	page_main.visible = true


func _build_new_battle_page() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.08, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_new.add_child(S.full_rect(dim))
	var cols := HBoxContainer.new()
	S.full_rect(cols)
	cols.offset_left = 40
	cols.offset_top = 28
	cols.offset_right = -36
	cols.offset_bottom = -24
	cols.add_theme_constant_override("separation", 32)
	page_new.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(430, 0)
	cols.add_child(left)
	left.add_child(S.heading("NEW BATTLE", 40))
	left.add_child(S.label("Pick who plays, the map and the Kaiju brood.", 15, S.TEXT_DIM))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	left.add_child(gap)
	var pp := S.gold_button("Pass & Play  (2 players, one device)", 430, 56)
	pp.pressed.connect(func() -> void: play_pressed.emit("hotseat"))
	left.add_child(pp)
	var ai_row := HBoxContainer.new()
	ai_row.add_theme_constant_override("separation", 8)
	var a1 := S.plate_button("Play TERA vs computer Kaiju", 211, 46)
	a1.add_theme_font_size_override("font_size", 14)
	a1.pressed.connect(func() -> void: play_pressed.emit("ai_kaiju"))
	ai_row.add_child(a1)
	var a2 := S.plate_button("Play Kaiju vs computer TERA", 211, 46)
	a2.add_theme_font_size_override("font_size", 14)
	a2.pressed.connect(func() -> void: play_pressed.emit("ai_tera"))
	ai_row.add_child(a2)
	left.add_child(ai_row)
	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 8)
	map_button = S.plate_button("", 211, 46)
	map_button.add_theme_font_size_override("font_size", 13)
	map_button.clip_text = true
	map_button.pressed.connect(func() -> void: map_cycle_pressed.emit())
	pick_row.add_child(map_button)
	brood_button = S.plate_button("", 211, 46)
	brood_button.add_theme_font_size_override("font_size", 13)
	brood_button.clip_text = true
	brood_button.tooltip_text = "Which bird leads the Kaiju side. Click to change."
	brood_button.pressed.connect(func() -> void: brood_pressed.emit())
	pick_row.add_child(brood_button)
	left.add_child(pick_row)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 6)
	left.add_child(gap2)
	pilots_btn = S.gold_button("CREATE PILOTS", 430, 52)
	pilots_btn.add_theme_font_size_override("font_size", 17)
	pilots_btn.tooltip_text = "Pilot Foundry: design your Oni pilots and pick who starts on the field."
	pilots_btn.pressed.connect(func() -> void: pilots_pressed.emit())
	left.add_child(pilots_btn)
	# LOCKDOWN TEST (2026-12-15): ONI's new combat direction, playable on the picked map.
	left.add_child(S.label("TEST: LOCKDOWN BATTLE (new combat + economy, numbers provisional)", 13, S.TEXT_DIM))
	var ld_row := HBoxContainer.new()
	ld_row.add_theme_constant_override("separation", 6)
	for pair in [["TERA vs AI", "ai_kaiju"], ["Kaiju vs AI", "ai_tera"], ["2 Players", "hotseat"]]:
		var lb := S.plate_button(str(pair[0]), 139, 42)
		lb.add_theme_font_size_override("font_size", 13)
		var lm: String = str(pair[1])
		lb.pressed.connect(func() -> void: lab_pressed.emit("L", lm))
		ld_row.add_child(lb)
		lockdown_btns[lm] = lb
	left.add_child(ld_row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	var back := S.plate_button("Back", 211, 46)
	back.pressed.connect(show_main)
	left.add_child(back)

	# Right: roster and map preview
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	cols.add_child(right)
	var rp := S.gold_panel()
	right.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)
	roster_title = S.heading("YOUR TERA ROSTER", 18)
	rv.add_child(roster_title)
	roster_row = HBoxContainer.new()
	roster_row.add_theme_constant_override("separation", 8)
	rv.add_child(roster_row)
	var mp := S.gold_panel()
	mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(mp)
	var mv := VBoxContainer.new()
	mp.add_child(mv)
	map_title = S.heading("MAP", 18)
	mv.add_child(map_title)
	map_preview = MapCanvas.new()
	map_preview.interactive = false
	map_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_preview.custom_minimum_size = Vector2(0, 200)
	mv.add_child(map_preview)


func _build_howto() -> void:
	howto = ColorRect.new()
	(howto as ColorRect).color = Color(0, 0, 0, 0.8)
	howto.mouse_filter = Control.MOUSE_FILTER_STOP
	howto.visible = false
	add_child(S.full_rect(howto))
	var c := CenterContainer.new()
	howto.add_child(S.full_rect(c))
	var p := S.gold_panel()
	p.custom_minimum_size = Vector2(760, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(S.heading("HOW TO PLAY", 24))
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.custom_minimum_size = Vector2(700, 0)
	t.text = """[b]Goal:[/b] capture the enemy HQ (stand on it until your next turn), or destroy every enemy commander when they have none left in reserve.

[b]Your turn:[/b] click a unit, then a blue hex to move or a red hex to attack. Each unit gets 2 actions: move and attack, or attack twice.

[b]Nodes:[/b] the coloured hexes are elemental nodes. Move onto one and hold it until your next turn to capture it. Each node you own pays EP (TERA) or Biomass (Kaiju) at the start of your turn.

[b]Recruit:[/b] click a node you own to build units there. Earth and Fire build ground units, Wind builds air units, Water builds sea units. The HQ never recruits.

[b]Commanders:[/b] only one commander starts on the field. The rest of your roster waits in reserve. Deploy them by paying at an Earth node or a node that matches their element.

[b]Your own pilots:[/b] NEW BATTLE > CREATE PILOTS lets you design human Oni pilots and their mechs. Your saved roster replaces the Four Horsemen in every new battle.

[b]Hangar:[/b] HANGAR & PILOTS lets you swap each pilot's rifle, shield, backpack and shoulder weapon, pick a mech line that fits the chassis, paint every piece, and keep named loadouts.

[b]Saves:[/b] the game auto-saves every turn. CONTINUE picks up the newest save; the Save button in battle keeps up to 5 more.

[b]Your own maps:[/b] MAP BUILDER lets you paint terrain and place HQs and nodes. Saved maps show up when you click the Map button on the NEW BATTLE screen."""
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(720, 400)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(t)
	v.add_child(sc)
	v.add_child(S.heading("SETTINGS", 20))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	grid_btn = S.plate_button("", 300, 40)
	grid_btn.add_theme_font_size_override("font_size", 14)
	grid_btn.tooltip_text = "Hex grid lines in battle (also the Grid button / G key there)."
	grid_btn.pressed.connect(func() -> void:
		var modes: Array = ["immersive", "normal", "full"]
		var d: Dictionary = Storage.load_json("settings.json")
		var cur: String = str(d.get("grid", "normal"))
		d["grid"] = modes[(modes.find(cur) + 1) % modes.size()]
		Storage.save_json("settings.json", d)
		_update_settings())
	srow.add_child(grid_btn)
	dev_btn = S.plate_button("", 360, 40)
	dev_btn.add_theme_font_size_override("font_size", 14)
	dev_btn.tooltip_text = "Shows the experimental COMBAT LAB A / B / C buttons on the main menu (also F9)."
	dev_btn.pressed.connect(func() -> void: set_dev_lab(not dev_lab()))
	srow.add_child(dev_btn)
	v.add_child(srow)
	var close := S.gold_button("Got it", 200, 46)
	close.pressed.connect(func() -> void: howto.visible = false)
	v.add_child(close)
	howto.visibility_changed.connect(_update_settings)
	_update_settings()


func _update_settings() -> void:
	if grid_btn != null:
		var g: String = str(Storage.load_json("settings.json").get("grid", "normal"))
		grid_btn.text = "Hex grid in battle: %s" % g.capitalize()
	_update_lab_row()


## Redraw the roster and map preview. scenario_id / scenario_name come from the main screen.
## Enables CONTINUE when there is a save to resume, and names what it would open.
func set_continue(slot_label: String) -> void:
	continue_btn.disabled = slot_label == ""
	continue_btn.tooltip_text = "Resume: " + slot_label if slot_label != "" else "No saved battle yet"


func refresh(scenario_id: String, scenario_name: String) -> void:
	map_button.text = "Map: %s" % scenario_name
	map_button.tooltip_text = "Click to change the map."
	brood_button.text = "Kaiju: " + BroodPick.label(Rules.load_default(), BroodPick.current())
	var rules: Rules = CustomMaps.rules_for(scenario_id)
	if rules == null:
		rules = Rules.load_default()
		map_title.text = "MAP: %s  (needs fixing in the Map Builder)" % scenario_name.to_upper()
	else:
		map_title.text = "MAP: " + scenario_name.to_upper()
	map_preview.rules = rules
	var m: Dictionary = rules.scenario.get("map", {})
	map_preview.set_map(m, m)

	for c in roster_row.get_children():
		c.queue_free()
	var base: Rules = Rules.load_default()
	var saved: Dictionary = PilotRoster.load_saved()
	var use_saved: bool = not saved.is_empty() and PilotRoster.validate(saved, base)["ok"]
	var roster: Dictionary = saved if use_saved else PilotRoster.default_roster(base)
	roster_title.text = "YOUR TERA ROSTER: %s%s" % [str(roster.get("name", "")).to_upper(), "" if use_saved else "  (default)"]
	for p in roster.get("pilots", []):
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		var pic := PilotPortrait.new()
		pic.custom_minimum_size = Vector2(74, 74)
		pic.frame_color = S.GOLD if str(p["id"]) == str(roster.get("active", "")) else Color("#3a3d4a")
		card.add_child(pic)
		pic.show_look(p.get("look", {}))
		var nm := S.label(str(p.get("callsign", "")), 12, S.TEXT)
		nm.custom_minimum_size = Vector2(74, 0)
		nm.clip_text = true
		card.add_child(nm)
		var tag: String = "START" if str(p["id"]) == str(roster.get("active", "")) else "reserve"
		card.add_child(S.label("%s · %s" % [str(p.get("chassis", "")).capitalize(), tag], 11, S.GOLD if tag == "START" else S.TEXT_DIM))
		roster_row.add_child(card)

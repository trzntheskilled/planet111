extends Control
## Main menu: play buttons, map choice, your TERA roster at a glance, and the ways into the
## Pilot Foundry, the Map Builder and How to Play. It only calls back into the main screen;
## no rules live here.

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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = S.BG
	add_child(S.full_rect(bg))

	# Faded hero art behind the title.
	var art := HBoxContainer.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.alignment = BoxContainer.ALIGNMENT_END
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate = Color(1, 1, 1, 0.16)
	for path in ["res://assets/units/atlas.png", "res://assets/units/ignarok_stage_1.png"]:
		var tr := TextureRect.new()
		if ResourceLoader.exists(path):
			tr.texture = load(path)
		tr.custom_minimum_size = Vector2(380, 380)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.add_child(tr)
	add_child(art)

	var cols := HBoxContainer.new()
	S.full_rect(cols)
	cols.offset_left = 48
	cols.offset_top = 28
	cols.offset_right = -36
	cols.offset_bottom = -20
	cols.add_theme_constant_override("separation", 40)
	add_child(cols)

	# Left: title and buttons
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 9)
	left.custom_minimum_size = Vector2(430, 0)
	cols.add_child(left)
	var title := S.heading("KAIJU NOIDS", 58)
	left.add_child(title)
	left.add_child(S.label("THE GREAT SURFACE WAR", 22, S.TEXT))
	version_label = S.label("v%s  ·  Planet 111 Studio  ·  local play only, no online features" % str(ProjectSettings.get_setting("application/config/version", "")), 13, S.TEXT_DIM)
	left.add_child(version_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	left.add_child(gap)

	# Save & Resume (v0.11.0): pick up the newest save, or choose one.
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	continue_btn = S.gold_button("CONTINUE", 211, 46)
	continue_btn.add_theme_font_size_override("font_size", 16)
	continue_btn.pressed.connect(func() -> void: continue_pressed.emit())
	save_row.add_child(continue_btn)
	load_btn = S.plate_button("Load game", 211, 46)
	load_btn.pressed.connect(func() -> void: load_pressed.emit())
	save_row.add_child(load_btn)
	left.add_child(save_row)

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
	var crew_row := HBoxContainer.new()
	crew_row.add_theme_constant_override("separation", 8)
	var pilots := S.gold_button("CREATE PILOTS", 211, 52)
	pilots.add_theme_font_size_override("font_size", 17)
	pilots.pressed.connect(func() -> void: pilots_pressed.emit())
	crew_row.add_child(pilots)
	hangar_btn = S.gold_button("TERA TEK HANGAR", 211, 52)
	hangar_btn.add_theme_font_size_override("font_size", 17)
	hangar_btn.pressed.connect(func() -> void: hangar_pressed.emit())
	crew_row.add_child(hangar_btn)
	left.add_child(crew_row)
	var row_b := HBoxContainer.new()
	row_b.add_theme_constant_override("separation", 8)
	chamber_btn = S.gold_button("HOLLOW EARTH", 211, 52)
	chamber_btn.add_theme_font_size_override("font_size", 17)
	chamber_btn.tooltip_text = "Ritual chamber: change your Kaiju's wings and colours."
	chamber_btn.pressed.connect(func() -> void: chamber_pressed.emit())
	row_b.add_child(chamber_btn)
	var builder := S.gold_button("MAP BUILDER", 211, 52)
	builder.add_theme_font_size_override("font_size", 17)
	builder.pressed.connect(func() -> void: builder_pressed.emit())
	row_b.add_child(builder)
	left.add_child(row_b)
	# COMBAT LAB (experiment): the same small fight in three combat styles, to feel which one to keep.
	var lab_row := HBoxContainer.new()
	lab_row.add_theme_constant_override("separation", 6)
	var tips: Dictionary = {
		"A": "COMBAT LAB A: today's combat (the control).",
		"B": "COMBAT LAB B: commanders pick 1 of 4 moves on the map; the camera focuses on the clash.",
		"C": "COMBAT LAB C: fights open a turn-based encounter screen; allies next to each side join.",
	}
	for st in ["A", "B", "C"]:
		var lb := S.plate_button("LAB " + st, 100, 40)
		lb.add_theme_font_size_override("font_size", 14)
		lb.tooltip_text = tips[st] + " Ashwing Stage III vs Atlas Mk III, 2 supports each. Experimental, numbers provisional."
		lb.pressed.connect(func() -> void: lab_pressed.emit(st, lab_side))
		lab_row.add_child(lb)
		lab_buttons[st] = lb
	var side_btn := S.plate_button("You: TERA", 116, 40)
	side_btn.add_theme_font_size_override("font_size", 14)
	side_btn.tooltip_text = "Which side you play in the Combat Lab (the computer plays the other)."
	side_btn.pressed.connect(func() -> void:
		lab_side = "ai_tera" if lab_side == "ai_kaiju" else "ai_kaiju"
		side_btn.text = "You: Kaiju" if lab_side == "ai_tera" else "You: TERA")
	lab_row.add_child(side_btn)
	lab_buttons["side"] = side_btn
	left.add_child(lab_row)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	var how := S.plate_button("How to Play", 211, 44)
	how.pressed.connect(func() -> void: howto.visible = true)
	row2.add_child(how)
	var quit := S.plate_button("Quit", 211, 44)
	quit.pressed.connect(func() -> void: get_tree().quit())
	row2.add_child(quit)
	left.add_child(row2)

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

	_build_howto()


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
	t.custom_minimum_size = Vector2(720, 0)
	t.text = """[b]Goal:[/b] capture the enemy HQ (stand on it until your next turn), or destroy every enemy commander when they have none left in reserve.

[b]Your turn:[/b] click a unit, then a blue hex to move or a red hex to attack. Each unit gets 2 actions: move and attack, or attack twice.

[b]Nodes:[/b] the coloured hexes are elemental nodes. Move onto one and hold it until your next turn to capture it. Each node you own pays EP (TERA) or Biomass (Kaiju) at the start of your turn.

[b]Recruit:[/b] click a node you own to build units there. Earth and Fire build ground units, Wind builds air units, Water builds sea units. The HQ never recruits.

[b]Commanders:[/b] only one commander starts on the field. The rest of your roster waits in reserve. Deploy them by paying at an Earth node or a node that matches their element.

[b]Your own pilots:[/b] CREATE PILOTS lets you design human Oni pilots and their mechs. Your saved roster replaces the Four Horsemen in every new battle.

[b]Hangar:[/b] TERA TEK HANGAR lets you swap each pilot's rifle, shield, backpack and shoulder weapon, pick a mech line that fits the chassis, paint every piece, and keep named loadouts.

[b]Saves:[/b] the game auto-saves every turn. CONTINUE picks up the newest save; the Save button in battle keeps up to 5 more.

[b]Your own maps:[/b] MAP BUILDER lets you paint terrain and place HQs and nodes. Saved maps show up when you click the Map button here."""
	v.add_child(t)
	var close := S.gold_button("Got it", 200, 46)
	close.pressed.connect(func() -> void: howto.visible = false)
	v.add_child(close)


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

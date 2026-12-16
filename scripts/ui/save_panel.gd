extends ColorRect
## Save / Load screen (v0.11.0). One row per slot: the auto-save first, then the manual slots.
## In battle each manual row can SAVE HERE; every filled row can LOAD. From the main menu it is
## load only. It never touches the rules: main.gd does the saving and loading through SaveGame.

signal load_requested(slot: String)
signal save_requested(slot: String)
signal closed

const SaveGame = preload("res://scripts/core/save_game.gd")
const S = preload("res://scripts/front_end/fe_style.gd")

var can_save: bool = false
var title_label: Label
var rows: VBoxContainer
var note: Label
var buttons: Dictionary = {}   # "save:slot_1" / "load:auto" -> Button (tests click these)


func _ready() -> void:
	color = Color(0, 0, 0, 0.82)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new()
	add_child(S.full_rect(c))
	var p := S.gold_panel()
	p.custom_minimum_size = Vector2(720, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	title_label = S.heading("SAVE / LOAD", 24)
	v.add_child(title_label)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	v.add_child(rows)
	note = S.label("", 13, S.TEXT_DIM, true)
	note.custom_minimum_size = Vector2(680, 0)
	v.add_child(note)
	var close := S.gold_button("Close", 200, 44)
	close.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	v.add_child(close)
	buttons["close"] = close


func open(p_can_save: bool) -> void:
	can_save = p_can_save
	title_label.text = "SAVE / LOAD GAME" if can_save else "LOAD GAME"
	note.text = "The game also auto-saves at the start of every turn. Loading replaces the battle in progress." if can_save else "The auto-save is rewritten at the start of every turn. CONTINUE on the main menu opens the newest save."
	refresh()
	visible = true


func refresh() -> void:
	for ch in rows.get_children():
		ch.queue_free()
	buttons = {"close": buttons.get("close")}
	for slot in SaveGame.slot_ids():
		var h: Dictionary = SaveGame.info(slot)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var name_l := S.label(SaveGame.slot_name(slot), 15, S.GOLD if slot == SaveGame.AUTO else S.TEXT)
		name_l.custom_minimum_size = Vector2(96, 0)
		row.add_child(name_l)
		var desc: String = "(empty)"
		if not h.is_empty():
			var modes: Dictionary = {"hotseat": "Pass & Play", "ai_kaiju": "TERA vs computer", "ai_tera": "Kaiju vs computer"}
			desc = "%s  ·  %s  ·  round %d, %s to move%s\nsaved %s" % [str(h.get("map_name", "")), str(modes.get(str(h.get("mode", "")), "")), int(h.get("round", 0)), str(h.get("active_label", "")), "  ·  OVER" if bool(h.get("over", false)) else "", str(h.get("saved_at", ""))]
		var d := S.label(desc, 13, S.TEXT if not h.is_empty() else S.TEXT_DIM)
		d.custom_minimum_size = Vector2(380, 0)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(d)
		if can_save and slot != SaveGame.AUTO:
			var sb := S.plate_button("SAVE HERE", 104, 38)
			sb.add_theme_font_size_override("font_size", 13)
			sb.pressed.connect(func() -> void: save_requested.emit(slot))
			row.add_child(sb)
			buttons["save:" + slot] = sb
		var lb := S.gold_button("LOAD", 84, 38)
		lb.add_theme_font_size_override("font_size", 14)
		lb.disabled = h.is_empty()
		if h.is_empty():
			lb.modulate = Color(1, 1, 1, 0.25)
		lb.pressed.connect(func() -> void: load_requested.emit(slot))
		row.add_child(lb)
		buttons["load:" + slot] = lb
		rows.add_child(row)

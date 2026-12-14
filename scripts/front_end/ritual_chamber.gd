extends Control
## Hollow Earth ritual chamber (v0.14.8, creator 2026-12-14: "a hollow earth ritual chamber cave like
## place where we can customize the kaiju"). Pick a brood (Ashwing, Tidewing, Galewing, Stonewing),
## look at it at each stage on the ritual dais, grow another element's wings on it (the bird rig's
## swappable module) and recolour its hide, its glow (flames, lava, water light) and its wings.
## Looks are kept per Kaiju line in user://chamber/kaiju_looks.json (scripts/ui/kaiju_look.gd) and
## used in every battle. Colours and the wing module are looks only: no stat change.

signal closed

const Rules = preload("res://scripts/core/rules.gd")
const KaijuLook = preload("res://scripts/ui/kaiju_look.gd")
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")
const BroodPick = preload("res://scripts/front_end/brood_pick.gd")
const S = preload("res://scripts/front_end/fe_style.gd")

const BG: String = "assets/ui/chamber/ritual_chamber_640x360.png"
const FEET_640: Vector2 = Vector2(320, 264)
const PART_NAMES: Dictionary = {"hide": "HIDE", "glow": "GLOW (flames, lava, light)", "wing_color": "WINGS",
	"horns_color": "HORNS", "spikes_color": "SPIKES", "scars_color": "SCARS"}


## The chamber backdrop at 2x with the Kaiju standing on the dais at whole-pixel zoom.
class Dais extends Control:
	var tex: Texture2D = null
	var bg: Texture2D = null
	var anchor := Vector2(48, 93)
	var clock: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_process(true)

	func _process(delta: float) -> void:
		clock += delta
		queue_redraw()

	func _draw() -> void:
		var k: float = maxf(1.0, floorf(minf(size.x / 640.0, size.y / 360.0)))
		var origin: Vector2 = ((size - Vector2(640, 360) * k) * 0.5).round()
		if bg != null:
			draw_texture_rect(bg, Rect2(origin, Vector2(640, 360) * k), false)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color("#0c0a10"))
		if tex == null:
			return
		var feet: Vector2 = origin + Vector2(320, 264) * k
		# Ritual glow under the Kaiju, slowly breathing.
		var p: float = 0.5 + 0.5 * sin(clock * 1.6)
		draw_circle(feet, 70.0 * k * 0.5, Color(1.0, 0.35, 0.15, 0.10 + 0.08 * p))
		var z: float = k   # Kaiju art is 1:1 with the 640x360 backdrop's pixels
		draw_set_transform(feet, 0.0, Vector2(z, z))
		draw_texture(tex, -anchor)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var rules: Rules
var looks: Dictionary = {}
var line: String = "ashwing"
var stage: int = 0
var dirty: bool = false
var dais: Dais
var brood_box: VBoxContainer
var stage_row: HBoxContainer
var mut_box: VBoxContainer
var wings_row: HBoxContainer
var color_box: VBoxContainer
var title_label: Label
var note_label: Label
var status_label: Label
## Buttons by key for tests: "line:tidewing", "stage:2", "wings:water", "color:hide:3", "natural",
## "save", "back".
var buttons: Dictionary = {}


func _ready() -> void:
	if dais == null:
		_build()


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bgc := ColorRect.new()
	bgc.color = Color("#08070b")
	add_child(S.full_rect(bgc))
	dais = Dais.new()
	S.full_rect(dais)
	dais.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dais.bg = load("res://" + BG) if ResourceLoader.exists("res://" + BG) else null
	add_child(dais)

	var root_v := VBoxContainer.new()
	S.full_rect(root_v)
	root_v.offset_left = 14
	root_v.offset_top = 10
	root_v.offset_right = -14
	root_v.offset_bottom = -10
	root_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_v)
	title_label = S.heading("HOLLOW EARTH  ·  RITUAL CHAMBER", 26)
	root_v.add_child(title_label)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(cols)

	# Left: brood and stage
	var lp := S.gold_panel()
	lp.custom_minimum_size = Vector2(230, 0)
	lp.self_modulate = Color(1, 1, 1, 0.92)
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	lp.add_child(lv)
	lv.add_child(S.heading("BROOD", 17))
	brood_box = VBoxContainer.new()
	brood_box.add_theme_constant_override("separation", 4)
	lv.add_child(brood_box)
	lv.add_child(S.heading("STAGE", 17))
	stage_row = HBoxContainer.new()
	stage_row.add_theme_constant_override("separation", 4)
	lv.add_child(stage_row)
	lv.add_child(S.heading("MUTATIONS", 17))
	mut_box = VBoxContainer.new()
	mut_box.add_theme_constant_override("separation", 3)
	lv.add_child(mut_box)
	note_label = S.label("", 12, S.TEXT_DIM, true)
	note_label.custom_minimum_size = Vector2(210, 0)
	lv.add_child(note_label)

	var mid := Control.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(mid)

	# Right: wings module and colours
	var rp := S.gold_panel()
	rp.custom_minimum_size = Vector2(330, 0)
	rp.self_modulate = Color(1, 1, 1, 0.92)
	cols.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rp.add_child(rv)
	rv.add_child(S.heading("WINGS", 17))
	rv.add_child(S.label("Grow another element's wings on this body.", 12, S.TEXT_DIM, true))
	wings_row = HBoxContainer.new()
	wings_row.add_theme_constant_override("separation", 4)
	rv.add_child(wings_row)
	rv.add_child(S.heading("COLOURS", 17))
	color_box = VBoxContainer.new()
	color_box.add_theme_constant_override("separation", 4)
	rv.add_child(color_box)
	var nat := S.plate_button("Natural colours", 180, 34)
	nat.add_theme_font_size_override("font_size", 13)
	nat.pressed.connect(reset_look)
	rv.add_child(nat)
	buttons["natural"] = nat

	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 10)
	root_v.add_child(bot)
	status_label = S.label("", 14, S.TEXT_DIM)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bot.add_child(status_label)
	var back := S.plate_button("Back", 140, 46)
	back.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	bot.add_child(back)
	buttons["back"] = back
	var sv := S.gold_button("BIND THE RITUAL", 240, 46)
	sv.pressed.connect(save)
	bot.add_child(sv)
	buttons["save"] = sv


func open() -> void:
	if dais == null:
		_build()
	rules = Rules.load_default()
	looks = KaijuLook.load_all()
	line = BroodPick.current()
	if rules.kaiju_line(line).is_empty():
		line = "ashwing"
	stage = 0
	dirty = false
	status_label.text = "Change your Kaiju, then BIND THE RITUAL to keep it for every battle."
	visible = true
	refresh()


func own_element(l: String = "") -> String:
	return str(rules.kaiju_line(line if l == "" else l).get("element", "fire"))


func look() -> Dictionary:
	var d: Variant = looks.get(line, {})
	return d if d is Dictionary else {}


# ------------------------------------------------------------------ actions (tests call these too)

func pick_line(l: String) -> void:
	if rules.kaiju_line(l).is_empty():
		return
	line = l
	refresh()


func set_stage(t: int) -> void:
	stage = clampi(t, 0, 2)
	refresh()


func set_wings(el: String) -> void:
	var lk: Dictionary = look().duplicate()
	if el == own_element() or el == "":
		lk.erase("wings")
	else:
		lk["wings"] = el
	_put(lk, "Wings of %s grow on %s." % [el, str(rules.kaiju_line(line).get("name", line))])


func set_color(part: String, hex: String) -> void:
	var lk: Dictionary = look().duplicate()
	if hex == "":
		lk.erase(part)
	else:
		lk[part] = hex
	_put(lk, "%s colour changed." % PART_NAMES.get(part, part).capitalize())


## Grow a mutation option ("1".."3") or remove it ("").
func set_mutation(kind: String, option: String) -> void:
	var lk: Dictionary = look().duplicate()
	if option == "":
		lk.erase(kind)
	else:
		lk[kind] = option
	_put(lk, ("%s removed." % kind.capitalize()) if option == "" else "%s grow." % _mut_name(kind, option))


func _mut_name(kind: String, option: String) -> String:
	var names: Array = rules.get_value(["chamber", "mutations", "names", kind], [])
	var i: int = int(option) - 1
	return str(names[i]) if i >= 0 and i < names.size() else kind.capitalize() + " " + option


func reset_look() -> void:
	_put({}, "Back to its natural form.")


func _put(lk: Dictionary, msg: String) -> void:
	if lk.is_empty():
		looks.erase(line)
	else:
		looks[line] = lk
	dirty = true
	status_label.text = msg + "  (not bound yet)"
	refresh()


func save() -> bool:
	if KaijuLook.save_all(looks):
		dirty = false
		status_label.text = "The ritual is bound. Every new battle uses these Kaiju."
		return true
	status_label.text = "Could not write the chamber file."
	return false


## The texture shown on the dais for the current line, stage and look.
func preview_texture() -> Texture2D:
	var lk: Dictionary = look()
	var el: String = own_element()
	if KaijuLook.needs_layers(lk, el):
		var t: Texture2D = KaijuLook.compose(el, stage, lk)
		if t != null:
			return t
	var assets: Array = rules.kaiju_line(line).get("stage_assets", [])
	var path: String = str(assets[clampi(stage, 0, assets.size() - 1)]) if not assets.is_empty() else ""
	if path == "" or not ResourceLoader.exists("res://" + path):
		return null
	return PaintSwap.swap(load("res://" + path), lk)


# ------------------------------------------------------------------ drawing

func refresh() -> void:
	var sv: Button = buttons.get("save")
	var bk: Button = buttons.get("back")
	var nat: Button = buttons.get("natural")
	buttons = {"save": sv, "back": bk, "natural": nat}
	for c in brood_box.get_children():
		c.queue_free()
	for l in BroodPick.ORDER:
		var ld: Dictionary = rules.kaiju_line(str(l))
		if ld.is_empty():
			continue
		var b := S.row_button("%s  ·  %s" % [str(ld.get("name", l)), str(ld.get("element", "")).capitalize()], str(l) == line, 40)
		b.pressed.connect(pick_line.bind(str(l)))
		brood_box.add_child(b)
		buttons["line:" + str(l)] = b
	for c in stage_row.get_children():
		c.queue_free()
	for t in 3:
		var sb := S.row_button("I".repeat(t + 1), t == stage, 38)
		sb.custom_minimum_size.x = 64
		sb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		sb.pressed.connect(set_stage.bind(t))
		stage_row.add_child(sb)
		buttons["stage:%d" % t] = sb
	var lk: Dictionary = look()
	var el: String = own_element()
	for c in mut_box.get_children():
		c.queue_free()
	for kind in ["horns", "spikes", "scars"]:
		mut_box.add_child(S.label(kind.to_upper(), 12, S.GOLD))
		var mr := HBoxContainer.new()
		mr.add_theme_constant_override("separation", 3)
		var cur: String = str(lk.get(kind, ""))
		for opt in ["", "1", "2", "3"]:
			var mb := S.row_button("None" if opt == "" else opt, opt == cur, 32)
			mb.custom_minimum_size.x = 46 if opt != "" else 60
			mb.add_theme_font_size_override("font_size", 13)
			mb.alignment = HORIZONTAL_ALIGNMENT_CENTER
			mb.tooltip_text = "No %s" % kind if opt == "" else _mut_name(kind, opt)
			mb.pressed.connect(set_mutation.bind(kind, opt))
			mr.add_child(mb)
			buttons["mut:%s:%s" % [kind, opt]] = mb
		mut_box.add_child(mr)
	note_label.text = "One look for every stage. Looks only, no stat change." + ("\nNew or coloured wings show the standing pose in battle (wing animations come later)." if KaijuLook.needs_layers(lk, el) and line == "ashwing" else "")
	for c in wings_row.get_children():
		c.queue_free()
	var cur_w: String = str(lk.get("wings", el))
	for w in KaijuLook.ELEMENTS:
		var wb := S.row_button(w.capitalize(), w == cur_w, 38)
		wb.custom_minimum_size.x = 74
		wb.add_theme_font_size_override("font_size", 13)
		wb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		wb.tooltip_text = "%s wings%s" % [w.capitalize(), " (its own)" if w == el else ""]
		wb.pressed.connect(set_wings.bind(w))
		wings_row.add_child(wb)
		buttons["wings:" + w] = wb
	for c in color_box.get_children():
		c.queue_free()
	var pal: Dictionary = rules.get_value(["chamber", "colors"], {})
	var parts: Array = ["hide", "glow", "wing_color"]
	for kind in ["horns", "spikes", "scars"]:
		if str(lk.get(kind, "")) != "":
			parts.append(kind + "_color")
	for part in parts:
		color_box.add_child(S.label(PART_NAMES[part], 12, S.GOLD))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var key: String = "wings" if part == "wing_color" else ("mutation" if part.ends_with("_color") else part)
		var cols: Array = pal.get(key, [""])
		for i in cols.size():
			var hx: String = str(cols[i])
			var cb := Button.new()
			cb.custom_minimum_size = Vector2(28, 28)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(hx) if hx != "" else Color("#20232c")
			var on: bool = str(lk.get(part, "")).to_lower() == hx.to_lower()
			st.border_color = S.GOLD if on else Color("#3a3d4a")
			st.set_border_width_all(3 if on else 1)
			for k in ["normal", "hover", "pressed", "focus"]:
				cb.add_theme_stylebox_override(k, st)
			if hx == "":
				cb.text = "×"
				cb.tooltip_text = "Natural"
			else:
				cb.tooltip_text = hx
			cb.pressed.connect(set_color.bind(part, hx))
			row.add_child(cb)
			buttons["color:%s:%d" % [part, i]] = cb
		color_box.add_child(row)
	var t: Texture2D = preview_texture()
	dais.tex = t
	if t != null:
		dais.anchor = Vector2(t.get_width() * 0.5, t.get_height() - 3)
	dais.queue_redraw()

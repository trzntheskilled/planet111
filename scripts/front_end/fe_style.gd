extends RefCounted
## Shared look for the front-end screens (menu, pilot creator, map builder).
## Uses the approved UI Component Kit v1 pieces through UiKit, same as the battle HUD.

const UiKit = preload("res://scripts/ui/ui_kit.gd")

const BG: Color = Color("#14151c")
const PANEL_BG: Color = Color("#1c1d26")
const GOLD: Color = Color("#e0b030")
const CYAN: Color = Color("#5fe0ff")
const KAIJU_RED: Color = Color("#e0284a")
const TEXT: Color = Color("#f2f6fa")
const TEXT_DIM: Color = Color("#b6c4d2")
const BAD: Color = Color("#ff7a7a")
const GOOD: Color = Color("#7dffa0")


## Big gold call-to-action button (same art as END TURN).
static func gold_button(text: String, w: float = 320.0, h: float = 54.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 20)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("#1a1306"))
	b.add_theme_color_override("font_disabled_color", Color("#5a4a20"))
	b.add_theme_stylebox_override("normal", UiKit.box("btn_gold"))
	b.add_theme_stylebox_override("focus", UiKit.box("btn_gold"))
	b.add_theme_stylebox_override("hover", UiKit.box("btn_gold_hover"))
	b.add_theme_stylebox_override("pressed", UiKit.box("btn_gold_hover"))
	var dis := UiKit.box("btn_gold")
	dis.modulate_color = Color(0.45, 0.45, 0.5)
	b.add_theme_stylebox_override("disabled", dis)
	return b


## Cyan plate button (same art as the HUD's Research / Log / Menu buttons).
static func plate_button(text: String, w: float = 0.0, h: float = 42.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var hov := UiKit.box("plate_cyan")
	hov.modulate_color = Color(1.35, 1.35, 1.35)
	b.add_theme_stylebox_override("hover", hov)
	var prs := UiKit.box("plate_cyan")
	prs.modulate_color = Color(0.7, 1.5, 1.6)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_stylebox_override("hover_pressed", prs)
	b.add_theme_color_override("font_pressed_color", CYAN)
	b.add_theme_color_override("font_hover_pressed_color", CYAN)
	var dis := UiKit.box("plate_cyan")
	dis.modulate_color = Color(0.5, 0.5, 0.55)
	b.add_theme_stylebox_override("disabled", dis)
	return b


## List row button (kit "row" / "row_selected"), used for pilots, tools and saved maps.
static func row_button(text: String, selected: bool, h: float = 44.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, h)
	b.clip_text = true
	var sb := UiKit.box("row_selected" if selected else "row")
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var hov := UiKit.box("row_selected" if selected else "row")
	hov.modulate_color = Color(1.25, 1.25, 1.25)
	hov.content_margin_top = 4
	hov.content_margin_bottom = 4
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_color_override("font_color", GOLD if selected else TEXT)
	return b


static func gold_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box("panel_gold"))
	return p


static func label(text: String, size: int = 15, color: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func heading(text: String, size: int = 20) -> Label:
	var l := label(text, size, GOLD)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	return l


## Small "<  value  >" picker row. on_step(-1 or +1) is called when an arrow is pressed.
static func stepper(title: String, value_text: String, on_step: Callable, title_w: float = 96.0, value_w: float = 150.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var t := label(title, 14, TEXT_DIM)
	t.custom_minimum_size = Vector2(title_w, 0)
	row.add_child(t)
	var left := plate_button("<", 36, 32)
	left.pressed.connect(func() -> void: on_step.call(-1))
	row.add_child(left)
	var v := label(value_text, 15, TEXT)
	v.custom_minimum_size = Vector2(value_w, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(v)
	var right := plate_button(">", 36, 32)
	right.pressed.connect(func() -> void: on_step.call(1))
	row.add_child(right)
	return row


static func full_rect(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

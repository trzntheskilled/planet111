class_name ResearchTree
extends Control
## Research skill tree (v0.10.7). One column per branch (element, Engineering, City), tiers top to
## bottom, lines from each tech to the techs it unlocks. Click a tech to see it in the detail panel,
## then press RESEARCH. All rules live in the engine (research_error / cmd_research); this view only
## shows state and forwards the click.
##
## States: RESEARCHED (gold), AVAILABLE (cyan), TOO COSTLY (cyan, cost in red), LOCKED (grey).

signal research_requested(tech_id: String)
signal closed

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const NODE_W: float = 136.0
const NODE_H: float = 86.0
const COL_GAP: float = 12.0
const ROW_GAP: float = 30.0
const HEAD_H: float = 34.0
const TIER_NAMES: Dictionary = {"basic": "TIER I", "advanced": "TIER II", "upgrade": "ENGINEERING", "city": "CITY"}
const BRANCH_TEXT: Dictionary = {
	"earth": "Earth nodes", "fire": "Fire nodes", "wind": "Wind nodes", "water": "Water nodes",
	"engineering": "Mech hangar", "city": "City upgrades",
}
const GOLD := Color("#e0b030")
const CYAN := Color("#5fe0ff")
const RED := Color("#ff6b78")
const GREEN := Color("#62e6a2")
const DIM := Color("#7d8696")
const LOCK := Color("#3a3d4a")

var game = null
var selected: String = ""
var buttons: Dictionary = {}       # tech id -> Button
var buy_btn: Button
var close_btn: Button
var _title: RichTextLabel
var _detail: RichTextLabel
var _canvas: Control               # draws branch headers and connector lines behind the nodes
var _pos: Dictionary = {}          # tech id -> top-left of its node inside _canvas
var _branches: Array = []          # [{id, x}]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Opaque backdrop: the kit frame is see-through, and the map must not show behind the tree.
	var back := ColorRect.new()
	back.color = Color("#0a0c12")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.offset_left = 6
	back.offset_top = 6
	back.offset_right = -6
	back.offset_bottom = -6
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", UiKit.box("panel_gold"))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	frame.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_title = _rich()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	close_btn = Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(44, 40)
	close_btn.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_btn)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	v.add_child(body)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	_canvas = Control.new()
	_canvas.draw.connect(_draw_canvas)
	sc.add_child(_canvas)
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(250, 0)
	side.add_theme_stylebox_override("panel", _flat(Color("#0d0f16"), Color("#2a3040"), 2))
	body.add_child(side)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	side.add_child(sv)
	_detail = _rich()
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.fit_content = false
	sv.add_child(_detail)
	buy_btn = Button.new()
	buy_btn.custom_minimum_size = Vector2(0, 46)
	buy_btn.add_theme_font_size_override("font_size", 16)
	buy_btn.add_theme_stylebox_override("normal", UiKit.box("btn_gold"))
	buy_btn.add_theme_stylebox_override("hover", UiKit.box("btn_gold_hover"))
	buy_btn.add_theme_stylebox_override("pressed", UiKit.box("btn_gold_hover"))
	buy_btn.add_theme_stylebox_override("disabled", _flat(Color("#15171f"), LOCK, 2))
	buy_btn.add_theme_color_override("font_color", Color("#1a1206"))
	buy_btn.add_theme_color_override("font_hover_color", Color("#1a1206"))
	buy_btn.add_theme_color_override("font_disabled_color", DIM)
	buy_btn.pressed.connect(func() -> void:
		if selected != "":
			research_requested.emit(selected))
	sv.add_child(buy_btn)


func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 13)
	return r


func _flat(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(w)
	sb.set_content_margin_all(10)
	return sb


func _branch_of(t: Dictionary) -> String:
	var e: String = str(t.get("element", ""))
	return e if e != "" else str(t.get("tier", "misc"))


func _depth(tid: String, seen: int = 0) -> int:
	var t: Dictionary = game.rules.tech(tid)
	var d: int = 0
	if seen > 8:
		return 0
	for req in t.get("requires", []):
		d = maxi(d, _depth(str(req), seen + 1) + 1)
	return d


func _state(tid: String) -> String:
	var p = game.players[game.active]
	if tid in p.research:
		return "owned"
	for req in game.rules.tech(tid).get("requires", []):
		if not (str(req) in p.research):
			return "locked"
	if p.resource < int(game.rules.tech(tid).get("cost", 0)):
		return "costly"
	return "available"


## Rebuild the tree for the active side. Keeps the selection when it is still in the tree.
func open_for(g) -> void:
	game = g
	for ch in _canvas.get_children():
		ch.queue_free()
	buttons.clear()
	_pos.clear()
	_branches.clear()
	var p = game.players[game.active]
	var techs: Array = game.rules.techs_for(p.faction)
	var max_depth: int = 0
	for t in techs:
		var b: String = _branch_of(t)
		var found: bool = false
		for br in _branches:
			if br["id"] == b:
				found = true
		if not found:
			_branches.append({"id": b, "x": _branches.size() * (NODE_W + COL_GAP)})
	for t in techs:
		var tid: String = str(t["id"])
		var col: int = 0
		for i in _branches.size():
			if _branches[i]["id"] == _branch_of(t):
				col = i
		var d: int = _depth(tid)
		max_depth = maxi(max_depth, d)
		_pos[tid] = Vector2(col * (NODE_W + COL_GAP), HEAD_H + d * (NODE_H + ROW_GAP))
		var btn := _make_node(t)
		btn.position = _pos[tid]
		_canvas.add_child(btn)
		buttons[tid] = btn
	_canvas.custom_minimum_size = Vector2(_branches.size() * (NODE_W + COL_GAP) - COL_GAP, HEAD_H + (max_depth + 1) * (NODE_H + ROW_GAP) - ROW_GAP)
	if not buttons.has(selected):
		selected = ""
		# Start on the first tech the player can buy now, or the first one.
		for t in techs:
			if _state(str(t["id"])) == "available":
				selected = str(t["id"])
				break
		if selected == "" and not techs.is_empty():
			selected = str(techs[0]["id"])
	var res: String = game.resource_label(game.active)
	_title.text = "[font_size=20][b][color=#e0b030]RESEARCH[/color][/b][/font_size]   [color=#b6c4d2]%s[/color]   [color=#f2c14e][b]%d %s[/b][/color] to spend\n[font_size=12][color=#b6c4d2]Pick a tech, then press RESEARCH. Research is kept even if you lose the node.[/color][/font_size]" % [p.label, p.resource, res]
	_select(selected)
	_canvas.queue_redraw()


func _make_node(t: Dictionary) -> Button:
	var tid: String = str(t["id"])
	var st: String = _state(tid)
	var b := Button.new()
	b.name = "tech_" + tid
	b.text = str(t["name"])   # kept for tests and screen readers; the labels below draw it
	b.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	b.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	b.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	b.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	b.custom_minimum_size = Vector2(NODE_W, NODE_H)
	b.size = Vector2(NODE_W, NODE_H)
	b.clip_contents = true
	b.set_meta("tid", tid)
	b.pressed.connect(_select.bind(tid))
	_style_node(b, st, tid == selected)
	var ec: Color = _branch_color(_branch_of(t))
	var stripe := ColorRect.new()
	stripe.color = ec if st != "locked" else ec.darkened(0.6)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.position = Vector2(3, 3)
	stripe.size = Vector2(5, NODE_H - 6)
	b.add_child(stripe)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(14, 6)
	v.size = Vector2(NODE_W - 20, NODE_H - 10)
	v.add_theme_constant_override("separation", 1)
	b.add_child(v)
	var tier := Label.new()
	tier.text = str(TIER_NAMES.get(str(t.get("tier", "")), str(t.get("tier", "")).to_upper()))
	if str(t.get("tier", "")) in ["upgrade", "city"]:
		tier.text = "LEVEL %d" % (_depth(tid) + 1)
	tier.add_theme_font_size_override("font_size", 10)
	tier.add_theme_color_override("font_color", DIM if st == "locked" else ec.lightened(0.2))
	v.add_child(tier)
	var nm := Label.new()
	nm.text = str(t["name"])
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", DIM if st == "locked" else Color("#eef3f8"))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.max_lines_visible = 2
	nm.custom_minimum_size = Vector2(NODE_W - 22, 34)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var foot := Label.new()
	foot.add_theme_font_size_override("font_size", 11)
	match st:
		"owned":
			foot.text = "RESEARCHED"
			foot.add_theme_color_override("font_color", GREEN)
		"locked":
			foot.text = "LOCKED  %d %s" % [int(t.get("cost", 0)), game.resource_label(game.active)]
			foot.add_theme_color_override("font_color", DIM)
		"costly":
			foot.text = "%d %s" % [int(t.get("cost", 0)), game.resource_label(game.active)]
			foot.add_theme_color_override("font_color", RED)
		_:
			foot.text = "%d %s  READY" % [int(t.get("cost", 0)), game.resource_label(game.active)]
			foot.add_theme_color_override("font_color", Color("#f2c14e"))
	v.add_child(foot)
	return b


func _style_node(b: Button, st: String, picked: bool) -> void:
	var bg: Color = Color("#121520")
	var border: Color = LOCK
	match st:
		"owned":
			bg = Color("#1f1a0c")
			border = GOLD
		"available":
			border = CYAN
		"costly":
			border = CYAN.darkened(0.45)
	var w: int = 2
	if picked:
		border = Color("#ffffff") if st != "owned" else GOLD.lightened(0.35)
		w = 3
	for s in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, _flat(bg, border, w))
	b.add_theme_stylebox_override("hover", _flat(bg.lightened(0.06), border.lightened(0.25), w))
	b.add_theme_stylebox_override("pressed", _flat(bg.lightened(0.1), border.lightened(0.35), w))


func _branch_color(br: String) -> Color:
	if game == null:
		return GOLD
	var cols: Dictionary = game.rules.scenario.get("element_colors", {})
	if br == "city":
		return Color("#c8d2dc")
	return Color(str(cols.get(br, "#f2c14e")))


func _select(tid: String) -> void:
	selected = tid
	for k in buttons.keys():
		_style_node(buttons[k], _state(k), k == tid)
	if tid == "" or game == null:
		_detail.text = ""
		buy_btn.disabled = true
		buy_btn.text = "RESEARCH"
		return
	var t: Dictionary = game.rules.tech(tid)
	var st: String = _state(tid)
	var res: String = game.resource_label(game.active)
	var br: String = _branch_of(t)
	var s: String = "[font_size=11][color=%s]%s  //  %s[/color][/font_size]\n" % [_branch_color(br).to_html(false), br.to_upper(), str(BRANCH_TEXT.get(br, "")).to_upper()]
	s += "[font_size=19][b]%s[/b][/font_size]\n\n" % str(t["name"])
	s += "%s\n\n" % str(t.get("text", ""))
	s += "Cost: [color=#f2c14e][b]%d %s[/b][/color]\n" % [int(t.get("cost", 0)), res]
	var reqs: Array = []
	for r in t.get("requires", []):
		reqs.append(str(game.rules.tech(str(r)).get("name", r)))
	s += "Needs: %s\n" % (", ".join(reqs) if not reqs.is_empty() else "nothing")
	var unlocks: Array = []
	for o in game.rules.techs_for(game.players[game.active].faction):
		if tid in o.get("requires", []):
			unlocks.append(str(o["name"]))
	if not unlocks.is_empty():
		s += "Leads to: %s\n" % ", ".join(unlocks)
	if br == "engineering":
		s += "\n[color=#b6c4d2]Engineering lets your HQ hangar install mech upgrades. Each mech still pays and spends a turn in the hangar.[/color]\n"
	var err: String = game.research_error(tid)
	if st == "owned":
		s += "\n[color=#62e6a2][b]RESEARCHED[/b][/color]"
	elif err != "":
		s += "\n[color=#ff6b78]%s[/color]" % err
	_detail.text = s
	buy_btn.disabled = err != ""
	buy_btn.text = "RESEARCHED" if st == "owned" else "RESEARCH  %d %s" % [int(t.get("cost", 0)), res]
	_canvas.queue_redraw()


func _draw_canvas() -> void:
	if game == null:
		return
	var font: Font = get_theme_default_font()
	for br in _branches:
		var c: Color = _branch_color(br["id"])
		var x: float = br["x"]
		_canvas.draw_rect(Rect2(x, 4, NODE_W, 2), c)
		_canvas.draw_string(font, Vector2(x, 22), str(br["id"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, NODE_W, 14, c)
	var p = game.players[game.active]
	for tid in _pos.keys():
		for req in game.rules.tech(tid).get("requires", []):
			var r: String = str(req)
			if not _pos.has(r):
				continue
			var a: Vector2 = _pos[r] + Vector2(NODE_W * 0.5, NODE_H)
			var b: Vector2 = _pos[tid] + Vector2(NODE_W * 0.5, 0)
			var lit: bool = r in p.research
			var col: Color = GOLD if lit else LOCK
			var mid: float = (a.y + b.y) * 0.5
			# Squared-off circuit line: down, across, down. Pixel-snapped.
			_canvas.draw_line(a.round(), Vector2(a.x, mid).round(), col, 3.0)
			_canvas.draw_line(Vector2(a.x, mid).round(), Vector2(b.x, mid).round(), col, 3.0)
			_canvas.draw_line(Vector2(b.x, mid).round(), b.round(), col, 3.0)
			_canvas.draw_rect(Rect2(b.x - 4, b.y - 6, 8, 6), col)

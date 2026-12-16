extends Control
## MAP BUILDER: paint terrain, place HQs and elemental nodes, check, save and play your own maps.
## Saved maps appear in the main menu's map list. The checker fills in the starting commander
## and scout next to each HQ and the dock for each Water node, so you only place what matters.

signal closed
signal play_requested(scenario_id: String, mode: String)

const Rules = preload("res://scripts/core/rules.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")
const MapCanvas = preload("res://scripts/front_end/map_canvas.gd")
const S = preload("res://scripts/front_end/fe_style.gd")

const TERRAIN_TOOLS: Array[String] = ["plains", "forest", "hills", "urban", "building", "rubble", "desert", "volcanic", "hive", "mountain", "shallow", "ocean"]
const SIZES: Array[Vector2i] = [Vector2i(12, 8), Vector2i(16, 10), Vector2i(20, 12)]
const OWNERS: Array[String] = ["Neutral", "Player 1 (TERA)", "Player 2 (Kaiju)"]

var rules: Rules
var map: Dictionary = {}
var checked: Dictionary = {}
var tool: String = "terrain:plains"
var owner_pick: int = 0          # index into OWNERS: 0 neutral, 1 = player 0, 2 = player 1
var size_pick: int = 0
var undo_stack: Array = []

var canvas: MapCanvas
var name_edit: LineEdit
var tool_box: GridContainer
var owner_row: HBoxContainer
var size_row: HBoxContainer
var status_label: RichTextLabel
var saved_box: VBoxContainer
var undo_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = S.BG
	add_child(S.full_rect(bg))
	var outer := HBoxContainer.new()
	S.full_rect(outer)
	outer.offset_left = 12
	outer.offset_top = 10
	outer.offset_right = -12
	outer.offset_bottom = -10
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	outer.add_child(left)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	left.add_child(top)
	top.add_child(S.heading("MAP BUILDER", 28))
	var hint := S.label("Left click / drag: paint.  Right click: erase node or HQ.  Ctrl+Z: undo.", 13, S.TEXT_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	undo_btn = S.plate_button("Undo", 80, 38)
	undo_btn.pressed.connect(_undo)
	top.add_child(undo_btn)
	var back := S.plate_button("Back", 80, 38)
	back.pressed.connect(func() -> void: closed.emit())
	top.add_child(back)
	var cp := S.gold_panel()
	cp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(cp)
	canvas = MapCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cp.add_child(canvas)
	canvas.stroke_started.connect(_push_undo)
	canvas.cell_painted.connect(_paint)
	canvas.cell_erased.connect(_erase)
	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.fit_content = true
	status_label.custom_minimum_size = Vector2(0, 44)
	left.add_child(status_label)

	var rp := S.gold_panel()
	rp.custom_minimum_size = Vector2(350, 0)
	outer.add_child(rp)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(rs)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rs.add_child(rv)

	var nr := HBoxContainer.new()
	nr.add_child(S.label("Map name", 14, S.TEXT_DIM))
	name_edit = LineEdit.new()
	name_edit.text = "My Map"
	name_edit.max_length = 32
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(name_edit)
	rv.add_child(nr)

	rv.add_child(S.heading("TOOLS", 16))
	rv.add_child(S.label("Terrain (drag to paint), then nodes, HQs and the eraser (one click each).", 12, S.TEXT_DIM, true))
	tool_box = GridContainer.new()
	tool_box.columns = 3
	tool_box.add_theme_constant_override("h_separation", 4)
	tool_box.add_theme_constant_override("v_separation", 4)
	rv.add_child(tool_box)
	owner_row = HBoxContainer.new()
	rv.add_child(owner_row)

	rv.add_child(HSeparator.new())
	var play_row := HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 6)
	var check := S.plate_button("Check map", 0, 40)
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check.pressed.connect(_check)
	play_row.add_child(check)
	var save := S.gold_button("SAVE MAP", 150, 44)
	save.pressed.connect(_save)
	play_row.add_child(save)
	rv.add_child(play_row)
	var p1 := S.plate_button("Play it: Pass & Play", 0, 40)
	p1.pressed.connect(func() -> void: _play("hotseat"))
	rv.add_child(p1)
	var p2 := S.plate_button("Play it: TERA vs computer", 0, 40)
	p2.pressed.connect(func() -> void: _play("ai_kaiju"))
	rv.add_child(p2)

	rv.add_child(HSeparator.new())
	rv.add_child(S.heading("NEW MAP", 16))
	size_row = HBoxContainer.new()
	rv.add_child(size_row)
	var nb := HBoxContainer.new()
	nb.add_theme_constant_override("separation", 6)
	var blank := S.plate_button("Blank map", 0, 38)
	blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blank.pressed.connect(func() -> void:
		_push_undo()
		var sz: Vector2i = SIZES[size_pick]
		_set_map(CustomMaps.blank(rules, sz.x, sz.y)))
	nb.add_child(blank)
	var std := S.plate_button("Copy standard map", 0, 38)
	std.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	std.pressed.connect(func() -> void:
		_push_undo()
		_set_map(CustomMaps.from_rules(Rules.load_default())))
	nb.add_child(std)
	rv.add_child(nb)

	rv.add_child(HSeparator.new())
	rv.add_child(S.heading("SAVED MAPS", 16))
	saved_box = VBoxContainer.new()
	rv.add_child(saved_box)


func open() -> void:
	rules = Rules.load_default()
	if map.is_empty():
		_set_map(CustomMaps.from_rules(rules))
	_refresh_tools()
	_refresh_saved()
	visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_Z and event.ctrl_pressed:
		_undo()


func _set_map(m: Dictionary) -> void:
	map = m
	canvas.rules = rules
	_check()


func _push_undo() -> void:
	undo_stack.append(map.duplicate(true))
	if undo_stack.size() > 60:
		undo_stack.pop_front()
	undo_btn.disabled = false


func _undo() -> void:
	if undo_stack.is_empty():
		return
	map = undo_stack.pop_back()
	undo_btn.disabled = undo_stack.is_empty()
	_check()


# ------------------------------------------------------------------ editing

func _paint(c: Vector2i) -> void:
	if tool.begins_with("terrain:"):
		CustomMaps.set_terrain(map, c.x, c.y, tool.trim_prefix("terrain:"))
	elif tool.begins_with("node:"):
		_remove_at(c)
		_make_land(c)
		var o: int = owner_pick - 1
		map["nodes"].append({"element": tool.trim_prefix("node:"), "cell": [c.x, c.y], "owner": o})
	elif tool.begins_with("hq:"):
		var pl: int = int(tool.trim_prefix("hq:"))
		var keep: Array = []
		for h in map["hq"]:
			if int(h.get("player", -1)) != pl:
				keep.append(h)
		map["hq"] = keep
		_remove_at(c)
		_make_land(c)
		map["hq"].append({"player": pl, "cell": [c.x, c.y]})
	elif tool == "erase":
		_remove_at(c)
	_check()


func _erase(c: Vector2i) -> void:
	_remove_at(c)
	_check()


## Nodes and HQs need walkable land: painting one on water or a mountain turns that hex to plains.
func _make_land(c: Vector2i) -> void:
	var t: String = CustomMaps.terrain_at(map, c.x, c.y)
	if not rules.can_enter("ground", t):
		CustomMaps.set_terrain(map, c.x, c.y, "plains")


func _remove_at(c: Vector2i) -> void:
	var nodes: Array = []
	for n in map.get("nodes", []):
		if Vector2i(int(n["cell"][0]), int(n["cell"][1])) != c:
			nodes.append(n)
	map["nodes"] = nodes
	var hqs: Array = []
	for h in map.get("hq", []):
		if Vector2i(int(h["cell"][0]), int(h["cell"][1])) != c:
			hqs.append(h)
	map["hq"] = hqs


func _check() -> void:
	checked = CustomMaps.validate(map, rules)
	canvas.set_map(map, checked["map"])
	var lines: Array = []
	if checked["ok"]:
		lines.append("[color=#7dffa0]Map is ready to play.[/color] C and S show where each side's commander and scout start.")
	else:
		for e in checked["errors"].slice(0, 3):
			lines.append("[color=#ff7a7a]• %s[/color]" % e)
		if checked["errors"].size() > 3:
			lines.append("[color=#ff7a7a]...and %d more.[/color]" % (checked["errors"].size() - 3))
	for wn in checked["warnings"]:
		lines.append("[color=#e0b030]Note: %s[/color]" % wn)
	status_label.text = "\n".join(lines)


func _save() -> String:
	_check()
	if not checked["ok"]:
		status_label.text = "[color=#ff7a7a]Fix the problems below before saving.[/color]\n" + status_label.text
		return ""
	var id: String = CustomMaps.save(name_edit.text, map)
	if id == "":
		status_label.text = "[color=#ff7a7a]Could not write the save file.[/color]"
		return ""
	status_label.text = "[color=#7dffa0]Saved \"%s\". Pick it from the map list in the main menu.[/color]" % name_edit.text
	_refresh_saved()
	return id


func _play(mode: String) -> void:
	var id: String = _save()
	if id != "":
		play_requested.emit(id, mode)


# ------------------------------------------------------------------ panels

func _refresh_tools() -> void:
	for c in tool_box.get_children():
		c.queue_free()
	for t in TERRAIN_TOOLS:
		_tool_button(t.capitalize(), "terrain:" + t)
	for e in CustomMaps.NODE_ELEMENTS:
		_tool_button("Gray node" if e == "adaptive" else "%s node" % e.capitalize(), "node:" + e)
	_tool_button("TERA HQ", "hq:0")
	_tool_button("Kaiju HQ", "hq:1")
	_tool_button("Eraser", "erase")
	for c in owner_row.get_children():
		c.queue_free()
	owner_row.add_child(S.stepper("Node owner", OWNERS[owner_pick], func(step: int) -> void:
		owner_pick = (owner_pick + step + OWNERS.size()) % OWNERS.size()
		_refresh_tools()))
	owner_row.visible = tool.begins_with("node:")
	for c in size_row.get_children():
		c.queue_free()
	size_row.add_child(S.stepper("Size", "%d x %d" % [SIZES[size_pick].x, SIZES[size_pick].y], func(step: int) -> void:
		size_pick = (size_pick + step + SIZES.size()) % SIZES.size()
		_refresh_tools()))


func _tool_button(text: String, id: String) -> void:
	var b := S.row_button(text, tool == id, 36)
	b.custom_minimum_size = Vector2(98, 36)
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(func() -> void:
		tool = id
		canvas.drag_paint = id.begins_with("terrain:")
		_refresh_tools())
	tool_box.add_child(b)


func _refresh_saved() -> void:
	for c in saved_box.get_children():
		c.queue_free()
	var list: Array = CustomMaps.list_saved()
	if list.is_empty():
		saved_box.add_child(S.label("No saved maps yet.", 13, S.TEXT_DIM))
	for entry in list:
		var id: String = str(entry["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var load_b := S.row_button(str(entry["name"]).trim_suffix(" (custom)"), false, 36)
		load_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		load_b.pressed.connect(func() -> void:
			var data: Dictionary = CustomMaps.load_map(id)
			if data.has("map"):
				_push_undo()
				name_edit.text = str(data.get("name", "My Map"))
				_set_map(data["map"]))
		row.add_child(load_b)
		var del := S.plate_button("Delete", 70, 36)
		del.pressed.connect(func() -> void:
			# Two presses to delete, so a stray click can't lose a map.
			if del.text == "Sure?":
				CustomMaps.delete(id)
				_refresh_saved()
			else:
				del.text = "Sure?")
		row.add_child(del)
		saved_box.add_child(row)

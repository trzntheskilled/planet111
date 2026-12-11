extends Control
## Draws a map being edited in the map builder and turns mouse input into paint strokes.
## Left button paints (hold and drag for terrain). Right button erases a node or HQ.

signal stroke_started
signal cell_painted(cell: Vector2i)   # offset (col, row)
signal cell_erased(cell: Vector2i)

const Hex = preload("res://scripts/core/hex.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")

const OWNER_COLORS: Array[Color] = [Color("#5fe0ff"), Color("#e0284a")]
const NEUTRAL: Color = Color("#9aa0a8")
const LETTERS: Dictionary = {"earth": "E", "fire": "F", "wind": "Wi", "water": "Wa"}

var map: Dictionary = {}
var rules: RefCounted = null
var preview: Dictionary = {}        # last checked map (has starting units and docks filled in)
var interactive: bool = true
var drag_paint: bool = true        # false for tools that place one thing per click
var hover: Vector2i = Vector2i(-1, -1)
var _painting: bool = false
var _last: Vector2i = Vector2i(-1, -1)
var _tex: Dictionary = {}
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_map(m: Dictionary, checked: Dictionary = {}) -> void:
	map = m
	preview = checked
	queue_redraw()


func dims() -> Vector2i:
	var rows: Array = map.get("rows", [])
	return Vector2i(str(rows[0]).length() if not rows.is_empty() else 0, rows.size())


func hex_size() -> float:
	var d: Vector2i = dims()
	if d.x == 0:
		return 20.0
	var by_w: float = (size.x - 8.0) / (Hex.SQRT3 * (float(d.x) + 0.5))
	var by_h: float = (size.y - 8.0) / (1.5 * float(d.y - 1) + 2.0)
	return maxf(6.0, minf(by_w, by_h))


func origin() -> Vector2:
	var d: Vector2i = dims()
	var hs: float = hex_size()
	var total := Vector2(Hex.SQRT3 * hs * (float(d.x) + 0.5), hs * (1.5 * float(d.y - 1) + 2.0))
	return (size - total) * 0.5 + Vector2(Hex.SQRT3 * hs * 0.5, hs)


func cell_center(c: Vector2i) -> Vector2:
	return Hex.to_pixel(Hex.offset_to_axial(c.x, c.y), hex_size()) + origin()


func cell_at(p: Vector2) -> Vector2i:
	var a: Vector2i = Hex.from_pixel(p - origin(), hex_size())
	var o: Vector2i = Hex.axial_to_offset(a)
	var d: Vector2i = dims()
	if o.x < 0 or o.y < 0 or o.x >= d.x or o.y >= d.y:
		return Vector2i(-1, -1)
	return o


func _gui_input(event: InputEvent) -> void:
	if not interactive or map.is_empty():
		return
	if event is InputEventMouseButton:
		var c: Vector2i = cell_at(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_painting = true
				_last = Vector2i(-1, -1)
				stroke_started.emit()
				if c.x >= 0:
					_last = c
					cell_painted.emit(c)
			else:
				_painting = false
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and c.x >= 0:
			stroke_started.emit()
			cell_erased.emit(c)
			accept_event()
	elif event is InputEventMouseMotion:
		var c2: Vector2i = cell_at(event.position)
		if c2 != hover:
			hover = c2
			queue_redraw()
		if _painting and drag_paint and c2.x >= 0 and c2 != _last:
			_last = c2
			cell_painted.emit(c2)


func _texture(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex.has(path):
		_tex[path] = load("res://" + path) if ResourceLoader.exists("res://" + path) else null
	return _tex[path]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0f1016"))
	if map.is_empty() or rules == null:
		return
	var d: Vector2i = dims()
	var hs: float = hex_size()
	var w: float = hs * Hex.SQRT3
	var h: float = hs * 2.0
	for row in d.y:
		for col in d.x:
			var c := Vector2i(col, row)
			var center: Vector2 = cell_center(c)
			var t: String = CustomMaps.terrain_at(map, col, row)
			var td: Dictionary = rules.terrain_def(t)
			var tex: Texture2D = _texture(str(td.get("asset", "")))
			var tint: Color = Color(str(td.get("tint", "#ffffff")))
			if tex != null:
				draw_texture_rect(tex, Rect2(center - Vector2(w, h) * 0.5, Vector2(w, h)), false, tint)
			else:
				draw_colored_polygon(Hex.corners(center, hs - 1.0), Color(0.3, 0.4, 0.3))
			if not rules.is_water(t) and not rules.can_enter("ground", t):
				# Mark land hexes that block ground movement (asks the rules, so it follows the engine).
				draw_colored_polygon(Hex.corners(center, hs * 0.42), Color(0.1, 0.1, 0.12, 0.55))
				var s: String = "M" if t == "mountain" else "X"
				draw_string(_font, center + Vector2(-hs * 0.18, hs * 0.18), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(hs * 0.5), Color(1, 1, 1, 0.7))
			var pts: PackedVector2Array = Hex.corners(center, hs - 0.5)
			pts.append(pts[0])
			draw_polyline(pts, Color(1, 1, 1, 0.13), 1.0)

	var fs: int = maxi(9, int(hs * 0.42))
	for n in map.get("nodes", []):
		var c3 := Vector2i(int(n["cell"][0]), int(n["cell"][1]))
		var p: Vector2 = cell_center(c3)
		var own: int = int(n.get("owner", -1))
		var oc: Color = OWNER_COLORS[own] if own >= 0 and own <= 1 else NEUTRAL
		var ec: Color = Color(str(rules.scenario.get("element_colors", {}).get(str(n["element"]), "#ffffff")))
		var ring: PackedVector2Array = Hex.corners(p, hs - 3.0)
		ring.append(ring[0])
		draw_polyline(ring, oc, 2.5)
		draw_circle(p, hs * 0.42, Color(0.05, 0.06, 0.1, 0.92))
		draw_circle(p, hs * 0.32, ec)
		draw_arc(p, hs * 0.42, 0, TAU, 24, oc, 2.0)
		var letter: String = LETTERS.get(str(n["element"]), "?")
		var lw: float = _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, p + Vector2(-lw * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.05, 0.08))
	for hq in map.get("hq", []):
		var c4 := Vector2i(int(hq["cell"][0]), int(hq["cell"][1]))
		var p2: Vector2 = cell_center(c4)
		var oc2: Color = OWNER_COLORS[clampi(int(hq.get("player", 0)), 0, 1)]
		var r := Rect2(p2 - Vector2(hs * 0.55, hs * 0.38), Vector2(hs * 1.1, hs * 0.76))
		draw_rect(r, Color(0.05, 0.06, 0.1, 0.95))
		draw_rect(r, oc2, false, 2.5)
		var hw: float = _font.get_string_size("HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, p2 + Vector2(-hw * 0.5, fs * 0.36), "HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc2)

	# Ghosts of what the checker filled in: starting commander (C) and scout (S), water docks.
	for su in preview.get("starting_units", []):
		var c5 := Vector2i(int(su["cell"][0]), int(su["cell"][1]))
		var p3: Vector2 = cell_center(c5)
		var oc3: Color = OWNER_COLORS[clampi(int(su["player"]), 0, 1)]
		draw_circle(p3, hs * 0.3, Color(oc3, 0.35))
		draw_arc(p3, hs * 0.3, 0, TAU, 20, oc3, 1.5)
		var k: String = "C" if str(su["kind"]) == "commander" else "S"
		draw_string(_font, p3 + Vector2(-fs * 0.3, fs * 0.36), k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	for n2 in preview.get("nodes", []):
		if n2.has("dock"):
			var dp: Vector2 = cell_center(Vector2i(int(n2["dock"][0]), int(n2["dock"][1])))
			draw_arc(dp, hs * 0.25, 0, TAU, 16, Color("#2a7bff"), 2.0)
			draw_line(dp + Vector2(0, -hs * 0.2), dp + Vector2(0, hs * 0.2), Color("#bfe8ff"), 2.0)

	if interactive and hover.x >= 0:
		var hp: PackedVector2Array = Hex.corners(cell_center(hover), hs - 1.0)
		hp.append(hp[0])
		draw_polyline(hp, Color(1, 0.85, 0.2), 2.5)

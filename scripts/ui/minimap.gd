extends Control
## Small overview of the whole battlefield: terrain, node ownership, and visible units.
## Clicking it focuses that hex on the main map.

signal cell_picked(cell: Vector2i)

const Hex = preload("res://scripts/core/hex.gd")

var game: RefCounted = null
var viewer: int = 0
var focus: Vector2i = Vector2i(-99, -99)
const OWN: Array[Color] = [Color("#3fb8e0"), Color("#e0465a")]


func _hex_size() -> float:
	if game == null or game.width == 0:
		return 6.0
	var by_w: float = size.x / (Hex.SQRT3 * (float(game.width) + 0.5))
	var by_h: float = size.y / (1.5 * float(game.height) + 0.5)
	return minf(by_w, by_h)


func _center(a: Vector2i, hs: float) -> Vector2:
	return Hex.to_pixel(a, hs) + Vector2(hs * Hex.SQRT3 * 0.5, hs)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#14151c"))
	if game == null:
		return
	var hs: float = _hex_size()
	for c in game.terrain.keys():
		var t: String = game.terrain[c]
		var col := Color("#3d5a2a")
		if game.rules.is_water(t):
			col = Color("#1f4a7a")
		elif t in ["mountain", "building"]:
			col = Color("#5a5d66")
		elif t in ["forest", "hills"]:
			col = Color("#2f4a22")
		draw_colored_polygon(Hex.corners(_center(c, hs), hs * 0.95), col)
	for n in game.nodes:
		var oc: Color = OWN[n.owner] if n.owner >= 0 else Color("#9aa0a8")
		draw_circle(_center(n.cell, hs), hs * (0.75 if n.is_hq else 0.5), oc)
	for u in game.units.values():
		if game.is_visible_to(u, viewer):
			draw_rect(Rect2(_center(u.cell, hs) - Vector2(2.5, 2.5), Vector2(5, 5)), Color.WHITE if u.owner == viewer else Color("#ff6b78"))
	if game.in_bounds(focus):
		draw_arc(_center(focus, hs), hs * 1.6, 0, TAU, 16, Color("#e0b030"), 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#3a3d4a"), false, 1.5)


func _gui_input(event: InputEvent) -> void:
	if game == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hs: float = _hex_size()
		var c: Vector2i = Hex.from_pixel(event.position - Vector2(hs * Hex.SQRT3 * 0.5, hs), hs)
		if game.in_bounds(c):
			cell_picked.emit(c)
		accept_event()

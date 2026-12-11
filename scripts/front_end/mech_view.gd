extends Control
## Draws a TERA TEK mech assembled from the Foundry kit's five interchangeable parts
## (rig mech_r_v1: every part is a 128x128 layer already placed on the shared rig, pivot 64,112).
## Chassis class only scales the whole machine about its ground pivot. Mechs never evolve.

const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")

var parts: Dictionary = {}       # slot -> frame letter, e.g. {"head": "a", "chest": "d", ...}
var chassis: String = "medium"
var show_ground: bool = true
var _tex: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_mech(p_parts: Dictionary, p_chassis: String) -> void:
	parts = p_parts.duplicate()
	chassis = p_chassis
	queue_redraw()


func _part_tex(slot: String) -> Texture2D:
	var path: String = "res://assets/mechs/frame_%s_%s.png" % [str(parts.get(slot, "a")), slot]
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


func _draw() -> void:
	var o: Dictionary = PilotRoster.options()
	var cls_scale: float = float(o.get("chassis_draw_scale", {}).get(chassis, 1.0))
	# The machine fills about x 16-112, y 30-112 of the 128 px rig. Fit that, with room for heavy.
	var fit: float = minf(size.x / 100.0, size.y * 0.9 / 84.0) / 1.15
	var s: float = fit * cls_scale
	var pivot: Vector2 = Vector2(size.x * 0.5, size.y * 0.92)
	if show_ground:
		var pts := PackedVector2Array()
		for i in 24:
			var a: float = TAU * i / 24.0
			pts.append(pivot + Vector2(cos(a) * 46.0 * s, sin(a) * 9.0 * s))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.45))
	draw_set_transform(pivot, 0.0, Vector2(s, s))
	for slot in o.get("mech_slots_draw_order", ["arm_l", "legs", "chest", "head", "arm_r"]):
		var t: Texture2D = _part_tex(str(slot))
		if t != null:
			draw_texture(t, Vector2(-64, -112))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

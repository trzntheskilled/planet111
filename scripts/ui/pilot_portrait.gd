extends Control
## A human Oni pilot portrait built from the Foundry kit layers (assets/pilots, rig pilot_front_v1).
## Draw order: background, clothing, face, eyes, brows, hair. Pilots made in the pilot creator
## show the look the player picked; other pilots get a fixed look picked from their roster id.
## Non-pilot units (Kaiju, droids, support) show their own sprite instead.

const LAYERS: Array = [["background", 4], ["clothing", 4], ["face", 4], ["eyes", 4], ["brows", 4], ["hair", 6]]
const LETTERS: String = "abcdef"
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")

var _layers: Array[Texture2D] = []
var _sprite: Texture2D = null
var frame_color: Color = Color("#e0b030")
## When set, only this part of the 128x128 portrait is shown (Pilot Foundry swatches zoom on a part).
var src_rect: Rect2 = Rect2()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Pick a stable look for a pilot from any id string.
func show_pilot(pilot_id: String) -> void:
	# Pilots made in the pilot creator keep the face the player chose.
	var custom: Dictionary = PilotRoster.look_for(pilot_id)
	if not custom.is_empty():
		show_look(custom)
		return
	_sprite = null
	_layers.clear()
	var h: int = abs(pilot_id.hash())
	for i in LAYERS.size():
		var part: String = LAYERS[i][0]
		var count: int = LAYERS[i][1]
		var pick: int = (h >> (i * 3)) % count
		var path: String = "res://assets/pilots/%s_%s.png" % [part, LETTERS[pick]]
		if ResourceLoader.exists(path):
			_layers.append(load(path))
	queue_redraw()


## Show an exact look: { "background": "a", "clothing": "c", "face": "b", ... }.
func show_look(look: Dictionary) -> void:
	_sprite = null
	_layers.clear()
	for entry in LAYERS:
		var part: String = entry[0]
		var path: String = "res://assets/pilots/%s_%s.png" % [part, str(look.get(part, "a"))]
		if ResourceLoader.exists(path):
			_layers.append(load(path))
	queue_redraw()


func show_sprite(asset: String) -> void:
	_layers.clear()
	_sprite = load("res://" + asset) if asset != "" and ResourceLoader.exists("res://" + asset) else null
	queue_redraw()


func clear_view() -> void:
	_layers.clear()
	_sprite = null
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("#14151c"))
	for t in _layers:
		if src_rect.size != Vector2.ZERO:
			draw_texture_rect_region(t, r, src_rect)
		else:
			draw_texture_rect(t, r, false)
	if _sprite != null and _sprite.get_width() == 64:
		# Native 64x64 battle sprite (feet at 32,61): integer zoom only, nearest filter.
		var z: float = maxf(1.0, floorf(minf(size.x, size.y) / 56.0))
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.95), 0.0, Vector2(z, z))
		draw_texture(_sprite, Vector2(-32, -61))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif _sprite != null:
		# Bigger art (Kaiju 96-160 px cells, legacy 256 px sheets): fit the box, but only at a crisp
		# scale (whole numbers, or 1/2, 1/4) so pixels never blur. Feet sit near the bottom edge.
		var tw: float = float(_sprite.get_width())
		var th: float = float(_sprite.get_height())
		var fit: float = minf(size.x, size.y) / maxf(tw, th) * (1.25 if tw >= 256.0 else 1.0)
		var s: float = floorf(fit) if fit >= 1.0 else (0.5 if fit >= 0.5 else 0.25)
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.97), 0.0, Vector2(s, s))
		draw_texture(_sprite, Vector2(-tw * 0.5, -th * (0.94 if tw >= 256.0 else 0.98)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(r, frame_color, false, 2.0)

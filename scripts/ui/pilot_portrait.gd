extends Control
## A human Oni pilot portrait built from the Foundry kit layers (assets/pilots, rig pilot_front_v1).
## Draw order: background, clothing, face, eyes, brows, hair. Until the pilot creator exists,
## each pilot gets a fixed look picked from their roster id, so it never changes between turns.
## Non-pilot units (Kaiju, droids, support) show their own sprite instead.

const LAYERS: Array = [["background", 4], ["clothing", 4], ["face", 4], ["eyes", 4], ["brows", 4], ["hair", 6]]
const LETTERS: String = "abcdef"

var _layers: Array[Texture2D] = []
var _sprite: Texture2D = null
var frame_color: Color = Color("#e0b030")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Pick a stable look for a pilot from any id string.
func show_pilot(pilot_id: String) -> void:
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
		draw_texture_rect(t, r, false)
	if _sprite != null:
		var s: float = minf(size.x, size.y) / 256.0 * 1.25
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.95), 0.0, Vector2(s, s))
		draw_texture(_sprite, Vector2(-128, -240))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(r, frame_color, false, 2.0)

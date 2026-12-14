extends RefCounted
## Kaiju looks from the Hollow Earth ritual chamber (v0.14.8). One look per Kaiju line, used at every
## stage: { "wings": "water", "hide": "#rrggbb", "glow": "#rrggbb", "wing_color": "#rrggbb" }.
## wings = which element's wings grow on the body (the bird rig's swappable module); hide / glow
## recolour the body (PaintSwap.swap_kaiju); wing_color recolours only the wings (its glow parts).
## A look that changes the wings or colours them apart is drawn from the body + wings layers
## (assets/units/kaiju_v2/layers) as a standing sprite; colour-only looks keep the animations.
## Saved to user://chamber/kaiju_looks.json.

const Storage = preload("res://scripts/front_end/storage.gd")
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")

const FILE: String = "chamber/kaiju_looks.json"
const LAYERS: String = "assets/units/kaiju_v2/layers/"
const ELEMENTS: Array[String] = ["fire", "water", "wind", "earth"]

static var _cache: Dictionary = {}


static func load_all() -> Dictionary:
	var d: Variant = Storage.load_json(FILE).get("looks", {})
	return d if d is Dictionary else {}


static func save_all(looks: Dictionary) -> bool:
	return Storage.save_json(FILE, {"schema_version": 1, "looks": looks})


## Layer files for a stage (tier 0-2) of a bird whose own element is own_el.
static func layer_paths(own_el: String, tier: int, wings_el: String) -> Array:
	var st: String = "" if tier <= 0 else "_s%d" % (tier + 1)
	var body: String = LAYERS + "body%s_%s.png" % [st, own_el]
	if own_el == "fire" and tier == 2 and ResourceLoader.exists("res://" + LAYERS + "body_s3_fire_tail3.png"):
		body = LAYERS + "body_s3_fire_tail3.png"
	return [body, LAYERS + "wings%s_%s.png" % [st, wings_el if wings_el in ELEMENTS else own_el]]


## True when the look needs the layered (standing) drawing instead of the animated strips.
static func needs_layers(look: Dictionary, own_el: String) -> bool:
	var w: String = str(look.get("wings", ""))
	return (w != "" and w != own_el) or str(look.get("wing_color", "")) != ""


static func _img(t: Texture2D) -> Image:
	var i: Image = t.get_image().duplicate()
	if i.is_compressed():
		i.decompress()
	i.convert(Image.FORMAT_RGBA8)
	return i


## Body + wings with their colours, as one texture the size of the stage cell (cached).
static func compose(own_el: String, tier: int, look: Dictionary) -> Texture2D:
	var key: String = "%s|%d|%s" % [own_el, tier, JSON.stringify(look, "", true)]
	if _cache.has(key):
		return _cache[key]
	var paths: Array = layer_paths(own_el, tier, str(look.get("wings", own_el)))
	if not ResourceLoader.exists("res://" + str(paths[0])) or not ResourceLoader.exists("res://" + str(paths[1])):
		return null
	var body: Texture2D = PaintSwap.swap(load("res://" + str(paths[0])), {"hide": str(look.get("hide", "")), "glow": str(look.get("glow", ""))})
	var wc: String = str(look.get("wing_color", ""))
	var wings: Texture2D = PaintSwap.swap(load("res://" + str(paths[1])), {"hide": wc if wc != "" else str(look.get("hide", "")), "glow": wc if wc != "" else str(look.get("glow", ""))})
	var out: Image = _img(body)
	out.blend_rect(_img(wings), Rect2i(Vector2i.ZERO, out.get_size()), Vector2i.ZERO)
	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex

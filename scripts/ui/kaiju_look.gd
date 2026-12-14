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
## v0.14.9 mutation overlays: look keys "scars" / "spikes" / "horns" = "1".."3", colours "<type>_color".
const MUTATIONS: Array[String] = ["scars", "spikes", "horns"]
const MUT_PATH: String = "assets/units/kaiju_v2/mutations/%s_s%d_%d.png"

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
	for m in MUTATIONS:
		if str(look.get(m, "")) != "":
			return true
	return (w != "" and w != own_el) or str(look.get("wing_color", "")) != ""


## The overlay file of a mutation option at a stage ("" when none is picked).
static func mutation_path(kind: String, tier: int, option: String) -> String:
	if option == "" or not option.is_valid_int():
		return ""
	return MUT_PATH % [kind, clampi(tier, 0, 2) + 1, int(option)]


## A piece recoloured through a 3-stop ramp built from one colour (shadow, the colour, highlight),
## normalised by the piece's own 3rd / 97th percentile luminance, as in the pilot kit.
static func ramp_recolour(img: Image, hex: String) -> void:
	if hex == "" or not Color.html_is_valid(hex):
		return
	var c := Color(hex)
	var stops: Array[Color] = [c.darkened(0.72), c, c.lerp(Color.WHITE, 0.55)]
	var data: PackedByteArray = img.get_data()
	var ys := PackedFloat32Array()
	for i in data.size() / 4:
		if data[i * 4 + 3] > 0:
			ys.append(0.299 * data[i * 4] + 0.587 * data[i * 4 + 1] + 0.114 * data[i * 4 + 2])
	if ys.is_empty():
		return
	ys.sort()
	var lo: float = ys[int(0.03 * (ys.size() - 1))]
	var span: float = maxf(ys[int(0.97 * (ys.size() - 1))] - lo, 1.0)
	for i in data.size() / 4:
		var o: int = i * 4
		if data[o + 3] == 0:
			continue
		var t: float = clampf((0.299 * data[o] + 0.587 * data[o + 1] + 0.114 * data[o + 2] - lo) / span, 0.0, 1.0)
		var nc: Color = stops[0].lerp(stops[1], t * 2.0) if t < 0.5 else stops[1].lerp(stops[2], (t - 0.5) * 2.0)
		data[o] = int(round(nc.r * 255.0))
		data[o + 1] = int(round(nc.g * 255.0))
		data[o + 2] = int(round(nc.b * 255.0))
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)


static func _overlay(out: Image, look: Dictionary, kind: String, tier: int) -> void:
	var path: String = mutation_path(kind, tier, str(look.get(kind, "")))
	if path == "" or not ResourceLoader.exists("res://" + path):
		return
	var img: Image = _img(load("res://" + path))
	ramp_recolour(img, str(look.get(kind + "_color", "")))
	out.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)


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
	# Draw order: body, scars, wings, spikes, horns.
	var out: Image = _img(body)
	_overlay(out, look, "scars", tier)
	out.blend_rect(_img(wings), Rect2i(Vector2i.ZERO, out.get_size()), Vector2i.ZERO)
	_overlay(out, look, "spikes", tier)
	_overlay(out, look, "horns", tier)
	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex

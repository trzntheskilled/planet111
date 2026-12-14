extends RefCounted
## Colour schemes for TERA units (v0.14.6, creator: "colour schemes for units").
## A scheme is { "primary": "#rrggbb", "accent": "#rrggbb", "lights": "#rrggbb" } ("" or missing keeps
## the drawn colour). Pixels are sorted by colour, keeping their shading:
##   accent = the hazard yellow / gold stripes, lights = cyan eyes and lamps,
##   primary = the gunmetal grey armour (dark outlines stay dark).
## Every recoloured texture is cached by (texture, scheme).

const KEYS: Array[String] = ["primary", "accent", "lights"]

static var _cache: Dictionary = {}


## Only the scheme keys of a dictionary (paint dictionaries also hold per-piece tints).
static func scheme_of(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in KEYS:
		var v: String = str(d.get(k, ""))
		if v != "" and Color.html_is_valid(v):
			out[k] = v
	return out


static func is_empty(d: Dictionary) -> bool:
	return scheme_of(d).is_empty()


## The texture recoloured by the scheme part of d; the original texture when there is none.
static func swap(t: Texture2D, d: Dictionary) -> Texture2D:
	if t == null:
		return null
	if d.has("hide") or d.has("glow"):
		return swap_kaiju(t, d)
	var sc: Dictionary = scheme_of(d)
	if sc.is_empty():
		return t
	var key: String = "%d|%s|%s|%s" % [t.get_rid().get_id(), sc.get("primary", ""), sc.get("accent", ""), sc.get("lights", "")]
	if _cache.has(key):
		return _cache[key]
	var img: Image = t.get_image()
	if img == null:
		return t
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = img.get_data()
	var has_p: bool = sc.has("primary")
	var has_a: bool = sc.has("accent")
	var has_l: bool = sc.has("lights")
	var pc: Color = Color(str(sc.get("primary", "#808080")))
	var ac: Color = Color(str(sc.get("accent", "#ffffff")))
	var lc: Color = Color(str(sc.get("lights", "#ffffff")))
	var memo: Dictionary = {}
	var n: int = data.size() / 4
	for i in n:
		var o: int = i * 4
		if data[o + 3] == 0:
			continue
		var rgb: int = (data[o] << 16) | (data[o + 1] << 8) | data[o + 2]
		var out: int = -1
		if memo.has(rgb):
			out = memo[rgb]
		else:
			out = rgb
			var c := Color8(data[o], data[o + 1], data[o + 2])
			var h: float = c.h
			var s: float = c.s
			var v: float = c.v
			var nc: Color = c
			var changed: bool = false
			if has_a and h > 0.06 and h < 0.19 and s > 0.42 and v > 0.3:
				nc = Color.from_hsv(ac.h, ac.s * minf(1.0, s / 0.75), clampf(v / 0.9 * maxf(ac.v, 0.25), 0.0, 1.0))
				changed = true
			elif has_l and h > 0.42 and h < 0.6 and s > 0.35 and v > 0.5:
				nc = Color.from_hsv(lc.h, lc.s * s, clampf(v * maxf(lc.v, 0.5) / 0.9, 0.0, 1.0))
				changed = true
			elif has_p and s < 0.25 and v > 0.1:
				var tv: float = clampf(v * (0.4 + 1.4 * pc.v), 0.0, 1.0)
				nc = c.lerp(Color.from_hsv(pc.h, pc.s * 0.9, tv), 0.85)
				changed = true
			if changed:
				out = (int(round(nc.r * 255.0)) << 16) | (int(round(nc.g * 255.0)) << 8) | int(round(nc.b * 255.0))
			memo[rgb] = out
		if out != rgb:
			data[o] = (out >> 16) & 255
			data[o + 1] = (out >> 8) & 255
			data[o + 2] = out & 255
	var res := ImageTexture.create_from_image(Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data))
	_cache[key] = res
	return res


## Kaiju colours (v0.14.8 Hollow Earth chamber): "hide" recolours the dark skin and plates, "glow"
## the bright saturated parts (flames, lava cracks, glowing water, eyes). "" keeps the drawn colour.
static func swap_kaiju(t: Texture2D, d: Dictionary) -> Texture2D:
	var hide_hex: String = str(d.get("hide", ""))
	var glow_hex: String = str(d.get("glow", ""))
	var has_h: bool = hide_hex != "" and Color.html_is_valid(hide_hex)
	var has_g: bool = glow_hex != "" and Color.html_is_valid(glow_hex)
	if t == null or (not has_h and not has_g):
		return t
	var key: String = "k%d|%s|%s" % [t.get_rid().get_id(), hide_hex if has_h else "", glow_hex if has_g else ""]
	if _cache.has(key):
		return _cache[key]
	var img: Image = t.get_image()
	if img == null:
		return t
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = img.get_data()
	var hc: Color = Color(hide_hex) if has_h else Color.WHITE
	var gc: Color = Color(glow_hex) if has_g else Color.WHITE
	var memo: Dictionary = {}
	for i in data.size() / 4:
		var o: int = i * 4
		if data[o + 3] == 0:
			continue
		var rgb: int = (data[o] << 16) | (data[o + 1] << 8) | data[o + 2]
		var out: int = rgb
		if memo.has(rgb):
			out = memo[rgb]
		else:
			var c := Color8(data[o], data[o + 1], data[o + 2])
			var nc: Color = c
			if c.s > 0.5 and c.v > 0.55:
				if has_g:
					nc = Color.from_hsv(gc.h, clampf(lerpf(c.s, gc.s, 0.6), 0.0, 1.0), clampf(c.v * (0.75 + 0.3 * gc.v), 0.0, 1.0))
			elif c.v > 0.07 and has_h:
				nc = Color.from_hsv(hc.h, clampf(lerpf(c.s, hc.s, 0.75), 0.0, 1.0), clampf(c.v * (0.55 + 0.9 * hc.v), 0.0, 1.0))
			out = (int(round(nc.r * 255.0)) << 16) | (int(round(nc.g * 255.0)) << 8) | int(round(nc.b * 255.0))
			memo[rgb] = out
		if out != rgb:
			data[o] = (out >> 16) & 255
			data[o + 1] = (out >> 8) & 255
			data[o + 2] = out & 255
	var res := ImageTexture.create_from_image(Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data))
	_cache[key] = res
	return res

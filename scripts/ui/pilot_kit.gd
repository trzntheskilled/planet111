extends RefCounted
## Pilot portrait kit v2 (creator-approved 2026-12-14, data/pilot_kit_v2.json).
## A look is { "face": "look_3", "hair": "cobalt"|"none", "skin": "s2"|"none",
## "background": "hangar"|"plain", "extras": ["scar", ...] }.
## compose() builds one 128x128 portrait texture: background, recoloured face, extras.
## Recolour: luminance inside the hair / skin mask, normalised by the 3rd / 97th percentile of the
## ORIGINAL look's masked pixels, mapped through a 3-stop ramp [shadow, mid, highlight].

const KIT_PATH: String = "res://data/pilot_kit_v2.json"
const SIZE: int = 128

static var _kit: Dictionary = {}
static var _cache: Dictionary = {}
static var _range: Dictionary = {}
static var _imgs: Dictionary = {}


static func kit() -> Dictionary:
	if _kit.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(KIT_PATH))
		_kit = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	return _kit


static func look_ids() -> Array:
	var ids: Array = []
	for l in kit().get("looks", []):
		ids.append(str(l["id"]))
	return ids


const ROLES := ["assault", "heavy", "sniper", "melee"]
const CLASS_NAMES := {"melee":"Vanguard", "heavy":"Bastion", "sniper":"Lancer", "assault":"Warden"}
const DEFAULTS := {"tera_bastion": "look_heavy_1", "tera_lancer": "look_sniper_3", "tera_vanguard": "look_melee_3"}
# Ear, eye and cheek positions in 128 px coordinates.
const POINTS := [
	[92,43,63,27,64,36], [90,47,62,34,63,43], [90,43,57,30,57,41], [70,46,48,32,50,42],
	[59,48,89,53,86,61], [53,46,94,51,89,60], [64,47,97,55,94,64], [56,45,92,54,89,62],
	[98,76,84,71,84,80], [96,68,80,67,82,76], [94,65,81,66,82,76], [91,67,78,67,80,76]
]


static func role(look: Dictionary) -> String:
	for id in ROLES:
		if str(look.get("face", "")).begins_with("look_" + id + "_"):
			return id
	return "assault"


static func faces_for(id: String) -> Array:
	if id == "assault":
		return look_ids()
	var out: Array = []
	for i in range(1, 5):
		out.append("look_%s_%d" % [id, i])
	return out


static func starter(id: String) -> Dictionary:
	var look := from_hash(id)
	if DEFAULTS.has(id):
		look["face"] = DEFAULTS[id]
	return look


static func look_def(id: String) -> Dictionary:
	var group := role({"face": id})
	if group != "assault" and id in faces_for(group):
		var index: int = (ROLES.find(group) - 1) * 4 + faces_for(group).find(id)
		var pt: Array = POINTS[index]
		var base := "assets/pilots_v2/classes/" + id
		return {"file": base + ".png", "hair_mask": base + "_hair.png", "skin_mask": base + "_skin.png",
			"anchors": {"ear": [pt[0], pt[1]], "eye": [pt[2], pt[3]], "cheek": [pt[4], pt[5]]}}
	for l in kit().get("looks", []):
		if str(l["id"]) == id:
			return l
	var ls: Array = kit().get("looks", [])
	return ls[0] if not ls.is_empty() else {}


## True when the look is already in the v2 format.
static func is_v2(look: Dictionary) -> bool:
	return str(look.get("face", "")).begins_with("look_")


## Any look (v2, a v1 layer look, or {}) as a complete v2 look. v1 looks map to a stable v2 look
## picked from their own values, so old saves keep one fixed face.
static func normalize(look: Dictionary, seed_text: String = "") -> Dictionary:
	if is_v2(look):
		var out: Dictionary = look.duplicate(true)
		for k in ["hair", "skin"]:
			if not out.has(k):
				out[k] = "none"
		if not out.has("background"):
			out["background"] = "plain"
		if not out.has("extras") or not (out["extras"] is Array):
			out["extras"] = []
		return out
	return from_hash(seed_text if look.is_empty() else JSON.stringify(look, "", true))


## A stable look from any text (pilot id, old look): drawn colours, one background, no extras.
static func from_hash(text: String) -> Dictionary:
	var h: int = abs(text.hash())
	var ids: Array = look_ids()
	var bgs: Array = kit().get("backgrounds", [])
	return {
		"face": str(ids[h % maxi(1, ids.size())]) if not ids.is_empty() else "look_1",
		"hair": "none",
		"skin": "none",
		"background": str(bgs[1 + (h >> 4) % maxi(1, bgs.size() - 1)]["id"]) if bgs.size() > 1 else "plain",
		"extras": [],
	}


static func _image(path: String) -> Image:
	if _imgs.has(path):
		return _imgs[path]
	_imgs[path] = _load_image(path)
	return _imgs[path]


static func _load_image(path: String) -> Image:
	if path == "" or not ResourceLoader.exists("res://" + path):
		return null
	var t: Texture2D = load("res://" + path)
	if t == null:
		return null
	var img: Image = t.get_image()
	if img == null:
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Masked pixel indices of a mask plus the 3rd / 97th percentile luminance (0-255 scale) of the
## ORIGINAL look inside it; cached per mask.
static func _mask_info(orig: Image, mask_path: String) -> Dictionary:
	if _range.has(mask_path):
		return _range[mask_path]
	var info: Dictionary = {"idx": PackedInt32Array(), "lo": 0.0, "hi": 255.0}
	var mask: Image = _image(mask_path)
	if mask != null:
		var md: PackedByteArray = mask.get_data()
		var od: PackedByteArray = orig.get_data()
		var idx := PackedInt32Array()
		var ys := PackedFloat32Array()
		for i in SIZE * SIZE:
			if md[i * 4] > 127:
				idx.append(i)
				ys.append(0.299 * od[i * 4] + 0.587 * od[i * 4 + 1] + 0.114 * od[i * 4 + 2])
		if not ys.is_empty():
			ys.sort()
			info = {"idx": idx, "lo": ys[int(0.03 * (ys.size() - 1))], "hi": ys[int(0.97 * (ys.size() - 1))]}
		else:
			info["idx"] = idx
	_range[mask_path] = info
	return info


static func _ramp(name: String, kind: String) -> Array:
	var ramps: Dictionary = kit().get("recolour", {}).get(kind, {})
	return ramps.get(name, [])


## Recolour the masked pixels of face (bytes) from the original look through a 3-stop ramp.
static func _recolour(fd: PackedByteArray, orig: Image, mask_path: String, ramp: Array) -> void:
	if ramp.size() < 3:
		return
	var info: Dictionary = _mask_info(orig, mask_path)
	var od: PackedByteArray = orig.get_data()
	var lo: float = info["lo"]
	var span: float = maxf(float(info["hi"]) - lo, 1.0)
	# 256-entry lookup table: luminance -> ramp colour.
	var lut := PackedByteArray()
	lut.resize(256 * 3)
	for v in 256:
		var t: float = clampf((float(v) - lo) / span, 0.0, 1.0)
		var a: Array = ramp[0] if t < 0.5 else ramp[1]
		var b: Array = ramp[1] if t < 0.5 else ramp[2]
		var k: float = t * 2.0 if t < 0.5 else (t - 0.5) * 2.0
		for ch in 3:
			lut[v * 3 + ch] = int(round(float(a[ch]) + (float(b[ch]) - float(a[ch])) * k))
	for i in info["idx"]:
		var o: int = i * 4
		var y: int = clampi(int(0.299 * od[o] + 0.587 * od[o + 1] + 0.114 * od[o + 2]), 0, 255)
		fd[o] = lut[y * 3]
		fd[o + 1] = lut[y * 3 + 1]
		fd[o + 2] = lut[y * 3 + 2]


## The full portrait as one texture (cached by look).
static func compose(look_in: Dictionary) -> Texture2D:
	var look: Dictionary = normalize(look_in)
	var key: String = JSON.stringify(look, "", true)
	if _cache.has(key):
		return _cache[key]
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var bg_def: Dictionary = {}
	for b in kit().get("backgrounds", []):
		if str(b["id"]) == str(look["background"]):
			bg_def = b
	var bg: Image = _image(str(bg_def.get("file", ""))) if bg_def.get("file") != null else null
	if bg != null:
		out.blit_rect(bg, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	else:
		out.fill(Color(str(bg_def.get("color", "#14141c"))))
	var ld: Dictionary = look_def(str(look["face"]))
	var orig: Image = _image(str(ld.get("file", "")))
	if orig != null:
		var fd: PackedByteArray = orig.get_data()
		if str(look["hair"]) != "none":
			_recolour(fd, orig, str(ld.get("hair_mask", "")), _ramp(str(look["hair"]), "hair_ramps"))
		if str(look["skin"]) != "none":
			_recolour(fd, orig, str(ld.get("skin_mask", "")), _ramp(str(look["skin"]), "skin_ramps"))
		var face := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, fd)
		out.blend_rect(face, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	var ex_defs: Dictionary = kit().get("extras", {})
	for e in look.get("extras", []):
		var ed: Dictionary = ex_defs.get(str(e), {})
		var img: Image = _image(str(ed.get("file", "")))
		if img == null:
			continue
		var anchor: Array = ld.get("anchors", {}).get(str(ed.get("at", "")), [64, 64])
		var pv: Array = ed.get("pivot", [0, 0])
		out.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(int(anchor[0]) - int(pv[0]), int(anchor[1]) - int(pv[1])))
	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex

extends RefCounted
## Draws an empty-hand mech with its arsenal and paint (v0.12 battlefield, v0.13 Hangar preview).
## Everything is in the mech's 64x64 cell: feet anchor (32, 61). Draw order: backpack, mech,
## shoulder, shield, rifle. Paint multiplies a colour into one piece ("body" is the mech itself).

const PaintSwap = preload("res://scripts/ui/paint_swap.gd")

static var _tex: Dictionary = {}


static func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex.has(path):
		_tex[path] = load("res://" + path) as Texture2D if ResourceLoader.exists("res://" + path) else null
	return _tex[path]


static func tint(paint: Dictionary, piece: String, mod: Color) -> Color:
	if paint.has(piece) and Color.html_is_valid(str(paint[piece])):
		var c := Color(str(paint[piece]))
		return Color(mod.r * c.r, mod.g * c.g, mod.b * c.b, mod.a)
	return mod


## Returns false (drawing nothing) when the line has no empty-hand art or mount points.
## Frame index of a line animation (idle / walk / attack) at time t; loop for idle and walk.
static func anim_frame(rules: RefCounted, frame: String, kind: String, t: float) -> int:
	var ms: Array = rules.get_value(["arsenal", "line_anims", frame, "ms", kind], [])
	if ms.is_empty():
		return -1
	var total: int = 0
	for m in ms:
		total += int(m)
	var at: int = int(t * 1000.0)
	if kind != "attack":
		at = at % maxi(1, total)
	var acc: int = 0
	for i in ms.size():
		acc += int(ms[i])
		if at < acc:
			return i
	return ms.size() - 1


## kind / anim_i pick a frame of the line's animation strips (arsenal.line_anims, v0.14.1);
## kind "" or a line without strips draws the still empty-hand sprite.
static func draw(ci: CanvasItem, rules: RefCounted, frame: String, mk: int, loadout: Dictionary, paint: Dictionary, feet: Vector2, scale: float, flip: float, mod: Color = Color.WHITE, kind: String = "", anim_i: int = -1) -> bool:
	var ars: Dictionary = rules.get_value(["arsenal"], {})
	# v0.14.14: Art Standard v2.1 bodies (128 cell, 1:1) when the line has them.
	var v21: Dictionary = ars.get("v21", {})
	if bool(v21.get("enabled", false)):
		var mv: Dictionary = v21.get("mounts", {}).get(frame, {}).get("mk%d" % clampi(mk, 1, 3), {})
		var b21: Texture2D = tex(str(v21.get("body_path", "")) % [frame, clampi(mk, 1, 3)])
		if b21 != null and not mv.is_empty():
			_draw_v21(ci, rules, ars, v21, b21, mv, loadout, paint, feet, scale, flip, mod)
			return true
	var body: Texture2D = tex(str(ars.get("empty_path", "")) % [frame, clampi(mk, 1, 3)])
	var mounts: Dictionary = ars.get("mounts", {}).get(frame, {})
	if body == null or mounts.is_empty():
		return false
	body = PaintSwap.swap(body, paint)
	var la: Dictionary = ars.get("line_anims", {}).get(frame, {})
	var strip: Texture2D = null
	var shift := Vector2.ZERO
	if kind != "" and anim_i >= 0 and not la.is_empty():
		strip = PaintSwap.swap(tex(str(la.get("sheet", "")) % [clampi(mk, 1, 3), kind]), paint)
		var offs: Array = la.get("mount_offsets", {}).get(kind, [])
		if strip != null and anim_i < offs.size():
			shift = Vector2(float(offs[anim_i][0]), float(offs[anim_i][1]))
	ci.draw_set_transform(feet.round(), 0.0, Vector2(flip * scale, scale))
	var origin := Vector2(-32, -61)
	var muzzle := Vector2(-999, -999)
	for slot in ["backpack", "body", "shoulder", "shield", "rifle"]:
		if slot == "body":
			if strip != null:
				ci.draw_texture_rect_region(strip, Rect2(origin, Vector2(64, 64)), Rect2(anim_i * 64, 0, 64, 64), tint(paint, "body", mod))
			else:
				ci.draw_texture(body, origin, tint(paint, "body", mod))
			continue
		var item: String = str(loadout.get(slot, ""))
		if item == "":
			continue
		var idef: Dictionary = rules.arsenal_item(item)
		var it: Texture2D = PaintSwap.swap(tex(str(idef.get("asset_v1", idef.get("asset", "")))), paint)
		if it == null or not mounts.has(slot):
			continue
		var anc: Array = ars.get("anchors", {}).get(slot, [0.5, 0.5])
		var m: Array = mounts[slot]
		var pos := Vector2(float(m[0]) - floorf(it.get_width() * float(anc[0])), float(m[1]) - floorf(it.get_height() * float(anc[1]))) + shift
		ci.draw_texture(it, origin + pos, tint(paint, slot, mod))
		if slot == "rifle":
			muzzle = origin + pos + Vector2(it.get_width(), floorf(it.get_height() * 0.35))
	# Muzzle flash over the attack's shot frames.
	var mz: Dictionary = la.get("muzzle", {})
	var on: Array = (mz.get("on_frames", []) as Array).map(func(v: Variant) -> int: return int(v))
	if strip != null and kind == "attack" and muzzle.x > -999 and on.has(anim_i):
		var ft: Texture2D = tex(str(mz.get("sheet", "")))
		if ft != null:
			var fi: int = on.find(anim_i)
			var o: Array = mz.get("origin", [0, 0])
			ci.draw_texture_rect_region(ft, Rect2(muzzle - Vector2(float(o[0]), float(o[1])), Vector2(float(mz["w"]), float(mz["h"]))), Rect2(fi * float(mz["w"]), 0, float(mz["w"]), float(mz["h"])))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## v2.1 body and v2.1 arsenal, all 1:1 in the 128 cell (feet 64,125); `scale` was made for the old
## 64 cell, so it is halved. Placement follows the art thread's README (arsenal_v21): the hand item
## (rifle or sword) is drawn, then the fist (the body's own pixels) on top so it wraps the grip.
static func _draw_v21(ci: CanvasItem, rules: RefCounted, ars: Dictionary, v21: Dictionary, body: Texture2D, mounts: Dictionary, loadout: Dictionary, paint: Dictionary, feet: Vector2, scale: float, flip: float, mod: Color) -> void:
	var fp: Array = v21.get("feet", [64, 125])
	var origin := Vector2(-float(fp[0]), -float(fp[1]))
	var s: float = scale * 0.5
	var sbody: Texture2D = PaintSwap.swap(body, paint)
	ci.draw_set_transform(feet.round(), 0.0, Vector2(flip * s, s))
	for slot in ["backpack", "body", "rifle", "shoulder", "shield"]:
		if slot == "body":
			ci.draw_texture(sbody, origin, tint(paint, "body", mod))
			continue
		var item: String = str(loadout.get(slot, ""))
		if item == "" or not mounts.has(slot):
			continue
		var it: Texture2D = PaintSwap.swap(tex(str(v21.get("item_path", "assets/arsenal_v21/%s.png")) % item), paint)
		if it == null:
			continue
		var w: int = it.get_width()
		var h: int = it.get_height()
		var mx: int = int(mounts[slot][0])
		var my: int = int(mounts[slot][1])
		var pos := Vector2.ZERO
		match slot:
			"backpack":
				pos = Vector2(mx - (w >> 1) - 4, my - (h >> 1))
			"shoulder":
				pos = Vector2(mx - (w >> 1), my - h + 4)
			"shield":
				pos = Vector2(mx - (w >> 1), my - (h >> 1))
			"rifle":
				if str(rules.arsenal_item(item).get("kind", "")) == "melee":
					pos = Vector2(mx - 6 - int(0.22 * w), my - (h >> 1))
				else:
					pos = Vector2(mx - 4 - int(0.25 * w), my + 1 - int(0.75 * h))
		ci.draw_texture(it, origin + pos, tint(paint, slot, mod))
		if slot == "rifle":
			# The fist wraps the grip: redraw the body's hand pixels over the item.
			var fr := Rect2(mx - 10, my - 6, 11, 13)
			ci.draw_texture_rect_region(sbody, Rect2(origin + fr.position, fr.size), fr, tint(paint, "body", mod))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

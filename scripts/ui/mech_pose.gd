extends RefCounted
## Pose-baked modular mechs (v0.14.28 Vanguard animation test).
##
## The part poses are finished offline (tools/bake_rig_poses.py): every arm pose is made
## once at the source resolution and reduced to whole game pixels. Here we only stack those
## pieces with whole-pixel nudges, then draw ONE outer outline round the finished mech, so
## the saved Hangar mech becomes a single flipbook per animation. Nothing rotates at runtime,
## nothing is filtered, and part seams sit inside the silhouette.
##
## Classes without baked poses (assets/units/rig_pose/<class>/manifest.json) return {} from
## bake() and keep the old part renderer.

const Swap = preload("res://scripts/ui/paint_swap.gd")
const MechDraw = preload("res://scripts/ui/mech_draw.gd")
const DIR := "res://assets/units/rig_pose/%s/"
const ORDER := ["left_arm", "legs", "chest", "head", "right_arm"]
const OUTLINE := Color8(11, 9, 16)
## Working canvas; feet sit at FEET inside it before cropping.
const CANVAS := Vector2i(176, 184)
const FEET := Vector2i(88, 178)

## One shared skeleton per class. Offsets are whole game pixels: b = chest, h = head,
## a = both arms, la / ra = extra for the leading / trailing arm, legs stay planted.
## left_arm is the leading arm (the side the mech faces); pose names come from the manifest.
## Attack clips name their impact frame, the arm pose whose tip carries the flash, and the
## effect: "punch" (spark at the fist), "shot" (cyan muzzle flash) or "slam" (ground burst).
const IDLE := {
	"loop": true,
	"ms": [300, 220, 300, 220],
	"frames": [
		{"b": [0, 0], "h": [0, 0], "a": [0, 0]},
		{"b": [0, 1], "h": [0, 1], "a": [0, 1]},
		{"b": [0, 1], "h": [0, 1], "a": [0, 2]},
		{"b": [0, 0], "h": [0, 1], "a": [0, 1]},
	],
}
const ATTACKS := {
	# Vanguard: wind-up holds, the swing is a quick smear, the impact holds, then settle.
	"melee": {
		"ms": [150, 60, 190, 150], "impact": 2, "tip": ["left_arm", "punch"], "fx": "punch",
		"frames": [
			{"b": [-1, 1], "h": [-1, 1], "a": [-1, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [1, 0], "h": [1, 0], "a": [1, 0], "left_arm": "reach", "right_arm": "swing"},
			{"b": [3, 0], "h": [3, 0], "a": [3, 0], "la": [1, 0], "left_arm": "punch", "right_arm": "swing"},
			{"b": [1, 0], "h": [1, 0], "a": [1, 0], "left_arm": "reach", "right_arm": "brace"},
		],
	},
	# Bastion: both fists rise wide (body lifts), then a ground slam (body drops).
	"heavy": {
		"ms": [150, 190, 230, 180], "impact": 2, "tip": ["left_arm", "slam"], "fx": "slam",
		"frames": [
			{"b": [0, -1], "h": [0, -1], "a": [0, -2], "left_arm": "lift", "right_arm": "lift"},
			{"b": [0, -3], "h": [0, -3], "a": [0, -5], "left_arm": "high", "right_arm": "high"},
			{"b": [1, 3], "h": [1, 4], "a": [1, 5], "left_arm": "slam", "right_arm": "slam"},
			{"b": [0, 1], "h": [0, 1], "a": [0, 1], "left_arm": "rest", "right_arm": "rest"},
		],
	},
	# Lancer: raise, aim (held), fire with recoil, lower.
	"sniper": {
		"ms": [110, 220, 170, 160], "impact": 2, "tip": ["left_arm", "aim"], "fx": "shot",
		"frames": [
			{"b": [0, 0], "h": [0, 0], "a": [0, 0], "left_arm": "reach", "right_arm": "brace"},
			{"b": [1, 0], "h": [1, 0], "a": [1, 0], "left_arm": "aim", "right_arm": "brace"},
			{"b": [-1, 0], "h": [-2, 0], "a": [-1, 0], "la": [-1, 0], "left_arm": "aim", "right_arm": "brace"},
			{"b": [0, 0], "h": [0, 0], "a": [0, 0], "left_arm": "reach", "right_arm": "rest"},
		],
	},
	# Warden: a quick lead jab lands, then the trailing arm follows through across the body.
	"assault": {
		"ms": [100, 180, 160, 150], "impact": 1, "tip": ["left_arm", "jab"], "fx": "punch",
		"frames": [
			{"b": [-1, 1], "h": [-1, 1], "a": [-1, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [2, 0], "h": [2, 0], "a": [2, 0], "la": [1, 0], "left_arm": "jab", "right_arm": "brace"},
			{"b": [3, 0], "h": [4, 0], "a": [3, 0], "ra": [2, 0], "left_arm": "reach", "right_arm": "cross"},
			{"b": [1, 0], "h": [1, 0], "a": [1, 0], "left_arm": "rest", "right_arm": "brace"},
		],
	},
}


static func clips_of(role: String) -> Dictionary:
	return {"idle": IDLE, "attack": ATTACKS.get(role, ATTACKS.melee)}


static var _manifests: Dictionary = {}
static var _images: Dictionary = {}
static var _baked: Dictionary = {}


static func manifest(role: String) -> Dictionary:
	if not _manifests.has(role):
		var path: String = (DIR % role) + "manifest.json"
		var m: Variant = null
		if FileAccess.file_exists(path):
			m = JSON.parse_string(FileAccess.get_file_as_string(path))
		_manifests[role] = m if m is Dictionary else {}
	return _manifests[role]


static func has_poses(role: String) -> bool:
	return not manifest(role).is_empty()


static func _image(role: String, file: String) -> Image:
	var key: String = role + "/" + file
	if not _images.has(key):
		var t: Texture2D = load((DIR % role) + file)
		var img: Image = t.get_image().duplicate() if t != null else null
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
		_images[key] = img
	return _images[key]


static func _series(id: String) -> String:
	return id.get_slice(":", 1)


## {"idle": [Texture2D...], "attack": [...], "feet": Vector2, "fist": Vector2} for a saved
## rig at Mk 1-3, or {} when the class has no baked poses. Cached per design.
static func bake(r: Dictionary, mk: int) -> Dictionary:
	var role: String = str(r.get("role", ""))
	var m: Dictionary = manifest(role)
	if m.is_empty():
		return {}
	mk = clampi(mk, 1, 3)
	var key: String = "%s|%s|%s|%s|%s|%s|%d" % [role, r.head, r.chest, r.left_arm, r.right_arm, r.legs, mk]
	if _baked.has(key):
		return _baked[key]
	var frames: Dictionary = m.get("frames", {})
	var chest: Dictionary = frames.get("%s_%s_%d" % [role, _series(r.chest), mk], {})
	var legs: Dictionary = frames.get("%s_%s_%d" % [role, _series(r.legs), mk], {})
	if chest.is_empty() or legs.is_empty():
		return {}
	var rise: int = int(legs.rise)
	var out: Dictionary = {}
	var clips: Dictionary = {}
	var fist := Vector2.ZERO
	var plays: Dictionary = clips_of(role)
	var tip: Array = plays.attack.tip
	for clip in plays:
		var raw: Array[Image] = []
		for f in plays[clip].frames:
			var img := Image.create(CANVAS.x, CANVAS.y, false, Image.FORMAT_RGBA8)
			# Joint pads: a dark socket behind any arm that left its rest pose, so the
			# shoulder never opens a gap to the background.
			for arm in ["left_arm", "right_arm"]:
				if str(f.get(arm, "rest")) == "rest":
					continue
				var d: Array = f.get("a", [0, 0])
				var c := FEET + Vector2i(int(chest.sockets[arm][0]), int(chest.sockets[arm][1]) - rise) + Vector2i(int(d[0]), int(d[1]))
				_pad(img, c, 5 if role == "heavy" else 3)
			for slot in ORDER:
				var part_key: String = "%s_%s_%d" % [role, _series(r[slot]), mk]
				var pose: String = str(f.get(slot, "rest"))
				var parts: Dictionary = frames.get(part_key, {}).get("parts", {}).get(slot, {})
				var p: Dictionary = parts.get(pose, parts.get("rest", {}))
				if p.is_empty():
					continue
				var src: Image = _image(role, str(p.file))
				if src == null:
					continue
				var d: Array = [0, 0]
				match slot:
					"chest": d = f.get("b", [0, 0])
					"head": d = f.get("h", [0, 0])
					"left_arm", "right_arm": d = f.get("a", [0, 0])
				var at := FEET + Vector2i(int(chest.sockets[slot][0]), int(chest.sockets[slot][1]) - rise) \
					+ Vector2i(int(p.origin[0]), int(p.origin[1])) + Vector2i(int(d[0]), int(d[1]))
				var extra: String = {"left_arm": "la", "right_arm": "ra"}.get(slot, "")
				if extra != "" and f.has(extra):
					at += Vector2i(int(f[extra][0]), int(f[extra][1]))
				img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)
				if clip == "attack" and slot == tip[0] and pose == tip[1] and fist == Vector2.ZERO:
					fist = Vector2(_tip(src, pose == "slam") + at - FEET)
			raw.append(img)
		clips[clip] = raw
	# One crop for every frame so the feet never jump, then one outline round the whole mech.
	var box := Rect2i()
	for clip in clips:
		for img in clips[clip]:
			var used: Rect2i = (img as Image).get_used_rect()
			box = used if not box.has_area() else box.merge(used)
	box = box.grow(1).intersection(Rect2i(Vector2i.ZERO, CANVAS))
	for clip in clips:
		var texs: Array[Texture2D] = []
		for img in clips[clip]:
			var cut: Image = (img as Image).get_region(box)
			_outline(cut)
			texs.append(ImageTexture.create_from_image(cut))
		out[clip] = texs
	out["feet"] = Vector2(FEET - box.position)
	out["fist"] = fist
	out["fx"] = str(plays.attack.fx)
	_baked[key] = out
	return out


static func _pad(img: Image, c: Vector2i, radius: int) -> void:
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var d2: int = x * x + y * y
			if d2 > radius * radius + radius:
				continue
			var col: Color = OUTLINE if d2 > (radius - 1) * (radius - 1) else Color8(57, 55, 69)
			img.set_pixelv(c + Vector2i(x, y), col)


## The far tip of an arm pose (its fist), in the part image.
static func _tip(img: Image, low: bool = false) -> Vector2i:
	var used := img.get_used_rect()
	if low:
		return Vector2i(used.get_center().x, used.end.y - 1)
	var x: int = used.end.x - 1
	var ys: Array[int] = []
	for y in range(used.position.y, used.end.y):
		if img.get_pixel(x, y).a > 0.5:
			ys.append(y)
	return Vector2i(x, ys[ys.size() / 2] if not ys.is_empty() else used.get_center().y)


## A single 1 px outer outline round everything that is opaque.
static func _outline(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var data: PackedByteArray = img.get_data()
	var add: PackedInt32Array = []
	for y in h:
		for x in w:
			var i: int = (y * w + x) * 4
			if data[i + 3] != 0:
				continue
			if (x > 0 and data[i - 1] != 0) or (x < w - 1 and data[i + 7] != 0) \
					or (y > 0 and data[i - w * 4 + 3] != 0) or (y < h - 1 and data[i + w * 4 + 3] != 0):
				add.append(i)
	for i in add:
		data[i] = OUTLINE.r8
		data[i + 1] = OUTLINE.g8
		data[i + 2] = OUTLINE.b8
		data[i + 3] = 255
	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)


## Frame of a clip at time t (seconds). Idle loops; attack holds its last frame.
static func frame_at(clip: String, t: float, role: String = "melee") -> int:
	var c: Dictionary = clips_of(role).get(clip, IDLE)
	var ms: Array = c.ms
	var total: int = 0
	for v in ms:
		total += int(v)
	var at: int = int(t * 1000.0)
	if c.get("loop", false):
		at = posmod(at, total)
	var acc: int = 0
	for i in ms.size():
		acc += int(ms[i])
		if at < acc:
			return i
	return ms.size() - 1


static func clip_time(clip: String, role: String = "melee") -> float:
	var total: int = 0
	for v in clips_of(role).get(clip, IDLE).ms:
		total += int(v)
	return float(total) / 1000.0


## Start of the impact frame, in seconds.
static func impact_time(role: String = "melee") -> float:
	var a: Dictionary = clips_of(role).attack
	var t: int = 0
	for i in int(a.impact):
		t += int(a.ms[i])
	return float(t) / 1000.0


## Draws the baked mech with its feet at `feet`. zoom must be a whole number for crisp pixels.
## t_attack < 0 plays idle at `clock`; otherwise the attack clip at t_attack with its
## impact flash, dust and a 1 px shake. Returns false when the class has no poses.
static func draw(ci: CanvasItem, r: Dictionary, mk: int, paint: Dictionary, feet: Vector2, zoom: float,
		flip: float, mod: Color, clock: float, t_attack: float = -1.0) -> bool:
	var b: Dictionary = bake(r, mk)
	if b.is_empty():
		return false
	var role: String = str(r.get("role", ""))
	var clip: String = "attack" if t_attack >= 0.0 else "idle"
	var fi: int = frame_at(clip, t_attack if t_attack >= 0.0 else clock, role)
	var tex: Texture2D = Swap.swap(b[clip][fi], paint)
	var tint: Color = MechDraw.tint(paint, "body", mod)
	var origin: Vector2 = feet.round()
	var fx: String = str(b.get("fx", "punch"))
	var hit: float = t_attack - impact_time(role) if t_attack >= 0.0 else -1.0
	# A slam shakes harder (2 px, up and down); a shot only kicks.
	var shake: float = 0.0 if fx == "shot" else (2.0 if fx == "slam" else 1.0)
	if hit >= 0.0 and hit < 0.12 and shake > 0.0:
		var sgn: float = 1.0 if int(hit * 40.0) % 2 == 0 else -1.0
		if fx == "slam":
			origin.y += sgn * shake * zoom
		else:
			origin.x += flip * sgn * shake * zoom
	if fx == "slam":
		if hit >= 0.0:
			_dust(ci, origin, zoom, flip, hit)
			_dust(ci, origin, zoom, -flip, hit)
	elif fx == "punch" and t_attack >= 0.0 and fi >= 1:
		_dust(ci, origin, zoom, flip, t_attack - float(clips_of(role).attack.ms[0]) / 1000.0)
	ci.draw_set_transform(origin, 0.0, Vector2(flip * zoom, zoom))
	ci.draw_texture(tex, -b.feet, tint)
	var atk: Dictionary = clips_of(role).attack
	# The flash belongs to the impact frame only: once the arm moves on, it is gone.
	if hit >= 0.0 and hit < float(atk.ms[int(atk.impact)]) / 1000.0:
		match fx:
			"shot":
				# A short energy streak leaves the hand, then the muzzle star.
				var step: int = mini(3, int(hit / 0.05))
				var run: float = [30.0, 52.0, 26.0, 0.0][step]
				if run > 0.0:
					var start: Vector2 = (b.fist + Vector2(6, -1)).round()
					ci.draw_rect(Rect2(start, Vector2(run, 2)), Color("38d8ff"))
					ci.draw_rect(Rect2(start + Vector2(run * 0.3, 0), Vector2(run * 0.7, 1)), Color("e8ffff"))
				_flash(ci, b.fist + Vector2(4, 0), hit, Color("e8ffff"), Color("38d8ff"))
			"slam": _flash(ci, Vector2(4.0, 0.0), hit, Color("fff6c8"), Color("ff8a1c"), true)
			_: _flash(ci, b.fist + Vector2(3, 0), hit)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Pixel impact star at the fist: big, then smaller, then gone (in mech pixels).
## A slam burst is flat (wide, short) along the ground.
static func _flash(ci: CanvasItem, at: Vector2, t: float, hot_col: Color = Color("fff6c8"),
		rim: Color = Color("ff8a1c"), ground: bool = false) -> void:
	var step: int = int(t / 0.05)
	if step > 3:
		return
	var reach: int = [9, 13, 9, 5][step]
	var hot: Color = hot_col if step < 2 else hot_col.lerp(rim, 0.5)
	if ground:
		var c0 := at.round()
		var half: int = [18, 28, 34, 38][step]
		var tall: int = [6, 10, 7, 3][step]
		var a: float = [1.0, 1.0, 0.7, 0.4][step]
		ci.draw_rect(Rect2(c0 + Vector2(-half, -1), Vector2(half * 2, 2)), Color(rim, a))
		for k in range(-half + 2, half - 1, 4):
			var up: int = tall - (abs(k) * tall) / max(1, half)
			ci.draw_rect(Rect2(c0 + Vector2(k, -1 - up), Vector2(2, up)), Color(hot, a))
			ci.draw_rect(Rect2(c0 + Vector2(k, -2 - up), Vector2(2, 1)), Color(rim, a))
		return
	var c := at.round()
	for k in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		for i in range(1, reach):
			var col: Color = hot if i < reach - 2 else rim
			ci.draw_rect(Rect2(c + k * i, Vector2.ONE), col)
	for k in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		for i in range(1, reach / 2):
			ci.draw_rect(Rect2(c + k * i, Vector2.ONE), rim)
	var core: int = 5 if step < 2 else 3
	ci.draw_rect(Rect2(c - Vector2(core / 2, core / 2), Vector2(core, core)), hot)


## Two little dust puffs kicked back from the planted feet as the mech lunges.
static func _dust(ci: CanvasItem, origin: Vector2, zoom: float, flip: float, t: float) -> void:
	if t < 0.0 or t > 0.45:
		return
	var p: float = t / 0.45
	var col := Color(0.78, 0.72, 0.62, 0.85 * (1.0 - p))
	var shade := Color(0.55, 0.5, 0.44, 0.85 * (1.0 - p))
	for i in 3:
		# Each puff is a whole-pixel blob in mech pixels: 4x3, 3x2, 2x2, shrinking as it drifts.
		var w: float = float(4 - i) - (1.0 if p > 0.6 else 0.0)
		var dx: float = -flip * (14.0 + 7.0 * i + 16.0 * p)
		var dy: float = -1.0 - 2.0 * p * float(i + 1)
		var at: Vector2 = (origin + Vector2(dx, dy) * zoom).round()
		ci.draw_rect(Rect2(at, Vector2(w, maxf(1.0, w - 1.0)) * zoom), col)
		ci.draw_rect(Rect2(at + Vector2(0, maxf(1.0, w - 1.0) - 1.0) * zoom, Vector2(w, 1.0) * zoom), shade)

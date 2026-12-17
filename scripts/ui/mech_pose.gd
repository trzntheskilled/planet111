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
	# Vanguard (v0.14.34, creator: melee has the most animated martial arts): jab, cross,
	# a spinning back-fist and a hopping uppercut. Frames with "hit" flash at the fist;
	# "spin" mirrors the whole mech for one frame (the turn of a spin); "l" moves the legs.
	"melee": {
		"ms": [110, 100, 110, 70, 110, 130, 160], "impact": 1, "tip": ["left_arm", "punch"], "fx": "combo",
		"frames": [
			{"b": [-1, 1], "h": [-1, 1], "a": [-1, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [2, 0], "h": [2, 0], "a": [2, 0], "la": [1, 0], "left_arm": "punch", "right_arm": "brace", "hit": "spark"},
			{"b": [3, 0], "h": [3, 0], "a": [3, 0], "ra": [3, 0], "left_arm": "reach", "right_arm": "bash", "hit": "bash"},
			{"b": [3, 0], "h": [3, 0], "a": [3, 0], "l": [2, 0], "left_arm": "cock", "right_arm": "swing", "spin": true},
			{"b": [5, 0], "h": [5, 0], "a": [5, 0], "l": [3, 0], "la": [2, 0], "left_arm": "punch", "right_arm": "brace", "hit": "spark"},
			{"b": [5, -4], "h": [5, -4], "a": [5, -4], "l": [3, -4], "left_arm": "raise", "right_arm": "brace", "hit": "spark"},
			{"b": [2, 1], "h": [2, 1], "a": [2, 1], "l": [1, 0], "left_arm": "reach", "right_arm": "brace"},
		],
	},
	# Bastion up close (v0.14.34): a heavy jab, then the trailing haymaker.
	"heavy_punch": {
		"ms": [170, 190, 200, 180], "impact": 1, "tip": ["left_arm", "punch"], "fx": "combo",
		"frames": [
			{"b": [-1, 1], "h": [-1, 1], "a": [-1, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [2, 0], "h": [2, 0], "a": [2, 0], "la": [1, 0], "left_arm": "punch", "right_arm": "brace", "hit": "spark"},
			{"b": [3, 1], "h": [4, 1], "a": [3, 1], "ra": [3, 0], "left_arm": "reach", "right_arm": "bash", "hit": "bash"},
			{"b": [1, 0], "h": [1, 0], "a": [1, 0], "left_arm": "rest", "right_arm": "rest"},
		],
	},
	# Bastion at range (v0.14.34): braces, and the back launcher fires a missile volley.
	"missile": {
		"ms": [150, 130, 170, 200, 240, 160], "impact": 1, "tip": ["", ""], "fx": "missile",
		"frames": [
			{"b": [0, 1], "h": [0, 1], "a": [0, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [-1, 2], "h": [-1, 2], "a": [-1, 2], "left_arm": "cock", "right_arm": "brace"},
			{"b": [0, 1], "h": [0, 1], "a": [0, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [-1, 2], "h": [-1, 2], "a": [-1, 2], "left_arm": "cock", "right_arm": "brace"},
			{"b": [0, 1], "h": [0, 1], "a": [0, 1], "left_arm": "cock", "right_arm": "brace"},
			{"b": [0, 0], "h": [0, 0], "a": [0, 0]},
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


## v0.14.32 weapons in hand (creator: rifles take both hands). A rifle is held in both
## fists (lead hand on the barrel, grip hand on the stock) and fires with a kick; a sword is
## raised and brought down. The hold poses come from the manifest; bake() picks the pair
## whose fists meet the rifle best for each design.
const WEAPON_ATTACKS := {
	"rifle": {
		"ms": [120, 70, 150, 160], "impact": 1, "fx": "gun",
		"frames": [
			{"b": [0, 0], "h": [0, 0], "a": [0, 0]},
			{"b": [-1, 0], "h": [-1, 0], "a": [-2, 0]},
			{"b": [-1, 0], "h": [-1, 0], "a": [-1, 0]},
			{"b": [0, 0], "h": [0, 0], "a": [0, 0]},
		],
	},
	"sword": {
		"ms": [130, 150, 200, 160], "impact": 2, "fx": "punch",
		"frames": [
			{"b": [0, 0], "h": [0, 0], "a": [0, 0], "left_arm": "guard"},
			{"b": [-1, -1], "h": [-1, -1], "a": [-1, -1], "left_arm": "raise", "blade": "up"},
			{"b": [3, 1], "h": [3, 1], "a": [3, 1], "left_arm": "cut"},
			{"b": [1, 0], "h": [1, 0], "a": [1, 0], "left_arm": "guard"},
		],
	},
}
## v0.14.34 Vanguard with a blade: overhead cut, shield bash, spin, thrust, rising slash.
const BLADE_COMBO := {
	"ms": [110, 90, 120, 120, 70, 130, 140, 160], "impact": 2, "fx": "combo",
	"frames": [
		{"b": [-1, 1], "h": [-1, 1], "a": [-1, 1], "left_arm": "guard", "right_arm": "brace"},
		{"b": [-1, -1], "h": [-1, -1], "a": [-1, -1], "left_arm": "raise", "blade": "up", "right_arm": "brace"},
		{"b": [3, 1], "h": [3, 1], "a": [3, 1], "l": [1, 0], "left_arm": "cut", "right_arm": "brace", "hit": "slash", "arc": "down"},
		{"b": [4, 0], "h": [4, 0], "a": [4, 0], "l": [2, 0], "ra": [3, 0], "left_arm": "cut", "right_arm": "bash", "hit": "bash"},
		{"b": [4, 0], "h": [4, 0], "a": [4, 0], "l": [3, 0], "left_arm": "guard", "right_arm": "swing", "spin": true},
		{"b": [6, 0], "h": [6, 0], "a": [6, 0], "l": [4, 0], "la": [3, 0], "left_arm": "thrust", "right_arm": "brace", "hit": "spark"},
		{"b": [6, -4], "h": [6, -4], "a": [6, -4], "l": [4, -4], "left_arm": "raise", "blade": "up", "right_arm": "brace", "hit": "slash", "arc": "up"},
		{"b": [3, 1], "h": [3, 1], "a": [3, 1], "l": [2, 0], "left_arm": "guard", "right_arm": "brace"},
	],
}
## v0.14.34 Lancer: drops to a kneel, holds the aim, fires with a big kick, rises.
## "kneel" is 0..1 of the drop (the leg art is squashed from the knees, the body sinks).
const SNIPE := {
	"ms": [100, 90, 260, 150, 220, 130], "impact": 3, "fx": "gun",
	"frames": [
		{"b": [0, 0], "h": [0, 0], "a": [0, 0], "kneel": 0.4},
		{"b": [0, 0], "h": [0, 0], "a": [0, 0], "kneel": 0.85},
		{"b": [1, 0], "h": [1, 0], "a": [1, 0], "kneel": 1.0},
		{"b": [-2, 0], "h": [-2, 0], "a": [-3, 0], "kneel": 1.0},
		{"b": [-1, 0], "h": [-1, 0], "a": [-1, 0], "kneel": 1.0},
		{"b": [0, 0], "h": [0, 0], "a": [0, 0], "kneel": 0.5},
	],
}
const ITEMS := "res://assets/arsenal_v21/%s.png"


## The animation style of a design: "rifle" / "sword" when it holds one, else its class.
## v0.14.34 class fighting styles: Bastion punches up close (near) and fires back missiles
## at range; Lancer kneels to fire its rifle; Vanguard chains a blade or martial-art combo.
static func style_of(r: Dictionary, loadout: Dictionary = {}, near: bool = false) -> String:
	var role: String = str(r.get("role", ""))
	var w: String = str(loadout.get("rifle", ""))
	if role == "heavy":
		return "heavy_punch" if near else "missile"
	if w.begins_with("rifle_"):
		return "snipe" if role == "sniper" else "rifle"
	if w.begins_with("sword_"):
		return "blade" if role == "melee" else "sword"
	return role


static func clips_of(style: String) -> Dictionary:
	if style == "blade":
		return {"idle": IDLE, "attack": BLADE_COMBO}
	if style == "snipe":
		return {"idle": IDLE, "attack": SNIPE}
	if WEAPON_ATTACKS.has(style):
		return {"idle": IDLE, "attack": WEAPON_ATTACKS[style]}
	return {"idle": IDLE, "attack": ATTACKS.get(style, ATTACKS.melee)}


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


static func _item(id: String) -> Image:
	if id == "":
		return null
	var key: String = "item/" + id
	if not _images.has(key):
		var img: Image = null
		if ResourceLoader.exists(ITEMS % id):
			var t: Texture2D = load(ITEMS % id)
			img = t.get_image().duplicate()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
		_images[key] = img
	return _images[key]


static var _arsenal: Variant = null


## An item's art points (grip / fore / muzzle) from data/prototype_rules.json arsenal.items.
static func _item_info(id: String) -> Dictionary:
	if _arsenal == null:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype_rules.json"))
		_arsenal = (d as Dictionary).get("arsenal", {}).get("items", {}) if d is Dictionary else {}
	var it: Variant = (_arsenal as Dictionary).get(id, {})
	return it if it is Dictionary else {}


static func _pt(a: Variant, fallback: Vector2) -> Vector2:
	return Vector2(float(a[0]), float(a[1])) if a is Array and (a as Array).size() == 2 else fallback


## {"idle": [Texture2D...], "attack": [...], "feet": Vector2, "fist": Vector2, "fx": String,
## "style": String} for a saved rig at Mk 1-3 with its loadout (rifle / sword in hand,
## shield, backpack, shoulder), or {} when the class has no baked poses. Cached per design.
static func bake(r: Dictionary, mk: int, loadout: Dictionary = {}, near: bool = false) -> Dictionary:
	var role: String = str(r.get("role", ""))
	var m: Dictionary = manifest(role)
	if m.is_empty():
		return {}
	mk = clampi(mk, 1, 3)
	var style: String = style_of(r, loadout, near)
	var gun_style: bool = style in ["rifle", "snipe"]
	var weapon: String = str(loadout.get("rifle", "")) if style in ["rifle", "sword", "snipe", "blade"] else ""
	var shield: String = str(loadout.get("shield", "")) if not gun_style else ""
	var back: String = str(loadout.get("backpack", ""))
	var shoulder: String = str(loadout.get("shoulder", ""))
	var key: String = "%s|%s|%s|%s|%s|%s|%d|%s|%s|%s|%s|%s" % [role, r.head, r.chest, r.left_arm, r.right_arm, r.legs, mk, weapon, shield, back, shoulder, style]
	if _baked.has(key):
		return _baked[key]
	var frames: Dictionary = m.get("frames", {})
	var chest: Dictionary = frames.get("%s_%s_%d" % [role, _series(r.chest), mk], {})
	var legs: Dictionary = frames.get("%s_%s_%d" % [role, _series(r.legs), mk], {})
	if chest.is_empty() or legs.is_empty():
		return {}
	var rise: int = int(legs.rise)
	var arm_parts := func(slot: String) -> Dictionary:
		return frames.get("%s_%s_%d" % [role, _series(r[slot]), mk], {}).get("parts", {}).get(slot, {})
	var socket := func(slot: String) -> Vector2i:
		return FEET + Vector2i(int(chest.sockets[slot][0]), int(chest.sockets[slot][1]) - rise)
	var gun: Image = _item(weapon)
	# Two hands on the rifle: pick the lead (barrel) and grip (stock) poses whose fists sit
	# where the rifle's foregrip and grip are.
	var hold := {}
	var grip := Vector2.ZERO
	var muzzle := Vector2.ZERO
	if gun_style and gun != null:
		var gw: int = gun.get_width()
		var gh: int = gun.get_height()
		var info: Dictionary = _item_info(weapon)
		grip = _pt(info.get("grip", []), Vector2(int(0.25 * gw) + 4, int(0.75 * gh) - 1))
		var fore: Vector2 = _pt(info.get("fore", []), Vector2(int(0.62 * gw), int(0.6 * gh)))
		muzzle = _pt(info.get("muzzle", []), Vector2(gw - 1, int(0.3 * gh)))
		var want: Vector2 = fore - grip
		var best := INF
		var lp: Dictionary = arm_parts.call("left_arm")
		var rp: Dictionary = arm_parts.call("right_arm")
		# v0.14.37: arms solved offline onto one aim line (ikR = grip hand, ikL<d> = lead
		# hand d px farther along): the grip hand sits exactly on the pistol grip and the
		# lead hand picks the reach that lands on this rifle's foregrip.
		if rp.has("ikR") and rp.ikR.has("fist"):
			var gfi := Vector2(socket.call("right_arm")) + Vector2(rp.ikR.fist[0], rp.ikR.fist[1])
			var bl: String = ""
			var bs := INF
			for ln in lp:
				if not str(ln).begins_with("ikL"):
					continue
				var lfi := Vector2(socket.call("left_arm")) + Vector2(lp[ln].fist[0], lp[ln].fist[1])
				var sc: float = absf((lfi - gfi).x - want.x) + 2.0 * absf((lfi - gfi).y - want.y)
				if sc < bs:
					bs = sc
					bl = ln
			if bl != "":
				hold = {"left_arm": bl, "right_arm": "ikR", "grip_at": gfi}
				best = -1.0
		# v0.14.35: bent-elbow "aim" poses shoulder the rifle (level at chest height, the
		# stock back at the shoulder); the straight-arm holds are the fallback.
		var bent: bool = false
		for ln in lp:
			if str(ln).begins_with("aimL"):
				bent = true
		var lead_pre: String = "aimL" if bent else "hold"
		var grip_pre: String = "aimR" if bent else "grip"
		var chest_y: float = float(socket.call("right_arm").y) + 9.0
		for ln in (lp if hold.is_empty() else {}):
			if not str(ln).begins_with(lead_pre) or not lp[ln].has("fist"):
				continue
			for rn in rp:
				if not str(rn).begins_with(grip_pre) or not rp[rn].has("fist"):
					continue
				var lf := Vector2(socket.call("left_arm")) + Vector2(lp[ln].fist[0], lp[ln].fist[1])
				var gf := Vector2(socket.call("right_arm")) + Vector2(rp[rn].fist[0], rp[rn].fist[1])
				var d: Vector2 = lf - gf
				var score: float = absf(d.x - want.x) + 2.0 * absf(d.y - want.y)
				if bent:
					# Shouldered: the grip hand at chest height, the butt near the shoulder.
					var butt_x: float = gf.x - grip.x
					score = 1.5 * absf(d.x - want.x) + 4.0 * absf(d.y - want.y) + 0.6 * absf(gf.y - chest_y) + 1.2 * maxf(0.0, float(socket.call("right_arm").x) - 6.0 - butt_x)
				if score < best:
					best = score
					# Split any mismatch between the two hands so both close on the gun.
					hold = {"left_arm": ln, "right_arm": rn, "grip_at": (gf + (lf - fore + grip)) * 0.5 if bent else gf}
	var out: Dictionary = {}
	var clips: Dictionary = {}
	var fist := Vector2.ZERO
	var hits: Dictionary = {}
	var launch := Vector2.ZERO
	var legs_h: int = 0
	var lrest: Dictionary = arm_parts.call("legs").get("rest", {})
	if not lrest.is_empty() and _image(role, str(lrest.file)) != null:
		legs_h = _image(role, str(lrest.file)).get_height()
	var plays: Dictionary = clips_of(style)
	var tip: Array = plays.attack.get("tip", ["", ""])
	for clip in plays:
		var raw: Array[Image] = []
		for f0 in plays[clip].frames:
			var f: Dictionary = (f0 as Dictionary).duplicate()
			if not hold.is_empty():
				f["left_arm"] = hold.left_arm
				f["right_arm"] = hold.right_arm
			elif style in ["sword", "blade"] and not f.has("left_arm"):
				f["left_arm"] = "guard"
			# Kneel and hop: the whole upper body follows the legs.
			var drop: int = int(round(float(f.get("kneel", 0.0)) * 0.4 * legs_h))
			var lv := Vector2i(int(f.get("l", [0, 0])[0]), int(f.get("l", [0, 0])[1]))
			if drop != 0 or lv != Vector2i.ZERO:
				for k in ["b", "h", "a"]:
					var o: Array = f.get(k, [0, 0])
					f[k] = [int(o[0]) + lv.x, int(o[1]) + lv.y + drop]
			var fi_now: int = raw.size()
			var img := Image.create(CANVAS.x, CANVAS.y, false, Image.FORMAT_RGBA8)
			var a_off: Array = f.get("a", [0, 0])
			var av := Vector2i(int(a_off[0]), int(a_off[1]))
			var bv := Vector2i(int(f.get("b", [0, 0])[0]), int(f.get("b", [0, 0])[1]))
			# Backpack behind everything, centred on the torso.
			var bp: Image = _item(back)
			if bp != null:
				var mid: Vector2i = (socket.call("left_arm") + socket.call("right_arm")) / 2
				var bp_at: Vector2i = mid + bv - bp.get_size() / 2 + Vector2i(0, 4)
				img.blend_rect(bp, Rect2i(Vector2i.ZERO, bp.get_size()), bp_at)
				if clip == "attack" and launch == Vector2.ZERO:
					launch = Vector2(bp_at + Vector2i(bp.get_width() / 2, 1) - FEET)
			elif clip == "attack" and launch == Vector2.ZERO:
				launch = Vector2((socket.call("left_arm") + socket.call("right_arm")) / 2 + bv + Vector2i(-4, -6) - FEET)
			# Joint pads: a dark socket behind any arm that left its rest pose, so the
			# shoulder never opens a gap to the background.
			for arm in ["left_arm", "right_arm"]:
				if str(f.get(arm, "rest")) == "rest":
					continue
				_pad(img, socket.call(arm) + av, 5 if role == "heavy" else 3)
			var lead_fist := Vector2i(-999, -999)
			var lead_img: Image = null
			var lead_at := Vector2i.ZERO
			for slot in ORDER:
				var pose: String = str(f.get(slot, "rest"))
				var parts: Dictionary = arm_parts.call(slot)
				var p: Dictionary = parts.get(pose, parts.get("rest", {}))
				if p.is_empty():
					continue
				var src: Image = _image(role, str(p.file))
				if src == null:
					continue
				var d: Array = [0, 0]
				match slot:
					"legs":
						d = [lv.x, lv.y + drop]
						if drop > 0:
							src = _squash(role, str(p.file), drop)
					"chest": d = f.get("b", [0, 0])
					"head": d = f.get("h", [0, 0])
					"left_arm", "right_arm": d = a_off
				var at: Vector2i = socket.call(slot) + Vector2i(int(p.origin[0]), int(p.origin[1])) + Vector2i(int(d[0]), int(d[1]))
				var extra: String = {"left_arm": "la", "right_arm": "ra"}.get(slot, "")
				if extra != "" and f.has(extra):
					at += Vector2i(int(f[extra][0]), int(f[extra][1]))
				if slot == "right_arm" and gun != null and gun_style:
					# The rifle sits in front of the body, behind the grip arm.
					var g_at: Vector2i = Vector2i((hold.grip_at as Vector2).round()) + av - Vector2i(grip)
					# The butt never pokes far out behind the back: slide a long rifle forward
					# so its stock ends just behind the near shoulder.
					var min_x: int = socket.call("right_arm").x + av.x - 10
					if g_at.x < min_x:
						g_at.x = min_x
					img.blend_rect(gun, Rect2i(Vector2i.ZERO, gun.get_size()), g_at)
					if clip == "attack" and fist == Vector2.ZERO:
						fist = Vector2(g_at + Vector2i(muzzle) - FEET)
				if slot == "right_arm" and shoulder != "":
					var sh: Image = _item(shoulder)
					if sh != null:
						var s_at: Vector2i = socket.call("left_arm") + bv - Vector2i(sh.get_width() / 2 - 2, sh.get_height() - 3)
						img.blend_rect(sh, Rect2i(Vector2i.ZERO, sh.get_size()), s_at)
				img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)
				if slot == "left_arm" and p.has("fist"):
					lead_fist = socket.call("left_arm") + Vector2i(int(p.fist[0]), int(p.fist[1])) + Vector2i(int(d[0]), int(d[1]))
					lead_img = src
					lead_at = at
				if slot == "left_arm" and gun != null and style in ["sword", "blade"]:
					var blade: Image = gun
					var hilt := Vector2i(int(0.12 * gun.get_width()), gun.get_height() / 2)
					if str(f.get("blade", "")) == "up":
						blade = gun.duplicate()
						blade.rotate_90(COUNTERCLOCKWISE)
						hilt = Vector2i(gun.get_height() / 2, gun.get_width() - 1 - int(0.12 * gun.get_width()))
					var b_at: Vector2i = lead_fist - hilt
					img.blend_rect(blade, Rect2i(Vector2i.ZERO, blade.get_size()), b_at)
					_wrap(img, lead_img, lead_at, lead_fist)
					if clip == "attack" and f.has("hit") and str(f.hit) != "bash":
						var btip: Vector2i = b_at + (Vector2i(blade.get_width() / 2, 0) if str(f.get("blade", "")) == "up" else Vector2i(blade.get_width() - 1, blade.get_height() / 2))
						hits[fi_now] = {"kind": str(f.hit), "at": btip, "c": socket.call("left_arm") + av, "arc": str(f.get("arc", "down"))}
					if clip == "attack" and f.get("left_arm", "") == "cut" and fist == Vector2.ZERO:
						fist = Vector2(b_at + Vector2i(blade.get_width() - 1, blade.get_height() / 2) - FEET)
				if slot == "right_arm":
					if gun_style and lead_img != null:
						# The lead fist closes over the barrel.
						_wrap(img, lead_img, lead_at, lead_fist)
					var shd: Image = _item(shield)
					if shd != null and p.has("fist"):
						var rf: Vector2i = socket.call("right_arm") + Vector2i(int(p.fist[0]), int(p.fist[1])) + av
						img.blend_rect(shd, Rect2i(Vector2i.ZERO, shd.get_size()), rf - shd.get_size() / 2 + Vector2i(-2, -2))
					if clip == "attack" and str(f.get("hit", "")) == "bash" and p.has("fist"):
						var bf: Vector2i = socket.call("right_arm") + Vector2i(int(p.fist[0]), int(p.fist[1])) + av
						if f.has("ra"):
							bf += Vector2i(int(f.ra[0]), int(f.ra[1]))
						var sw: int = shd.get_width() / 2 if shd != null else 0
						hits[fi_now] = {"kind": "bash", "at": bf + Vector2i(sw, 0), "c": bf, "arc": ""}
				if clip == "attack" and slot == tip[0] and pose == tip[1] and fist == Vector2.ZERO:
					fist = Vector2(_tip(src, pose == "slam") + at - FEET)
				if clip == "attack" and slot == "left_arm" and f.has("hit") and not hits.has(fi_now) and str(f.hit) != "bash" and gun == null:
					hits[fi_now] = {"kind": str(f.hit), "at": _tip(src) + at, "c": socket.call("left_arm") + av, "arc": ""}
			if clip == "attack" and bool(f.get("spin", false)):
				img.flip_x()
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
	var rel: Dictionary = {}
	for i in hits:
		var hh: Dictionary = hits[i]
		rel[i] = {"kind": hh.kind, "at": Vector2(hh.at - FEET), "c": Vector2(hh.c - FEET), "arc": hh.arc}
	out["hits"] = rel
	out["launch"] = launch
	if fist == Vector2.ZERO and not rel.is_empty():
		fist = (rel[rel.keys().min()] as Dictionary).at
	out["fist"] = fist
	out["fx"] = str(plays.attack.fx)
	out["style"] = style
	out["plasma"] = weapon.contains("plasma")
	out["heavy_gun"] = weapon in ["rifle_rocket", "rifle_antimat", "rifle_gatling", "rifle_longshot"]
	_baked[key] = out
	return out


## Redraws the fist of an arm pose (a 7x7 patch round its fist) over a held item, so the
## hand wraps the grip instead of the item floating over it.
static func _wrap(img: Image, arm: Image, at: Vector2i, fist_px: Vector2i) -> void:
	if arm == null or fist_px.x < -900:
		return
	var local: Vector2i = fist_px - at
	var r := Rect2i(local - Vector2i(3, 3), Vector2i(7, 7)).intersection(Rect2i(Vector2i.ZERO, arm.get_size()))
	if r.has_area():
		img.blend_rect(arm, r, at + r.position)


## The leg art with `k` rows taken out between hip and shin, spread evenly, so the mech
## sinks into a kneel without any row being stretched or blurred.
static func _squash(role: String, file: String, k: int) -> Image:
	var key: String = "sq/%s/%s/%d" % [role, file, k]
	if _images.has(key):
		return _images[key]
	var src: Image = _image(role, file)
	var h: int = src.get_height()
	var a: int = int(h * 0.3)
	var band: int = maxi(1, int(h * 0.75) - a)
	k = mini(k, band - 1)
	var drop_rows: Dictionary = {}
	for i in k:
		drop_rows[a + int((i + 0.5) * band / float(k))] = true
	var out := Image.create(src.get_width(), h - k, false, Image.FORMAT_RGBA8)
	var y2: int = 0
	for y in h:
		if drop_rows.has(y):
			continue
		out.blit_rect(src, Rect2i(0, y, src.get_width(), 1), Vector2i(0, y2))
		y2 += 1
	_images[key] = out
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
		flip: float, mod: Color, clock: float, t_attack: float = -1.0, loadout: Dictionary = {}, near: bool = false) -> bool:
	var b: Dictionary = bake(r, mk, loadout, near)
	if b.is_empty():
		return false
	var role: String = str(b.get("style", r.get("role", "")))
	var clip: String = "attack" if t_attack >= 0.0 else "idle"
	var fi: int = frame_at(clip, t_attack if t_attack >= 0.0 else clock, role)
	var tex: Texture2D = Swap.swap(b[clip][fi], paint)
	var tint: Color = MechDraw.tint(paint, "body", mod)
	var origin: Vector2 = feet.round()
	var fx: String = str(b.get("fx", "punch"))
	var hit: float = t_attack - impact_time(role) if t_attack >= 0.0 else -1.0
	# A slam shakes harder (2 px, up and down); a shot only kicks.
	var shake: float = (1.0 if b.get("heavy_gun", false) else 0.0) if fx == "gun" else (0.0 if fx == "shot" else (2.0 if fx == "slam" else 1.0))
	# Combos: every hit frame shakes and flashes, not only the first.
	var combo_hit: Dictionary = {}
	var combo_t: float = -1.0
	if fx == "combo" and t_attack >= 0.0 and (b.get("hits", {}) as Dictionary).has(fi):
		combo_hit = b.hits[fi]
		combo_t = t_attack - _frame_start(clip, fi, role)
		hit = combo_t
	elif fx == "combo":
		hit = -1.0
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
	elif fx in ["punch", "combo"] and t_attack >= 0.0 and fi >= 1:
		_dust(ci, origin, zoom, flip, t_attack - float(clips_of(role).attack.ms[0]) / 1000.0)
	ci.draw_set_transform(origin, 0.0, Vector2(flip * zoom, zoom))
	ci.draw_texture(tex, -b.feet, tint)
	var atk: Dictionary = clips_of(role).attack
	if fx == "missile" and t_attack >= 0.0:
		_missiles(ci, b.get("launch", Vector2(-6, -60)), t_attack - impact_time(role))
	if not combo_hit.is_empty():
		if combo_t < 0.14:
			match str(combo_hit.kind):
				"slash": _slash(ci, combo_hit.c, combo_hit.at, combo_t, str(combo_hit.arc) == "up")
				"bash": _flash(ci, combo_hit.at, combo_t, Color("fff6c8"), Color("ff8a1c"))
				_: _flash(ci, combo_hit.at + Vector2(2, 0), combo_t)
	# The flash belongs to the impact frame only: once the arm moves on, it is gone.
	elif fx != "combo" and fx != "missile" and hit >= 0.0 and hit < float(atk.ms[int(atk.impact)]) / 1000.0:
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
			"gun":
				# Muzzle flash and a tracer from the barrel (plasma burns cyan).
				var hot: Color = Color("e8ffff") if b.get("plasma", false) else Color("fff6c8")
				var rim: Color = Color("38d8ff") if b.get("plasma", false) else Color("ff9a2c")
				var stepg: int = mini(3, int(hit / 0.05))
				var rung: float = [22.0, 40.0, 18.0, 0.0][stepg] * (1.6 if b.get("heavy_gun", false) else 1.0)
				if rung > 0.0:
					ci.draw_rect(Rect2((b.fist + Vector2(4, 0)).round(), Vector2(rung, 1)), rim)
				_flash(ci, b.fist + Vector2(2, 0), hit, hot, rim)
			_: _flash(ci, b.fist + Vector2(3, 0), hit)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


static func _frame_start(clip: String, fi: int, role: String) -> float:
	var ms: Array = clips_of(role).get(clip, IDLE).ms
	var t: int = 0
	for i in mini(fi, ms.size()):
		t += int(ms[i])
	return float(t) / 1000.0


## A blade trail: a bright crescent swept behind the blade tip round the shoulder, gone in
## 0.14 s. Whole mech pixels only.
static func _slash(ci: CanvasItem, c: Vector2, tip: Vector2, t: float, up: bool) -> void:
	var v: Vector2 = tip - c
	var rad: float = maxf(8.0, v.length())
	var a1: float = v.angle()
	var sweep: float = deg_to_rad(120.0) * (1.0 if up else -1.0)
	var fade: float = 1.0 - clampf(t / 0.14, 0.0, 1.0)
	var steps: int = int(absf(sweep) * rad / 1.5)
	for i in steps:
		var u: float = float(i) / float(maxi(1, steps - 1))   # 0 at the tip, 1 at the tail
		var ang: float = a1 + sweep * u
		var thick: int = maxi(1, int(round(4.0 * (1.0 - u) * fade + 0.5)))
		var p: Vector2 = (c + Vector2(cos(ang), sin(ang)) * rad).round()
		var col: Color = Color("ffffff") if u < 0.35 else Color("9ef6ff")
		col.a = (1.0 - u * 0.7) * fade
		var inward: Vector2 = -Vector2(cos(ang), sin(ang))
		for k in thick:
			ci.draw_rect(Rect2((p + inward * k).round(), Vector2.ONE), col if k < thick - 1 else Color(Color("38d8ff"), col.a))


## Bastion's missile volley: four missiles leave the back launcher one after another, climb,
## then arc forward over the target with a smoke trail. t = seconds since the launch.
static func _missiles(ci: CanvasItem, launch: Vector2, t: float) -> void:
	if t < 0.0:
		return
	for i in 4:
		var s: float = t - 0.08 * i
		if s < 0.0 or s > 0.62:
			continue
		for k in range(4, -1, -1):
			var sk: float = s - 0.035 * k
			if sk < 0.0:
				continue
			var p: Vector2 = _missile_at(launch, i, sk).round()
			if k == 0:
				var q: Vector2 = _missile_at(launch, i, maxf(0.0, s - 0.02)).round()
				var dir: Vector2 = (p - q).normalized() if p != q else Vector2(0, -1)
				var back: Vector2 = (p - dir * 3.0).round()
				ci.draw_rect(Rect2(back - Vector2(1, 1), Vector2(3, 3)), Color("ff8a1c"))
				ci.draw_rect(Rect2(back, Vector2(1, 1)), Color("fff6c8"))
				ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color("3a3d4a"))
				ci.draw_rect(Rect2((p + dir * 2.0).round(), Vector2(2, 2)), Color("d8323c"))
			else:
				var g: float = 0.75 - 0.13 * k
				var w: float = 3.0 if k < 3 else 4.0
				ci.draw_rect(Rect2(p - Vector2(w * 0.5, w * 0.5).round(), Vector2(w, w)), Color(0.72, 0.7, 0.68, g))
	if t < 0.1:
		_flash(ci, launch + Vector2(0, -2), t, Color("fff6c8"), Color("ff8a1c"))


static func _missile_at(launch: Vector2, i: int, s: float) -> Vector2:
	var off := Vector2(float(i % 2) * 3.0 - 1.0, 0.0)
	if s < 0.12:
		return launch + off + Vector2(-2.0 * s / 0.12, -18.0 * s / 0.12)
	var u: float = s - 0.12
	return launch + off + Vector2(-2.0 + 210.0 * u, -18.0 - 34.0 * u + 160.0 * u * u)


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

extends RefCounted
## Draws an empty-hand mech with its arsenal and paint (v0.12 battlefield, v0.13 Hangar preview).
## Everything is in the mech's 64x64 cell: feet anchor (32, 61). Draw order: backpack, mech,
## shoulder, shield, rifle. Paint multiplies a colour into one piece ("body" is the mech itself).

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
static func draw(ci: CanvasItem, rules: RefCounted, frame: String, mk: int, loadout: Dictionary, paint: Dictionary, feet: Vector2, scale: float, flip: float, mod: Color = Color.WHITE) -> bool:
	var ars: Dictionary = rules.get_value(["arsenal"], {})
	var body: Texture2D = tex(str(ars.get("empty_path", "")) % [frame, clampi(mk, 1, 3)])
	var mounts: Dictionary = ars.get("mounts", {}).get(frame, {})
	if body == null or mounts.is_empty():
		return false
	ci.draw_set_transform(feet.round(), 0.0, Vector2(flip * scale, scale))
	var origin := Vector2(-32, -61)
	for slot in ["backpack", "body", "shoulder", "shield", "rifle"]:
		if slot == "body":
			ci.draw_texture(body, origin, tint(paint, "body", mod))
			continue
		var item: String = str(loadout.get(slot, ""))
		if item == "":
			continue
		var it: Texture2D = tex(str(rules.arsenal_item(item).get("asset", "")))
		if it == null or not mounts.has(slot):
			continue
		var anc: Array = ars.get("anchors", {}).get(slot, [0.5, 0.5])
		var m: Array = mounts[slot]
		var pos := Vector2(float(m[0]) - floorf(it.get_width() * float(anc[0])), float(m[1]) - floorf(it.get_height() * float(anc[1])))
		ci.draw_texture(it, origin + pos, tint(paint, slot, mod))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

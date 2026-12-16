extends RefCounted
## Drawn idle + attack flipbooks for Kaiju and monsters (v0.14.30), baked offline by
## tools/bake_beast_anims.py: whole rows of pixels move (breath, lunge), nothing rotates or
## is filtered. Keyed by the still sprite's path; returns {} for sprites without one.
const MANIFEST := "res://assets/units/beast_anim/manifest.json"
static var _data: Variant = null


static func anims(path: String) -> Dictionary:
	if _data == null:
		_data = {}
		if FileAccess.file_exists(MANIFEST):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
			if d is Dictionary:
				_data = d
	var a: Variant = (_data as Dictionary).get(path, {})
	return a if a is Dictionary else {}

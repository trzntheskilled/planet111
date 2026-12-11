extends RefCounted
## Small JSON save/load helper for player-made content (pilot rosters, custom maps).
## Files live under user:// (Godot's per-user save folder), never inside the game files.
## Writes go to a temporary file first and are renamed into place, so a crash can't leave half a file.

## Tests point this somewhere else so they never touch the player's real saves.
static var root: String = "user://"


static func path(rel: String) -> String:
	return root.path_join(rel)


static func save_json(rel: String, data: Dictionary) -> bool:
	var full: String = path(rel)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var tmp: String = full + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write " + tmp)
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	# Check the temp file reads back as valid JSON before replacing the old save.
	var back: Variant = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if typeof(back) != TYPE_DICTIONARY:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(full):
		DirAccess.remove_absolute(full)
	return DirAccess.rename_absolute(tmp, full) == OK


static func load_json(rel: String) -> Dictionary:
	var full: String = path(rel)
	if not FileAccess.file_exists(full):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(full))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


static func remove(rel: String) -> void:
	var full: String = path(rel)
	if FileAccess.file_exists(full):
		DirAccess.remove_absolute(full)


static func list(rel_dir: String, ext: String = ".json") -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(path(rel_dir))
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(ext):
			out.append(f)
	out.sort()
	return out

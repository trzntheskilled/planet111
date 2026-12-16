extends RefCounted
## Faction art is frozen into each new scenario so older saves retain their original roster.
const FACTIONS := ["fire", "water", "earth", "wind", "void", "energy"]
const ELEMENTS := ["fire", "water", "earth", "wind", "energy", "void"]
const NAMES := {
	"fire": ["Emberkin", "Steamgill", "Basaltback", "Ashbellow", "Flashmane", "Cinderveil"],
	"water": ["Ventclaw", "Crestcoil", "Reefback", "Sailfin", "Voltbell", "Dusklure"],
	"earth": ["Cinderboar", "Springtoad", "Mesahorn", "Cragwing", "Sunstone", "Riftback"],
	"wind": ["Blazekite", "Mistglider", "Cairncrest", "Galestrike", "Sparkhare", "Duskwing"],
	"void": ["Coalhound", "Gloomtide", "Shardsting", "Palerook", "Eclipse", "Hollowstride"],
	"energy": ["Suncrest","Arcfin","Prismhorn","Lightwing","Solstice","Eclipsilk"]
}
const LINES := {"fire":"ashwing", "earth":"stonewing", "water":"tidewing", "wind":"galewing", "void":"tentacle", "energy":"solar_lion"}
const LEADS := {"fire":3, "earth":1, "water":5, "wind":2, "void":4, "energy":6}
const DIR := "assets/units/broods/"
const FILE := "chamber/brood_colors.json"
static var textures: Dictionary = {}


static func asset(faction: String, i: int) -> String:
	return DIR + "%s_%d.png" % [faction, i]


static func apply(rules: RefCounted, faction: String, colors: Dictionary) -> void:
	if not faction in FACTIONS:
		return
	var stats: Dictionary = rules.scenario.get("support_stats", {})
	var lists := {}
	for element in ["earth", "fire", "wind", "water"]:
		var entries: Array = rules.catalog_for(element, "kaiju").duplicate(true)
		var index := ELEMENTS.find(element)
		# The two additional hybrids share a basic node profile until those nodes are enabled.
		if element in ["earth", "fire"] and not entries.is_empty():
			var extra: Dictionary = entries[0].duplicate(true)
			var alias := "kaiju_energy_1" if element == "fire" else "kaiju_void_1"
			stats[alias] = stats[extra["id"]].duplicate(true)
			extra["id"] = alias
			entries.append(extra)
		for entry in entries:
			var id: String = entry["id"]
			if not stats.has(id):
				continue
			var i: int = 4 if id == "kaiju_energy_1" else (5 if id == "kaiju_void_1" else index)
			var classic := faction == "fire" and id == "kaiju_fire_2"
			if classic:
				i = 3
			var path := asset(faction, i)
			var st: Dictionary = stats[id]
			entry["name"] = NAMES[faction][i] + (" II" if id.ends_with("_2") and not classic else "")
			st["name"] = entry["name"]
			st["asset"] = path
			st.erase("fallback_asset")
			if not (faction == "fire" and id in ["kaiju_fire_1", "kaiju_fire_2"] and not colors.has(path)):
				st["sprite"] = {"cell":96, "feet":[48,93], "scale":1}
		lists[element] = entries
	rules.scenario["brood_catalog"] = lists
	rules.scenario["brood_faction"] = faction
	rules.scenario["brood_colors"] = colors.duplicate(true)


## source: the brood asset whose colour applies when path is another sheet of it
## (v0.14.30 animation strips live in assets/units/beast_anim/).
static func texture(path: String, colors: Dictionary, cache: bool = true, source: String = "") -> Texture2D:
	var original := load("res://" + path) as Texture2D
	if source == "":
		source = path
	if not colors.has(source) or not source.begins_with(DIR):
		return original
	var key: String = path + str(colors[source])
	if cache and textures.has(key):
		return textures[key]
	var target := Color.from_string(str(colors[source]), Color.WHITE)
	var img := original.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var px := img.get_pixel(x,y)
			if px.a < 0.05 or px.v < 0.14 or px.s < 0.17:
				continue
			var bright := px.v * (0.25 + 0.75 * target.v)
			var tint := Color.from_hsv(target.h, target.s * (0.35 + 0.65 * px.s), bright, px.a)
			img.set_pixel(x, y, px.lerp(tint, 0.94))
	var result := ImageTexture.create_from_image(img)
	if cache:
		if textures.size() > 96:
			textures.clear()
		textures[key] = result
	return result

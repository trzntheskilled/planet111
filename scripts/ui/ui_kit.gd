extends RefCounted
## Approved UI Component Kit v1 (ChatGPT design, approved by Andre 2026-12-11).
## Pieces are cut from docs/art_reference/ui_component_kit_v1.png by tools/cut_ui_kit.py
## into assets/ui/kit_v1/. Text, numbers and HP are always drawn live on top; no baked values.

const DIR: String = "res://assets/ui/kit_v1/"

## Nine-slice margins (left, top, right, bottom) for each frame piece.
const MARGINS: Dictionary = {
	"topbar": [116, 20, 84, 22],
	"plate_cyan": [16, 14, 16, 14],
	"plate_gear": [46, 14, 18, 14],
	"plate_biomass": [48, 14, 22, 14],
	"btn_gold": [24, 14, 24, 14],
	"btn_gold_hover": [26, 16, 26, 16],
	"panel_gold": [26, 26, 26, 22],
	"row": [30, 24, 30, 18],
	"row_selected": [32, 26, 32, 20],
	"minimap_frame": [16, 40, 40, 18],
	"banner_kaiju": [30, 16, 22, 16],
	"banner_tera": [34, 14, 22, 14],
	"bar_biomass": [42, 12, 30, 12],
	"bar_city": [42, 12, 30, 12],
	"btn_confirm": [20, 14, 20, 14],
	"btn_cancel": [20, 14, 20, 14],
}

## Extra content padding (left, top, right, bottom) added on top of the frame margins' inner edge.
const CONTENT: Dictionary = {
	"topbar": [116, 6, 14, 6],
	"plate_cyan": [12, 4, 12, 4],
	"plate_gear": [44, 4, 14, 4],
	"plate_biomass": [46, 4, 16, 4],
	"btn_gold": [16, 4, 16, 4],
	"btn_gold_hover": [16, 4, 16, 4],
	"panel_gold": [16, 14, 16, 12],
	"row": [14, 14, 14, 8],
	"row_selected": [14, 14, 14, 8],
	"minimap_frame": [10, 10, 10, 10],
	"banner_kaiju": [34, 4, 16, 4],
	"banner_tera": [34, 4, 16, 4],
	"bar_biomass": [40, 2, 26, 2],
	"bar_city": [40, 2, 26, 2],
	"btn_confirm": [0, 0, 0, 0],
	"btn_cancel": [0, 0, 0, 0],
}

static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".png")
	return _cache[name]


## A stretchable frame. Corners keep their pixels, edges and middle stretch.
static func box(name: String) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(name)
	var m: Array = MARGINS.get(name, [12, 12, 12, 12])
	sb.texture_margin_left = m[0]
	sb.texture_margin_top = m[1]
	sb.texture_margin_right = m[2]
	sb.texture_margin_bottom = m[3]
	var c: Array = CONTENT.get(name, [8, 6, 8, 6])
	sb.content_margin_left = c[0]
	sb.content_margin_top = c[1]
	sb.content_margin_right = c[2]
	sb.content_margin_bottom = c[3]
	return sb


## Action icon tile for an action bar button: state is "normal", "hover" or "disabled".
static func icon(action: String, state: String) -> Texture2D:
	return tex("icon_%s_%s" % [action, state])

extends Control
## TERA TEK Hangar (v0.13.0): pick a pilot, choose their mech line (within the chassis' weight
## class), swap the arsenal (backpack, shoulder, shield, rifle), paint each piece, and keep named
## loadouts to put on any pilot. Changes are written into the pilot roster
## (user://pilots/tera_roster.json), so every new battle uses them. Named loadouts live in
## user://hangar/loadouts.json. Item stats and unlocks are PROVISIONAL data in prototype_rules.json.

signal closed

const Rig = preload("res://scripts/ui/mech_rig.gd")
const Rules = preload("res://scripts/core/rules.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const MechDraw = preload("res://scripts/ui/mech_draw.gd")
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")
const S = preload("res://scripts/front_end/fe_style.gd")

const LOADOUTS_FILE: String = "hangar/loadouts.json"
const UNIT_SCHEMES_FILE: String = "hangar/unit_schemes.json"
const SCHEME_NAMES: Dictionary = {"primary": "ARMOUR", "accent": "STRIPES", "lights": "LIGHTS"}
const SLOT_NAMES: Dictionary = {"rifle": "WEAPON (rifle = both hands, or sword)", "shield": "SHIELD (only with a sword or empty hand)", "backpack": "BACKPACK", "shoulder": "SHOULDER MOUNT"}
const PIECE_NAMES: Dictionary = {"body": "Mech", "backpack": "Backpack", "shoulder": "Shoulder", "shield": "Shield", "rifle": "Rifle"}


## Big mech preview: the empty-hand mech with its items at a whole-number zoom.
class MechPreview extends Control:
	const MechPose = preload("res://scripts/ui/mech_pose.gd")
	var rules: RefCounted = null
	var frame: String = "biomech"
	var mk: int = 1
	var loadout: Dictionary = {}
	var paint: Dictionary = {}
	var moving := false
	var phase := 0.0
	func _process(delta:float) -> void:
		if not rig.is_empty() and unit_path=="" and is_visible_in_tree():
			if moving:
				phase+=delta*2.0
			if moving or MechPose.has_poses(str(rig.get("role",""))):
				queue_redraw()

	var rig: Dictionary = {}
	var zoom: float = 5.0
	## Unit colours mode: a support / droid sprite (64 cell, feet 32,61) with a scheme.
	var unit_path: String = ""
	var scheme: Dictionary = {}

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#10121a"))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#3a3d4a"), false, 2.0)
		if rules == null:
			return
		var feet := Vector2(round(size.x * 0.5), round(size.y - 24.0))
		draw_line(feet + Vector2(-150, 1), feet + Vector2(150, 1), Color(0.37, 0.88, 1.0, 0.3), 2.0)
		if unit_path != "":
			var t: Texture2D = PaintSwap.swap(MechDraw.tex(unit_path), scheme)
			if t != null:
				var z: float = 4.0 if t.get_width() <= 64 else 1.0
				var anchor := Vector2(32, 61) if t.get_width() <= 64 else Vector2(t.get_width() * 0.5, t.get_height() * 0.95)
				draw_set_transform(feet, 0.0, Vector2(z, z))
				draw_texture(t, -anchor)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		if not rig.is_empty():
			# v0.14.28: pose-baked classes play their drawn idle; "Test attack" loops the swing.
			var clock: float = Time.get_ticks_msec() / 1000.0
			var ta: float = -1.0
			var near := false
			if moving:
				ta = fmod(phase * 0.5, 1.6)
				# Bastion alternates its two attacks: missiles, then fists.
				near = str(rig.get("role", "")) == "heavy" and int(phase * 0.5 / 1.6) % 2 == 1
				if ta > MechPose.clip_time("attack", MechPose.style_of(rig, loadout, near)):
					ta = -1.0
			if MechPose.draw(self, rig, mk, paint, feet, 2.0, 1.0, Color.WHITE, clock, ta, loadout, near):
				return
			var angle:float=0.15*(1.0+sin(phase)) if moving else 0.0
			Rig.new().render(self,rig,mk,paint,feet,minf(zoom,(size.y-31.0)/61.0),1.0,Color.WHITE,{"left_arm":-angle,"right_arm":angle})
			return
		MechDraw.draw(self, rules, frame, mk, loadout, paint, feet, zoom, 1.0)


var rules: Rules
var roster: Dictionary = {}
var saved_loadouts: Array = []
var sel: int = 0
var paint_piece: String = "body"
var preview_mk: int = 1
var dirty: bool = false
## "pilots" (pilot mechs) or "units" (army colour schemes for TERA support units and droids).
var mode: String = "pilots"
var unit_schemes: Dictionary = {}
var sel_unit: String = ""
var scheme_part: String = "primary"
var mkr: HBoxContainer
var arsenal_head: Control
var loadout_head: Control
var keep_row: HBoxContainer
var list_head: Label
var mode_row: HBoxContainer

var pilot_list: VBoxContainer
var preview: MechPreview
var title_label: Label
var line_row: HBoxContainer
var mk_label: Label
var stats_label: RichTextLabel
var slots_box: VBoxContainer
var paint_box: VBoxContainer
var loadouts_box: VBoxContainer
var name_edit: LineEdit
var status_label: Label
var save_btn: Button
## Buttons by key for tests: "item:rifle:rifle_plasma", "none:shield", "line:angular",
## "piece:rifle", "swatch:3", "paint_reset", "keep", "apply:0", "delete:0", "pilot:1", "save", "back".
var buttons: Dictionary = {}


func _ready() -> void:
	if pilot_list == null:
		_build()


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = S.BG
	add_child(S.full_rect(bg))
	var root_v := VBoxContainer.new()
	S.full_rect(root_v)
	root_v.offset_left = 16
	root_v.offset_top = 10
	root_v.offset_right = -16
	root_v.offset_bottom = -10
	root_v.add_theme_constant_override("separation", 8)
	add_child(root_v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root_v.add_child(top)
	title_label = S.heading("TERA TEK HANGAR", 28)
	top.add_child(title_label)
	var sub := S.label("Arsenal, paint and saved loadouts. Item stats are provisional.", 13, S.TEXT_DIM)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sub)
	mode_row = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	top.add_child(mode_row)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	root_v.add_child(cols)

	# Left: pilots
	var lp := S.gold_panel()
	lp.custom_minimum_size = Vector2(210, 0)
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	lp.add_child(lv)
	list_head = S.heading("PILOTS", 17)
	lv.add_child(list_head)
	pilot_list = VBoxContainer.new()
	pilot_list.add_theme_constant_override("separation", 4)
	lv.add_child(pilot_list)

	# Middle: preview, mech line, Mk finish, stats
	var mp := S.gold_panel()
	mp.custom_minimum_size = Vector2(380, 0)
	cols.add_child(mp)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	mp.add_child(mv)
	preview = MechPreview.new()
	preview.custom_minimum_size = Vector2(360, 340)
	mv.add_child(preview)
	line_row = HBoxContainer.new()
	line_row.add_theme_constant_override("separation", 6)
	mv.add_child(line_row)
	mkr = HBoxContainer.new()
	mkr.add_theme_constant_override("separation", 6)
	var mkp := S.plate_button("<", 40, 34)
	mkp.pressed.connect(func() -> void: _step_mk(-1))
	mkr.add_child(mkp)
	mk_label = S.label("", 14, S.TEXT)
	mk_label.custom_minimum_size = Vector2(250, 0)
	mk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mkr.add_child(mk_label)
	var mkn := S.plate_button(">", 40, 34)
	mkn.pressed.connect(func() -> void: _step_mk(1))
	mkr.add_child(mkn)
	mv.add_child(mkr)
	stats_label = RichTextLabel.new()
	stats_label.bbcode_enabled = true
	stats_label.fit_content = true
	stats_label.scroll_active = false
	stats_label.custom_minimum_size = Vector2(360, 0)
	mv.add_child(stats_label)

	# Right: arsenal, paint, saved loadouts
	var rp := S.gold_panel()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rp)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(rs)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rs.add_child(rv)
	arsenal_head = S.heading("ARSENAL", 17)
	rv.add_child(arsenal_head)
	slots_box = VBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 3)
	rv.add_child(slots_box)
	rv.add_child(S.heading("PAINT", 17))
	paint_box = VBoxContainer.new()
	paint_box.add_theme_constant_override("separation", 4)
	rv.add_child(paint_box)
	loadout_head = S.heading("SAVED LOADOUTS", 17)
	rv.add_child(loadout_head)
	var kr := HBoxContainer.new()
	keep_row = kr
	kr.add_theme_constant_override("separation", 6)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Loadout name"
	name_edit.max_length = 20
	name_edit.custom_minimum_size = Vector2(200, 36)
	kr.add_child(name_edit)
	var keep := S.plate_button("Keep this loadout", 170, 36)
	keep.add_theme_font_size_override("font_size", 14)
	keep.pressed.connect(_keep_loadout)
	kr.add_child(keep)
	buttons["keep"] = keep
	rv.add_child(kr)
	loadouts_box = VBoxContainer.new()
	loadouts_box.add_theme_constant_override("separation", 3)
	rv.add_child(loadouts_box)

	# Bottom bar
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 10)
	root_v.add_child(bot)
	status_label = S.label("", 14, S.TEXT_DIM)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bot.add_child(status_label)
	var back := S.plate_button("Back", 140, 46)
	back.pressed.connect(func() -> void:
		visible = false
		closed.emit())
	bot.add_child(back)
	buttons["back"] = back
	save_btn = S.gold_button("SAVE HANGAR", 220, 46)
	save_btn.pressed.connect(save_hangar)
	bot.add_child(save_btn)
	buttons["save"] = save_btn


func open() -> void:
	if pilot_list == null:
		_build()
	rules = Rules.load_default()
	var saved: Dictionary = PilotRoster.load_saved()
	roster = saved.duplicate(true) if not saved.is_empty() else PilotRoster.default_roster(rules)
	saved_loadouts = Storage.load_json(LOADOUTS_FILE).get("loadouts", [])
	unit_schemes = load_unit_schemes()
	mode = "pilots"
	var ids: Array = unit_ids()
	sel_unit = str(ids[0]) if not ids.is_empty() else ""
	sel = 0
	paint_piece = "body"
	preview_mk = 1
	dirty = false
	status_label.text = "Pick a pilot, then change their mech. SAVE HANGAR keeps it for every new battle."
	visible = true
	refresh()


func _pilot() -> Dictionary:
	var ps: Array = roster.get("pilots", [])
	return ps[clampi(sel, 0, ps.size() - 1)] if not ps.is_empty() else {}


## The pilot's mech line, loadout and paint, filled in from the defaults when never set.
func frame_of(p: Dictionary) -> String:
	var lines: Array = rules.frames_for_chassis(str(p.get("chassis", "medium")))
	var f: String = str(p.get("frame", ""))
	return f if f in lines else str(lines[0])


func loadout_of(p: Dictionary) -> Dictionary:
	var lo: Variant = p.get("loadout", null)
	var out: Dictionary = rules.fit_hands((lo as Dictionary).duplicate()) if lo is Dictionary else rules.default_loadout(frame_of(p))
	return rules.fit_class(out, class_of(p))


## The pilot's class (melee / assault / heavy / sniper); weapons are locked to it (v0.14.33).
func class_of(p: Dictionary) -> String:
	return Rig.Kit.role(p.get("look", {}))


func paint_of(p: Dictionary) -> Dictionary:
	var pt: Variant = p.get("paint", null)
	return (pt as Dictionary) if pt is Dictionary else {}


func _touch(msg: String) -> void:
	dirty = true
	status_label.text = msg + "  (not saved yet)"
	refresh()


# ------------------------------------------------------------------ actions (tests call these too)

func pick_pilot(i: int) -> void:
	sel = i
	refresh()


func set_line(frame: String) -> void:
	var p: Dictionary = _pilot()
	if not (frame in rules.frames_for_chassis(str(p.get("chassis", "")))):
		return
	var had_custom: bool = p.has("loadout")
	p["frame"] = frame
	if not had_custom:
		p["loadout"] = rules.default_loadout(frame)
	_touch("%s now pilots the %s line." % [str(p.get("callsign", "")), frame.capitalize()])


func set_item(slot: String, item: String) -> void:
	var p: Dictionary = _pilot()
	var lo: Dictionary = loadout_of(p).duplicate()
	if item != "" and str(rules.arsenal_item(item).get("slot", "")) != slot:
		return
	if not rules.class_allows(class_of(p), slot, item):
		status_label.text = "%s pilots can't use that." % Rig.Kit.CLASS_NAMES.get(class_of(p), "This class")
		return
	lo[slot] = item
	# Rifles take both hands: a rifle drops the shield, a shield drops a rifle (swords stay).
	var two: bool = bool(rules.arsenal_item(str(lo.get("rifle", ""))).get("two_handed", false))
	var note: String = ""
	if two and slot == "rifle" and str(lo.get("shield", "")) != "":
		lo["shield"] = ""
		note = " Rifles take both hands, so the shield came off."
	elif two and slot == "shield" and item != "":
		lo["rifle"] = ""
		note = " Rifles take both hands, so the rifle came off."
	p["loadout"] = lo
	p["frame"] = frame_of(p)
	var nm: String = str(rules.arsenal_item(item).get("name", "nothing")) if item != "" else "nothing"
	_touch("%s: %s now carries %s.%s" % [str(p.get("callsign", "")), SLOT_NAMES[slot].split(" ")[0].to_lower(), nm, note])


func set_paint(piece: String, color_hex: String) -> void:
	var p: Dictionary = _pilot()
	var pt: Dictionary = paint_of(p).duplicate()
	if color_hex == "" or color_hex.to_lower() in ["#ffffff", "ffffff"]:
		pt.erase(piece)
	else:
		pt[piece] = color_hex
	p["paint"] = pt
	_touch("Painted the %s." % PIECE_NAMES.get(piece, piece).to_lower())


func reset_paint() -> void:
	_pilot()["paint"] = {}
	_touch("Paint back to factory colours.")


func keep_loadout(nm: String) -> bool:
	var p: Dictionary = _pilot()
	nm = nm.strip_edges()
	if nm == "":
		nm = "Loadout %d" % (saved_loadouts.size() + 1)
	var entry: Dictionary = {"name": nm, "frame": frame_of(p), "loadout": loadout_of(p).duplicate(), "paint": paint_of(p).duplicate()}
	if p.has("rig"): entry.rig=p.rig.duplicate(true)
	for i in saved_loadouts.size():
		if str(saved_loadouts[i].get("name", "")) == nm:
			saved_loadouts[i] = entry
			_write_loadouts()
			status_label.text = "Updated loadout '%s'." % nm
			refresh()
			return true
	if saved_loadouts.size() >= rules.get_int(["hangar", "max_saved_loadouts"], 8):
		status_label.text = "Loadout list is full. Delete one first."
		return false
	saved_loadouts.append(entry)
	_write_loadouts()
	status_label.text = "Kept loadout '%s'." % nm
	refresh()
	return true


## Puts a kept loadout (items and paint) on the selected pilot. The mech line stays the pilot's
## own when the kept one does not fit their chassis.
func apply_loadout(i: int) -> void:
	if i < 0 or i >= saved_loadouts.size():
		return
	var e: Dictionary = saved_loadouts[i]
	var p: Dictionary = _pilot()
	if e.has("rig"):
		if not Rig.valid(e.rig,Rig.Kit.role(p.get("look",{}))):
			status_label.text="This pilot cannot operate that frame."
			return
		p.rig=e.rig.duplicate(true)
	else:
		p.erase("rig")
	if str(e.get("frame", "")) in rules.frames_for_chassis(str(p.get("chassis", ""))):
		p["frame"] = str(e["frame"])
	else:
		p["frame"] = frame_of(p)
	p["loadout"] = (e.get("loadout", {}) as Dictionary).duplicate()
	p["paint"] = (e.get("paint", {}) as Dictionary).duplicate()
	_touch("Applied '%s' to %s." % [str(e.get("name", "")), str(p.get("callsign", ""))])


func delete_loadout(i: int) -> void:
	if i < 0 or i >= saved_loadouts.size():
		return
	saved_loadouts.remove_at(i)
	_write_loadouts()
	refresh()


## Army colour schemes saved in the Hangar, by TERA unit id (board_view.unit_schemes).
static func load_unit_schemes() -> Dictionary:
	var d: Variant = Storage.load_json(UNIT_SCHEMES_FILE).get("units", {})
	return d if d is Dictionary else {}


## TERA support units and droids the player can colour: one entry per piece of art (unit tiers that
## share a sprite share a scheme), in catalog order.
func unit_ids() -> Array:
	var ids: Array = []
	var seen: Dictionary = {}
	var all: Dictionary = rules.scenario.get("support_stats", {})
	for id in all.keys():
		if not str(id).begins_with("tera_"):
			continue
		var art: String = str(all[id].get("asset", id))
		if seen.has(art):
			continue
		seen[art] = true
		ids.append(str(id))
	return ids


## All TERA ids drawn with the same art as this one.
func _same_unit(id: String) -> Array:
	var out: Array = []
	var all: Dictionary = rules.scenario.get("support_stats", {})
	var art: String = str(all.get(id, {}).get("asset", id))
	for k in all.keys():
		if str(k).begins_with("tera_") and str(all[k].get("asset", k)) == art:
			out.append(str(k))
	return out


func set_mode(m: String) -> void:
	mode = m
	refresh()


func pick_unit(id: String) -> void:
	sel_unit = id
	refresh()


## The scheme being edited: the pilot's mech paint or the selected unit type's army scheme.
func current_scheme() -> Dictionary:
	if mode == "units":
		return PaintSwap.scheme_of(unit_schemes.get(sel_unit, {}))
	return PaintSwap.scheme_of(paint_of(_pilot()))


## Puts a whole scheme ({primary, accent, lights}; "" = as drawn) on the pilot or the unit type.
func set_scheme(sc: Dictionary) -> void:
	if mode == "units":
		for id in _same_unit(sel_unit):
			unit_schemes[id] = PaintSwap.scheme_of(sc)
		_touch("Colour scheme set for %s." % _unit_name(sel_unit))
		return
	var p: Dictionary = _pilot()
	var pt: Dictionary = paint_of(p).duplicate()
	for k in PaintSwap.KEYS:
		pt.erase(k)
	pt.merge(PaintSwap.scheme_of(sc), true)
	p["paint"] = pt
	_touch("Colour scheme set for %s." % str(p.get("callsign", "")))


## One colour of the scheme ("" = as drawn).
func set_scheme_color(part: String, color_hex: String) -> void:
	var sc: Dictionary = current_scheme().duplicate()
	if color_hex == "":
		sc.erase(part)
	else:
		sc[part] = color_hex
	set_scheme(sc)


## The current scheme on every TERA unit type at once.
func scheme_all_units() -> void:
	var sc: Dictionary = current_scheme()
	for id in unit_ids():
		for k in _same_unit(str(id)):
			unit_schemes[k] = sc.duplicate()
	_touch("Colour scheme put on every unit type.")


func _unit_name(id: String) -> String:
	var names: Array = []
	for k in _same_unit(id):
		var nm: String = _catalog_name(str(k))
		if not (nm in names):
			names.append(nm)
	return " / ".join(names)


func _catalog_name(id: String) -> String:
	var cat: Dictionary = rules.get_value(["catalog"], {})
	for el in cat.keys():
		for e in (cat[el] as Dictionary).get("tera", []):
			if str(e.get("id", "")) == id:
				return str(e.get("name", id))
	return id.replace("tera_", "").capitalize()


func _write_loadouts() -> void:
	Storage.save_json(LOADOUTS_FILE, {"schema_version": 1, "loadouts": saved_loadouts})


func save_hangar() -> bool:
	var v: Dictionary = PilotRoster.validate(roster, rules)
	if not v["ok"]:
		status_label.text = "Cannot save: " + str(v["errors"][0])
		return false
	if PilotRoster.save(roster) and Storage.save_json(UNIT_SCHEMES_FILE, {"schema_version": 1, "units": unit_schemes}):
		dirty = false
		status_label.text = "Hangar saved. Every new battle uses these mechs."
		return true
	status_label.text = "Could not write the roster file."
	return false


func _step_mk(d: int) -> void:
	preview_mk = clampi(preview_mk + d, 1, 3)
	refresh()


## UNIT COLOURS mode: unit type list, big sprite preview, scheme picker.
func _refresh_units() -> void:
	for id in unit_ids():
		var b := S.row_button(_unit_name(str(id)), str(id) == sel_unit, 40)
		b.add_theme_font_size_override("font_size", 13)
		b.clip_text = true
		b.tooltip_text = _unit_name(str(id))
		b.pressed.connect(pick_unit.bind(str(id)))
		pilot_list.add_child(b)
		buttons["unit:" + str(id)] = b
	var st: Dictionary = rules.scenario.get("support_stats", {}).get(sel_unit, {})
	preview.rules = rules
	preview.unit_path = str(st.get("asset", ""))
	preview.scheme = current_scheme()
	preview.queue_redraw()
	stats_label.text = "[b]%s[/b]\n[color=#b6c4d2][font_size=12]Army colour scheme: every %s you field uses it in battle. Colours only, no stat change.[/font_size][/color]" % [_unit_name(sel_unit), _unit_name(sel_unit)]
	for c in paint_box.get_children():
		c.queue_free()
	_scheme_section(paint_box)
	var all := S.plate_button("Use on every unit type", 220, 34)
	all.add_theme_font_size_override("font_size", 13)
	all.pressed.connect(scheme_all_units)
	paint_box.add_child(all)
	buttons["scheme_all"] = all


## Scheme presets (three colour bars each) plus one colour row per part of the scheme.
func _scheme_section(box: VBoxContainer) -> void:
	var cur: Dictionary = current_scheme()
	box.add_child(S.label("COLOUR SCHEME", 13, S.GOLD))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	for sc in rules.get_value(["hangar", "schemes"], []):
		var on: bool = PaintSwap.scheme_of(sc) == cur
		var b := S.row_button(str(sc.get("name", "")), on, 34)
		b.custom_minimum_size.x = 118
		b.add_theme_font_size_override("font_size", 12)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 0)
		bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.position = Vector2(6, 27)
		for k in PaintSwap.KEYS:
			var cr := ColorRect.new()
			var hx: String = str(sc.get(k, ""))
			cr.color = Color(hx) if hx != "" else Color({"primary": "#6a6e78", "accent": "#e0b030", "lights": "#5fe0ff"}[k])
			cr.custom_minimum_size = Vector2(35, 4)
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bars.add_child(cr)
		b.add_child(bars)
		b.pressed.connect(set_scheme.bind(sc))
		grid.add_child(b)
		buttons["scheme:" + str(sc.get("id", ""))] = b
	box.add_child(grid)
	for part in PaintSwap.KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lb := S.label(SCHEME_NAMES[part], 12, S.TEXT_DIM)
		lb.custom_minimum_size.x = 70
		row.add_child(lb)
		var cols: Array = rules.get_value(["hangar", "scheme_colors", part], [""])
		for i in cols.size():
			var hx: String = str(cols[i])
			var cb := Button.new()
			cb.custom_minimum_size = Vector2(28, 28)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(hx) if hx != "" else Color("#20232c")
			var on: bool = str(cur.get(part, "")).to_lower() == hx.to_lower()
			sb.border_color = S.GOLD if on else Color("#3a3d4a")
			sb.set_border_width_all(3 if on else 1)
			for st in ["normal", "hover", "pressed", "focus"]:
				cb.add_theme_stylebox_override(st, sb)
			if hx == "":
				cb.text = "×"
				cb.tooltip_text = "As drawn"
			else:
				cb.tooltip_text = hx
			cb.pressed.connect(set_scheme_color.bind(part, hx))
			row.add_child(cb)
			buttons["scheme_color:%s:%d" % [part, i]] = cb
		box.add_child(row)


func _keep_loadout() -> void:
	keep_loadout(name_edit.text)
	name_edit.text = ""


# ------------------------------------------------------------------ drawing the screen

func refresh() -> void:
	var keep: Button = buttons.get("keep")
	var back: Button = buttons.get("back")
	var sv: Button = buttons.get("save")
	buttons = {"keep": keep, "back": back, "save": sv}
	var p: Dictionary = _pilot()
	var frame: String = frame_of(p)
	var lo: Dictionary = loadout_of(p)
	var pt: Dictionary = paint_of(p)

	for c in mode_row.get_children():
		c.queue_free()
	for m in [["pilots", "PILOT MECHS"], ["units", "UNIT COLOURS"]]:
		var mb := S.row_button(m[1], mode == m[0], 40)
		mb.custom_minimum_size.x = 160
		mb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		mb.pressed.connect(set_mode.bind(m[0]))
		mode_row.add_child(mb)
		buttons["mode:" + m[0]] = mb
	var units: bool = mode == "units"
	for n in [line_row, mkr, arsenal_head, slots_box, loadout_head, keep_row, loadouts_box]:
		n.visible = not units
	list_head.text = "UNIT TYPES" if units else "PILOTS"
	for c in pilot_list.get_children():
		c.queue_free()
	if units:
		_refresh_units()
		return
	preview.unit_path = ""
	var ps: Array = roster.get("pilots", [])
	for i in ps.size():
		var pp: Dictionary = ps[i]
		var b := S.row_button("%s  ·  %s" % [str(pp.get("callsign", "")), str(pp.get("chassis", "")).capitalize()], i == sel, 40)
		b.pressed.connect(pick_pilot.bind(i))
		pilot_list.add_child(b)
		buttons["pilot:%d" % i] = b

	preview.rules = rules
	preview.frame = frame
	preview.mk = preview_mk
	preview.loadout = lo
	preview.paint = pt
	var native := Rig.Kit.role(p.get("look",{}))
	var rig:Dictionary = p.get("rig",{})
	preview.rig = rig if Rig.valid(rig,native) else {}
	preview.queue_redraw()

	for c in line_row.get_children():
		c.queue_free()
	line_row.add_child(S.label("Mech line:", 14, S.TEXT_DIM))
	for f in rules.frames_for_chassis(str(p.get("chassis", ""))):
		var lb := S.row_button(str(f).capitalize(), str(f) == frame, 34)
		lb.custom_minimum_size.x = 100
		lb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.pressed.connect(set_line.bind(str(f)))
		line_row.add_child(lb)
		buttons["line:" + str(f)] = lb
	mk_label.text = "Preview finish: Mk %s (earned in battle)" % "I".repeat(preview_mk)

	var cls: String = str(p.get("chassis", "medium"))
	var base: Dictionary = rules.commander_stats("tera", cls)
	var bon: Dictionary = rules.loadout_bonus(frame, lo)
	if not preview.rig.is_empty():
		var extra := Rig.stats(rig.role,native)
		for key in extra:
			bon[key] = int(bon.get(key,0))+int(extra[key])
	var parts: Array[String] = []
	for k in [["hp", "HP"], ["attack", "ATK"], ["armor", "ARM"], ["move", "MOV"], ["range", "RNG"]]:
		var bv: int = int(base.get(k[0], 1 if k[0] == "range" else 0))
		var dv: int = int(bon[k[0]])
		var col: String = "#7dffa0" if dv > 0 else ("#ff7a7a" if dv < 0 else "#f2f6fa")
		parts.append("%s [color=%s]%d[/color]%s" % [k[1], col, bv + dv, (" (%+d)" % dv) if dv != 0 else ""])
	if int(bon["detect"]) != 0:
		parts.append("[color=#7dffa0]detects subs %d hexes[/color]" % int(bon["detect"]))
	stats_label.text = "[b]%s[/b]  ·  %s chassis, %s line\n%s\n[color=#b6c4d2][font_size=12]Includes frame and training bonuses over stock %s.[/font_size][/color]" % [str(p.get("callsign", "")), cls.capitalize(), frame.capitalize(), "   ".join(parts), frame.capitalize()]

	for c in slots_box.get_children():
		c.queue_free()
	_rig_controls(native,preview.rig)
	var items: Dictionary = rules.get_value(["arsenal", "items"], {})
	for slot in ["rifle", "shield", "backpack", "shoulder"]:
		slots_box.add_child(S.label(SLOT_NAMES[slot], 13, S.GOLD))
		var row := HFlowContainer.new()   # wraps: the hand slot holds rifles and swords (v0.15-lab)
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		var none := S.row_button("None", str(lo.get(slot, "")) == "", 54)
		none.custom_minimum_size.x = 66
		none.add_theme_font_size_override("font_size", 13)
		none.alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.pressed.connect(set_item.bind(slot, ""))
		row.add_child(none)
		buttons["none:" + slot] = none
		for id in items.keys():
			if str(items[id].get("slot", "")) != slot:
				continue
			if not rules.class_allows(class_of(_pilot()), slot, str(id)):
				continue
			var picked: bool = str(lo.get(slot, "")) == str(id)
			var ib := S.row_button("", picked, 54)
			ib.custom_minimum_size.x = 76
			ib.icon = MechDraw.tex(str(items[id].get("asset", "")))
			ib.expand_icon = true
			ib.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ib.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var st: String = Rules.bonus_text(items[id].get("stats", {}))
			ib.tooltip_text = "%s\n%s" % [str(items[id].get("name", id)), st if st != "" else "no stat change"]
			ib.pressed.connect(set_item.bind(slot, str(id)))
			row.add_child(ib)
			buttons["item:%s:%s" % [slot, id]] = ib
		slots_box.add_child(row)
		var cur: Dictionary = rules.arsenal_item(str(lo.get(slot, "")))
		slots_box.add_child(S.label("  %s  %s" % [str(cur.get("name", "(empty)")), Rules.bonus_text(cur.get("stats", {}))], 12, S.TEXT_DIM))

	for c in paint_box.get_children():
		c.queue_free()
	_scheme_section(paint_box)
	paint_box.add_child(S.label("PER-PIECE TINT", 13, S.GOLD))
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 4)
	for piece in rules.get_value(["hangar", "paint_pieces"], ["body"]):
		var pb := S.row_button(PIECE_NAMES.get(piece, piece), piece == paint_piece, 34)
		pb.custom_minimum_size.x = 100
		pb.add_theme_font_size_override("font_size", 13)
		pb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		pb.pressed.connect(func() -> void:
			paint_piece = str(piece)
			refresh())
		pr.add_child(pb)
		buttons["piece:" + str(piece)] = pb
	paint_box.add_child(pr)
	var sw := HBoxContainer.new()
	sw.add_theme_constant_override("separation", 4)
	var pal: Array = rules.get_value(["hangar", "palette"], [])
	for i in pal.size():
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(34, 34)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(str(pal[i]))
		var on: bool = str(pt.get(paint_piece, "#ffffff")).to_lower() == str(pal[i]).to_lower()
		sb.border_color = S.GOLD if on else Color("#3a3d4a")
		sb.set_border_width_all(3 if on else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			cb.add_theme_stylebox_override(st, sb)
		cb.tooltip_text = "Factory colour" if i == 0 else str(pal[i])
		cb.pressed.connect(set_paint.bind(paint_piece, str(pal[i])))
		sw.add_child(cb)
		buttons["swatch:%d" % i] = cb
	paint_box.add_child(sw)
	var rst := S.plate_button("Factory colours", 160, 32)
	rst.add_theme_font_size_override("font_size", 13)
	rst.pressed.connect(reset_paint)
	paint_box.add_child(rst)
	buttons["paint_reset"] = rst

	for c in loadouts_box.get_children():
		c.queue_free()
	if saved_loadouts.is_empty():
		loadouts_box.add_child(S.label("None kept yet. Name the current loadout and press Keep.", 12, S.TEXT_DIM))
	for i in saved_loadouts.size():
		var e: Dictionary = saved_loadouts[i]
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		var nl := S.label("%s  (%s)" % [str(e.get("name", "")), str(e.get("frame", "")).capitalize()], 14, S.TEXT)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(nl)
		var ap := S.plate_button("Apply", 80, 32)
		ap.add_theme_font_size_override("font_size", 13)
		ap.pressed.connect(apply_loadout.bind(i))
		r.add_child(ap)
		buttons["apply:%d" % i] = ap
		var dl := S.plate_button("Delete", 80, 32)
		dl.add_theme_font_size_override("font_size", 13)
		dl.pressed.connect(delete_loadout.bind(i))
		r.add_child(dl)
		buttons["delete:%d" % i] = dl
		loadouts_box.add_child(r)

func _rig_controls(native:String,r:Dictionary) -> void:
	slots_box.add_child(S.label("MODULAR FRAME   /   CLASS LOCKED",14,S.GOLD))
	var bar:=HBoxContainer.new()
	slots_box.add_child(bar)
	for id in ["",native]:
		var b:=S.row_button("Stock" if id=="" else Rig.Kit.CLASS_NAMES[id],id==r.get("role",""),34)
		b.custom_minimum_size.x=102
		b.pressed.connect(select_rig.bind(id))
		bar.add_child(b)
	if r.is_empty(): return
	var motion:=S.row_button("Stop test" if preview.moving else "Test attack",preview.moving,34)
	motion.custom_minimum_size.x=115
	motion.pressed.connect(func(): preview.moving=not preview.moving; refresh())
	bar.add_child(motion)
	slots_box.add_child(S.label("Fit a full set or swap individual parts. Equipment stays hidden.",12,S.TEXT_DIM,true))
	var sets:=HBoxContainer.new()
	slots_box.add_child(sets)
	for idx in Rig.SERIES.size():
		var id:String=r.role+":"+str(idx)
		var active:=Rig.SLOTS.all(func(key): return r[key]==id)
		var btn:=S.row_button("%d  %s" % [idx+1,Rig.SERIES[idx]],active,32)
		btn.custom_minimum_size.x=106
		btn.alignment=HORIZONTAL_ALIGNMENT_CENTER
		btn.pressed.connect(fit_series.bind(idx))
		sets.add_child(btn)
	for slot in Rig.SLOTS:
		var i:=int(str(r[slot]).get_slice(":",1))
		slots_box.add_child(S.stepper(slot.capitalize(),Rig.SERIES[i],cycle_part.bind(slot),))

func fit_series(idx:int) -> void:
	var p:=_pilot()
	var r:Dictionary=p.get("rig",{})
	if idx<0 or idx>=Rig.SERIES.size() or not Rig.valid(r,Rig.Kit.role(p.get("look",{}))): return
	for slot in Rig.SLOTS: r[slot]=r.role+":"+str(idx)
	_touch("Fitted "+Rig.SERIES[idx])

func select_rig(id:String) -> void:
	var p:=_pilot()
	var native:=Rig.Kit.role(p.get("look",{}))
	if not p.has("rig_bank"): p.rig_bank={}
	if p.has("rig"): p.rig_bank[p.rig.role]=p.rig.duplicate(true)
	if id=="":
		p.erase("rig")
	elif id == native:
		if p.get("rig",{}).get("role","")==id: return
		p.rig=p.rig_bank.get(id,Rig.fresh(id)).duplicate(true)
		if not Rig.valid(p.rig,native) or p.rig.role!=id: p.rig=Rig.fresh(id)
	else: return
	_touch("Frame selected")

func cycle_part(step:int,slot:String) -> void:
	var p:=_pilot()
	var r:Dictionary=p.get("rig",{})
	if slot not in Rig.SLOTS or not Rig.valid(r,Rig.Kit.role(p.get("look",{}))): return
	var i:=wrapi(int(str(r[slot]).get_slice(":",1))+step,0,4)
	r[slot]=r.role+":"+str(i)
	_touch(slot.capitalize()+" / "+Rig.SERIES[i])

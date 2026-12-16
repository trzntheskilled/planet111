extends Control
## PILOT FOUNDRY: make your own TERA roster of human Oni pilots and their mechs.
## Each pilot has a callsign, an Oni classification (lore only for now), a Mark of the Oni
## attribute, a human portrait built from the Foundry kit layers, a chassis class (sets DP and
## stats) and a deployment node type. Mech looks are not picked here: battlefield mechs are whole
## hand-drawn sprites per mech line, and paint / Mk finish / mounts belong to the future Hangar.
## The roster must fit the DP cap; exactly one pilot starts on the field, the rest wait in reserve.

signal closed

const Rules = preload("res://scripts/core/rules.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const PilotPortrait = preload("res://scripts/ui/pilot_portrait.gd")
const PilotKit = preload("res://scripts/ui/pilot_kit.gd")
const S = preload("res://scripts/front_end/fe_style.gd")

var rules: Rules
var roster: Dictionary = {}
var sel: int = 0
var rng := RandomNumberGenerator.new()

var name_edit: LineEdit
var dp_label: Label
var roster_list: VBoxContainer
var add_btn: Button
var remove_btn: Button
var portrait: PilotPortrait
var mech: PilotPortrait
var look_box: VBoxContainer
var callsign_edit: LineEdit
var details_box: VBoxContainer
var status_label: RichTextLabel
var save_btn: Button


func _ready() -> void:
	rng.randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = S.BG
	add_child(S.full_rect(bg))

	var outer := VBoxContainer.new()
	S.full_rect(outer)
	outer.offset_left = 16
	outer.offset_top = 10
	outer.offset_right = -16
	outer.offset_bottom = -10
	outer.add_theme_constant_override("separation", 10)
	add_child(outer)

	# Top bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	outer.add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(S.heading("PILOT FOUNDRY", 28))
	tv.add_child(S.label("Create your TERA TEK pilots. Human Oni, never demons. Mechs upgrade, never evolve.", 13, S.TEXT_DIM))
	top.add_child(tv)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(S.label("Roster name", 14, S.TEXT_DIM))
	name_edit = LineEdit.new()
	name_edit.custom_minimum_size = Vector2(160, 38)
	name_edit.max_length = 24
	name_edit.text_changed.connect(func(t: String) -> void:
		roster["name"] = t
		_refresh_status())
	top.add_child(name_edit)
	dp_label = S.label("", 18, S.GOLD)
	dp_label.custom_minimum_size = Vector2(108, 0)
	dp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(dp_label)
	save_btn = S.gold_button("SAVE ROSTER", 170, 48)
	save_btn.pressed.connect(_save)
	top.add_child(save_btn)
	var back := S.plate_button("Back", 90, 44)
	back.pressed.connect(func() -> void: closed.emit())
	top.add_child(back)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	outer.add_child(cols)

	# Left: roster list
	var lp := S.gold_panel()
	lp.custom_minimum_size = Vector2(232, 0)
	cols.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lp.add_child(lv)
	lv.add_child(S.heading("ROSTER", 18))
	lv.add_child(S.label("▶ = the pilot on the field when the battle begins.\nThe others wait in reserve until you pay to deploy them.", 12, S.TEXT_DIM, true))
	roster_list = VBoxContainer.new()
	roster_list.add_theme_constant_override("separation", 4)
	lv.add_child(roster_list)
	add_btn = S.plate_button("+ Add pilot", 0, 40)
	add_btn.pressed.connect(_add_pilot)
	lv.add_child(add_btn)
	remove_btn = S.plate_button("Remove this pilot", 0, 40)
	remove_btn.pressed.connect(_remove_pilot)
	lv.add_child(remove_btn)
	var lsp := Control.new()
	lsp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(lsp)
	var reset := S.plate_button("Reset to Four Horsemen", 0, 40)
	reset.add_theme_font_size_override("font_size", 14)
	reset.pressed.connect(func() -> void:
		roster = PilotRoster.default_roster(rules)
		sel = 0
		_refresh_all())
	lv.add_child(reset)

	# Middle: looks
	var mp := S.gold_panel()
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(mp)
	var ms := ScrollContainer.new()
	ms.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mp.add_child(ms)
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.add_theme_constant_override("separation", 6)
	ms.add_child(mv)
	# XCOM-style dresser: big portrait and mech on the left, a swatch row per look part on the right.
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 12)
	mv.add_child(two)
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 8)
	two.add_child(lcol)
	portrait = PilotPortrait.new()
	portrait.custom_minimum_size = Vector2(256, 256)   # 128 px kit layers at exactly 2x
	lcol.add_child(portrait)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	lcol.add_child(mrow)
	mech = PilotPortrait.new()
	mech.custom_minimum_size = Vector2(128, 128)       # 64 px battle sprite at exactly 2x
	mech.frame_color = Color("#3a3d4a")
	mrow.add_child(mech)
	var mnote := VBoxContainer.new()
	mnote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mnote.custom_minimum_size = Vector2(108, 0)
	mnote.add_child(S.heading("MECH", 15))
	mnote.add_child(S.label("Chassis sets size, stats and DP. Open the TERA TEK HANGAR from the main menu to change this mech's line, arsenal and paint.", 11, S.TEXT_DIM, true))
	mrow.add_child(mnote)
	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 4)
	two.add_child(rcol)
	rcol.add_child(S.heading("PILOT LOOK (human Oni)", 16))
	look_box = VBoxContainer.new()
	look_box.add_theme_constant_override("separation", 2)
	rcol.add_child(look_box)
	var rl := S.plate_button("Random look", 0, 36)
	rl.pressed.connect(func() -> void:
		var fresh: Dictionary = PilotRoster.new_pilot(rng)
		var faces := PilotKit.faces_for(PilotKit.role(_pilot()["look"]))
		fresh["look"]["face"] = faces[rng.randi_range(0, faces.size() - 1)]
		_pilot()["look"] = fresh["look"]
		_refresh_all())
	rcol.add_child(rl)

	# Right: details
	var rp := S.gold_panel()
	rp.custom_minimum_size = Vector2(322, 0)
	cols.add_child(rp)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(rs)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 6)
	rs.add_child(rv)
	rv.add_child(S.heading("PILOT FILE", 18))
	var cr := HBoxContainer.new()
	var cl := S.label("Callsign", 14, S.TEXT_DIM)
	cl.custom_minimum_size = Vector2(84, 0)
	cr.add_child(cl)
	callsign_edit = LineEdit.new()
	callsign_edit.custom_minimum_size = Vector2(200, 36)
	callsign_edit.max_length = int(PilotRoster.options().get("callsign_max_length", 16))
	callsign_edit.text_changed.connect(func(t: String) -> void:
		_pilot()["callsign"] = t
		_refresh_list()
		_refresh_status())
	cr.add_child(callsign_edit)
	rv.add_child(cr)
	details_box = VBoxContainer.new()
	details_box.add_theme_constant_override("separation", 6)
	rv.add_child(details_box)
	rv.add_child(HSeparator.new())
	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.fit_content = true
	status_label.custom_minimum_size = Vector2(0, 60)
	rv.add_child(status_label)


## Show the screen with the saved roster (or the default Four Horsemen).
func open() -> void:
	rules = Rules.load_default()
	var saved: Dictionary = PilotRoster.load_saved()
	roster = saved if not saved.is_empty() else PilotRoster.default_roster(rules)
	sel = 0
	_refresh_all()
	visible = true


func _pilot() -> Dictionary:
	var ps: Array = roster.get("pilots", [])
	sel = clampi(sel, 0, maxi(0, ps.size() - 1))
	return ps[sel] if not ps.is_empty() else {}


func _add_pilot() -> void:
	var ps: Array = roster["pilots"]
	if ps.size() >= int(PilotRoster.options().get("max_pilots", 6)):
		return
	var p: Dictionary = PilotRoster.new_pilot(rng)
	ps.append(p)
	if str(roster.get("active", "")) == "":
		roster["active"] = p["id"]
	sel = ps.size() - 1
	_refresh_all()


func _remove_pilot() -> void:
	var ps: Array = roster["pilots"]
	if ps.size() <= 1:
		return
	var gone: Dictionary = ps[sel]
	ps.remove_at(sel)
	if str(roster.get("active", "")) == str(gone["id"]):
		roster["active"] = ps[0]["id"]
	sel = clampi(sel, 0, ps.size() - 1)
	_refresh_all()


func _save() -> void:
	var v: Dictionary = PilotRoster.validate(roster, rules)
	if not v["ok"]:
		_refresh_status()
		return
	if PilotRoster.save(roster):
		status_label.text = "[color=#7dffa0]Saved. \"%s\" will be your TERA roster in every new battle.[/color]" % str(roster.get("name", ""))
	else:
		status_label.text = "[color=#ff7a7a]Could not write the save file.[/color]"


func _cycle(list: Array, current: String, step: int) -> String:
	if list.is_empty():
		return current
	var i: int = list.find(current)
	return str(list[(maxi(i, 0) + step + list.size()) % list.size()]) if i >= 0 else str(list[0])


# ------------------------------------------------------------------ drawing

func _refresh_all() -> void:
	name_edit.text = str(roster.get("name", ""))
	_refresh_list()
	_refresh_pilot()
	_refresh_status()


func _refresh_list() -> void:
	for c in roster_list.get_children():
		c.queue_free()
	var ps: Array = roster.get("pilots", [])
	for i in ps.size():
		var p: Dictionary = ps[i]
		var star: String = "▶ " if str(p["id"]) == str(roster.get("active", "")) else ""
		var dp: int = rules.commander_dp("tera", str(p.get("chassis", "")))
		var cs: String = str(p.get("callsign", "")) if str(p.get("callsign", "")).strip_edges() != "" else "(no callsign)"
		var b := S.row_button("%s%s · %d DP" % [star, cs, dp], i == sel)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 13)
		var idx: int = i
		b.pressed.connect(func() -> void:
			sel = idx
			_refresh_all())
		roster_list.add_child(b)
	add_btn.disabled = ps.size() >= int(PilotRoster.options().get("max_pilots", 6))
	remove_btn.disabled = ps.size() <= 1


func _refresh_pilot() -> void:
	var p: Dictionary = _pilot()
	if p.is_empty():
		return
	var o: Dictionary = PilotRoster.options()
	if not PilotKit.is_v2(p.get("look", {})):
		# Pilots saved before kit v2 get a fixed v2 look picked from their old one.
		p["look"] = PilotKit.normalize(p.get("look", {}), str(p.get("id", "")))
	portrait.frame_color = S.GOLD
	portrait.show_look(p.get("look", {}))
	mech.show_sprite(rules.mech_asset(str(p.get("chassis", "light")), 0, str(p.get("frame", ""))))
	if callsign_edit.text != str(p.get("callsign", "")):
		callsign_edit.text = str(p.get("callsign", ""))

	for c in look_box.get_children():
		c.queue_free()
	var current_role := PilotKit.role(p["look"])
	var roles := HBoxContainer.new()
	roles.add_theme_constant_override("separation", 4)
	look_box.add_child(S.label("PILOT CLASS    /    " + current_role.to_upper(), 12, S.GOLD))
	look_box.add_child(roles)
	for id in PilotKit.CLASS_NAMES:
		var role_id: String = id
		var display: String = PilotKit.CLASS_NAMES[id]
		var btn := S.gold_button(display, 84, 36) if id == current_role else S.plate_button(display, 84, 36)
		btn.name = "role_" + role_id
		btn.add_theme_font_size_override("font_size", 14)
		btn.tooltip_text = display + " · " + role_id.capitalize() + "   /   Combat stats come from the mech."
		btn.pressed.connect(func() -> void:
			if role_id == current_role:
				return
			var memory: Dictionary = p.get("class_looks", {})
			memory[current_role] = p["look"].duplicate(true)
			p["class_looks"] = memory
			p["look"] = memory.get(role_id, {"face": PilotKit.faces_for(role_id)[0], "hair": "none", "skin": "none", "background": p["look"]["background"], "extras": []}).duplicate(true)
			_refresh_pilot())
		roles.add_child(btn)
	for layer in o.get("portrait_layers", []):
		var part: String = str(layer[0])
		var choices: Array = PilotKit.faces_for(current_role) if part == "face" else layer[1]
		var cur: String = str(p["look"].get(part, choices[0]))
		look_box.add_child(S.label(part.to_upper(), 11, S.TEXT_DIM))
		look_box.add_child(_swatch_row(p, part, choices, cur))
	var extras: Array = o.get("portrait_extras", [])
	if not extras.is_empty():
		look_box.add_child(S.label("EXTRAS (click to add or remove)", 11, S.TEXT_DIM))
		look_box.add_child(_extras_row(p, extras))

	for c in details_box.get_children():
		c.queue_free()
	var classes: Array = o.get("oni_classes", [])
	var class_ids: Array = []
	var cname: String = ""
	var cnote: String = ""
	for k in classes:
		class_ids.append(str(k["id"]))
		if str(k["id"]) == str(p.get("oni_class", "")):
			cname = str(k["name"])
			cnote = str(k["note"])
	details_box.add_child(S.stepper("Oni class", cname, func(step: int) -> void:
		p["oni_class"] = _cycle(class_ids, str(p.get("oni_class", "")), step)
		_refresh_pilot(), 78.0, 132.0))
	details_box.add_child(S.label(cnote + "  Random power at deployment. Mutate every 3 attacks.", 12, S.TEXT_DIM, true))
	details_box.add_child(S.stepper("Attribute", str(p.get("attribute", "")).capitalize(), func(step: int) -> void:
		p["attribute"] = _cycle(o.get("attributes", []), str(p.get("attribute", "")), step)
		_refresh_pilot(), 78.0, 132.0))
	details_box.add_child(HSeparator.new())
	details_box.add_child(S.heading("MECH AND DEPLOYMENT", 16))
	details_box.add_child(S.stepper("Chassis", str(p.get("chassis", "")).capitalize(), func(step: int) -> void:
		p["chassis"] = _cycle(o.get("chassis", []), str(p.get("chassis", "")), step)
		_refresh_all(), 78.0, 132.0))
	var cls: String = str(p.get("chassis", "light"))
	var st: Dictionary = rules.commander_stats("tera", cls)
	details_box.add_child(S.label("HP %d   ATK %d   ARM %d   MOVE %d   RANGE %d" % [int(st.get("hp", 0)), int(st.get("attack", 0)), int(st.get("armor", 0)), int(st.get("move", 0)), int(st.get("range", 0))], 14, S.TEXT))
	details_box.add_child(S.label("Uses %d DP.  Deploying from reserve costs %d EP." % [rules.commander_dp("tera", cls), rules.reserve_cost("tera", cls)], 13, S.TEXT_DIM, true))
	var aff: String = str(p.get("affinity", "")).capitalize()
	details_box.add_child(S.stepper("Deploys at", "Earth only" if aff == "Earth" else "Earth or " + aff, func(step: int) -> void:
		p["affinity"] = _cycle(o.get("deploy_affinities", []), str(p.get("affinity", "")), step)
		_refresh_pilot(), 78.0, 132.0))
	if str(p["id"]) == str(roster.get("active", "")):
		details_box.add_child(S.label("This pilot STARTS ON THE FIELD.", 15, S.GOOD))
	else:
		var start_btn := S.gold_button("Start on the field", 0, 42)
		start_btn.pressed.connect(func() -> void:
			roster["active"] = p["id"]
			_refresh_all())
		details_box.add_child(start_btn)


## Which part of the 128 px portrait each swatch zooms on (whole background at half size).
const SWATCH_SRC: Dictionary = {
	"face": Rect2(16, 0, 104, 104), "hair": Rect2(24, 0, 80, 80), "skin": Rect2(48, 16, 64, 64),
	"background": Rect2(0, 0, 128, 128), "extras": Rect2(40, 20, 56, 56),
}
const SWATCH_TIP: Dictionary = {"none": "as drawn", "s1": "light", "s2": "medium", "s3": "brown", "s4": "deep"}


## One clickable thumbnail per choice: the current look with that option swapped in.
func _swatch_row(p: Dictionary, part: String, choices: Array, cur: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for ch in choices:
		var c: String = str(ch)
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 40)
		b.tooltip_text = "%s: %s" % [part.capitalize(), str(SWATCH_TIP.get(c, c.replace("_", " ")))]
		b.name = "%s_%s" % [part, c]
		var on: bool = c == cur
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#0d0f16")
		sb.border_color = S.GOLD if on else Color("#2a3040")
		sb.set_border_width_all(3 if on else 2)
		var sh: StyleBoxFlat = sb.duplicate()
		sh.border_color = S.GOLD if on else Color("#5fe0ff")
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("focus", sb)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		var pv := PilotPortrait.new()
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pv.position = Vector2(2, 2)
		pv.size = Vector2(36, 36)
		pv.frame_color = Color(0, 0, 0, 0)
		pv.src_rect = SWATCH_SRC.get(part, Rect2(40, 26, 48, 48))
		if PilotKit.role(p["look"]) != "assault" and part in ["face", "skin"]:
			pv.src_rect = Rect2(12, 0, 116, 116)
		var look: Dictionary = (p["look"] as Dictionary).duplicate()
		look[part] = c
		pv.show_look(look)
		b.add_child(pv)
		b.pressed.connect(func() -> void:
			p["look"][part] = c
			_refresh_pilot())
		row.add_child(b)
	return row


## Extras toggle row: each thumbnail shows the look with that extra; gold border = worn.
func _extras_row(p: Dictionary, extras: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var worn: Array = p["look"].get("extras", [])
	for ex in extras:
		var e: String = str(ex)
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 40)
		b.tooltip_text = e.capitalize()
		b.name = "extras_" + e
		var on: bool = e in worn
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#0d0f16")
		sb.border_color = S.GOLD if on else Color("#2a3040")
		sb.set_border_width_all(3 if on else 2)
		var sh: StyleBoxFlat = sb.duplicate()
		sh.border_color = S.GOLD if on else Color("#5fe0ff")
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("focus", sb)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		var pv := PilotPortrait.new()
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pv.position = Vector2(2, 2)
		pv.size = Vector2(36, 36)
		pv.frame_color = Color(0, 0, 0, 0)
		pv.src_rect = SWATCH_SRC["extras"] if PilotKit.role(p["look"]) == "assault" else Rect2(23, 17, 91, 91)
		var look: Dictionary = (p["look"] as Dictionary).duplicate(true)
		look["extras"] = [e]
		pv.show_look(look)
		b.add_child(pv)
		b.pressed.connect(func() -> void:
			var cur: Array = (p["look"].get("extras", []) as Array).duplicate()
			if e in cur:
				cur.erase(e)
			else:
				cur.append(e)
			p["look"]["extras"] = cur
			_refresh_pilot())
		row.add_child(b)
	return row


func _refresh_status() -> void:
	if rules == null:
		return
	var v: Dictionary = PilotRoster.validate(roster, rules)
	dp_label.text = "DP %d / %d" % [int(v["dp"]), int(v["cap"])]
	dp_label.add_theme_color_override("font_color", S.GOOD if int(v["dp"]) <= int(v["cap"]) else S.BAD)
	save_btn.disabled = not v["ok"]
	if v["ok"]:
		status_label.text = "[color=#b6c4d2]Ready to save. Saved rosters replace the Four Horsemen in new battles.[/color]"
	else:
		var lines: Array = []
		for e in v["errors"]:
			lines.append("• " + str(e))
		status_label.text = "[color=#ff7a7a]" + "\n".join(lines) + "[/color]"

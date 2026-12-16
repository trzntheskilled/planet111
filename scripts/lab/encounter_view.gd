extends Control
## COMBAT LAB style C (experiment): a separate turn-based encounter screen. The attacker's side and
## the defender's side (each with allies standing next to them) take turns: every unit picks one of
## its moves (commanders 4, supports their basic attack) and a target. After the set number of
## rounds, or when one side falls, the result is written back to the map. PROVISIONAL.

signal finished(summary: String)

const LabCombat = preload("res://scripts/lab/lab_combat.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

var lab: LabCombat = null
var game: RefCounted = null
var sides: Array = [[], []]          # [attacker side units, defender side units]
var hp: Dictionary = {}              # unit id -> HP inside the encounter
var order: Array = []                # unit queue for the current round
var step: int = 0
var round_no: int = 1
var rounds: int = 3
var cds: Dictionary = {}             # unit id -> {move id: round it is ready}
var picked_move: Dictionary = {}
var burn_cells: Dictionary = {}      # cells to set burning afterwards -> owner
var log_lines: Array[String] = []
var done: bool = false
var initiator: RefCounted = null
var auto_delay: float = 0.7          # tests set 0

var title_lbl: Label
var log_lbl: RichTextLabel
var move_row: HBoxContainer
var cards: Dictionary = {}           # unit id -> {box, hp_lbl, pic}
var side_boxes: Array = []
var close_btn: Button
var buttons: Dictionary = {}         # test hooks: "move:<id>", "target:<uid>", "close"


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _build() -> void:
	for c in get_children():
		c.queue_free()
	cards.clear()
	buttons.clear()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.06, 0.93)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24
	root.offset_right = -24
	root.offset_top = 16
	root.offset_bottom = -16
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", Color("#f2c14e"))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title_lbl)
	var arena := HBoxContainer.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.add_theme_constant_override("separation", 40)
	arena.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(arena)
	side_boxes = []
	for si in 2:
		var col := HBoxContainer.new()
		col.add_theme_constant_override("separation", 12)
		col.alignment = BoxContainer.ALIGNMENT_END if si == 0 else BoxContainer.ALIGNMENT_BEGIN
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		arena.add_child(col)
		side_boxes.append(col)
		var list: Array = sides[si].duplicate()
		if si == 0:
			list.reverse()   # the leader stands nearest the middle
		for u in list:
			col.add_child(_card(u, si))
		if si == 0:
			var vs := Label.new()
			vs.text = "VS"
			vs.add_theme_font_size_override("font_size", 34)
			vs.add_theme_color_override("font_color", Color("#e0465a"))
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arena.add_child(vs)
	move_row = HBoxContainer.new()
	move_row.alignment = BoxContainer.ALIGNMENT_CENTER
	move_row.add_theme_constant_override("separation", 8)
	move_row.custom_minimum_size = Vector2(0, 64)
	root.add_child(move_row)
	log_lbl = RichTextLabel.new()
	log_lbl.bbcode_enabled = true
	log_lbl.custom_minimum_size = Vector2(0, 110)
	log_lbl.scroll_following = true
	log_lbl.add_theme_font_size_override("normal_font_size", 14)
	root.add_child(log_lbl)
	close_btn = Button.new()
	close_btn.text = "Return to the map"
	close_btn.custom_minimum_size = Vector2(220, 40)
	close_btn.add_theme_stylebox_override("normal", UiKit.box("btn_gold"))
	close_btn.add_theme_color_override("font_color", Color("#1a1306"))
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.visible = false
	close_btn.pressed.connect(_close)
	root.add_child(close_btn)
	buttons["close"] = close_btn


func _card(u: RefCounted, si: int) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(190, 0)
	box.add_theme_constant_override("separation", 4)
	var pic := TextureRect.new()
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(190, 210 if u == sides[si][0] else 150)
	pic.flip_h = si == 1
	if u.asset != "" and ResourceLoader.exists("res://" + u.asset):
		pic.texture = load("res://" + u.asset)
	box.add_child(pic)
	var nm := Button.new()
	nm.text = short_name(u)
	nm.disabled = true
	nm.tooltip_text = "Pick a move, then click an enemy to aim at it."
	nm.add_theme_font_size_override("font_size", 15)
	nm.pressed.connect(func() -> void: _target_pressed(u))
	box.add_child(nm)
	buttons["target:%d" % u.id] = nm
	var hl := Label.new()
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.add_theme_font_size_override("font_size", 15)
	box.add_child(hl)
	cards[u.id] = {"box": box, "hp": hl, "pic": pic, "name": nm}
	return box


## Opens an encounter between att (the side that started it) and def.
func open(p_lab: LabCombat, att: RefCounted, def: RefCounted) -> void:
	lab = p_lab
	game = p_lab.game
	initiator = att
	sides = lab.encounter_sides(att, def)
	rounds = int(lab.data.get("encounter", {}).get("rounds", 3))
	hp.clear()
	cds.clear()
	burn_cells.clear()
	log_lines.clear()
	for s in sides:
		for u in s:
			hp[u.id] = u.hp
	round_no = 1
	done = false
	_build()
	visible = true
	_log("[color=#f2c14e]%s engages %s![/color] Allies next to each join in." % [short_name(att), short_name(def)])
	_start_round()


func _start_round() -> void:
	order.clear()
	var n: int = maxi(sides[0].size(), sides[1].size())
	for i in n:
		for si in 2:
			if i < sides[si].size():
				order.append(sides[si][i])
	step = -1
	_next()


func _alive(u: RefCounted) -> bool:
	return int(hp.get(u.id, 0)) > 0


func _side_of(u: RefCounted) -> int:
	return 0 if u in sides[0] else 1


func _side_alive(si: int) -> bool:
	for u in sides[si]:
		if _alive(u):
			return true
	return false


func current() -> RefCounted:
	return order[step] if step >= 0 and step < order.size() else null


func _next() -> void:
	picked_move = {}
	if not _side_alive(0) or not _side_alive(1):
		_finish()
		return
	step += 1
	while step < order.size() and not _alive(order[step]):
		step += 1
	if step >= order.size():
		round_no += 1
		if round_no > rounds:
			_finish()
			return
		_start_round()
		return
	_refresh()
	var u: RefCounted = current()
	if game.players[u.owner].is_ai:
		if auto_delay > 0.0 and is_inside_tree():
			await get_tree().create_timer(auto_delay).timeout
		if not visible or done:
			return
		_ai_act(u)


func _ready_in(u: RefCounted, mv: Dictionary) -> int:
	return maxi(0, int(cds.get(u.id, {}).get(str(mv["id"]), 0)) - round_no)


func _refresh() -> void:
	var u: RefCounted = current()
	title_lbl.text = "ENCOUNTER  -  round %d of %d" % [mini(round_no, rounds), rounds] + ("" if u == null else "  -  %s's move" % short_name(u))
	for s in sides:
		for o in s:
			var c: Dictionary = cards[o.id]
			var h: int = maxi(0, int(hp[o.id]))
			(c["hp"] as Label).text = "HP %d / %d" % [h, o.max_hp]
			(c["box"] as Control).modulate = Color(1, 1, 1) if h > 0 else Color(0.35, 0.35, 0.38)
			if o == u:
				(c["box"] as Control).modulate = Color(1.25, 1.2, 0.9)
			var enemy_pick: bool = u != null and not picked_move.is_empty() and _side_of(o) != _side_of(u) and h > 0 and not _auto_target(picked_move)
			(c["name"] as Button).disabled = not enemy_pick
	for c in move_row.get_children():
		c.queue_free()
	for k in buttons.keys():
		if str(k).begins_with("move:"):
			buttons.erase(k)
	if u == null or done or game.players[u.owner].is_ai:
		return
	for mv in lab.encounter_moves(u):
		var b := Button.new()
		var wait: int = _ready_in(u, mv)
		var pw: int = int(mv.get("power", 0))
		b.text = "%s%s%s" % [mv["name"], ("  +%d" % pw) if pw > 0 else "", ("  (%d)" % wait) if wait > 0 else ""]
		b.tooltip_text = str(mv.get("text", ""))
		b.custom_minimum_size = Vector2(170, 52)
		b.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
		b.add_theme_stylebox_override("pressed", UiKit.box("btn_gold"))
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = wait > 0
		b.toggle_mode = true
		b.button_pressed = not picked_move.is_empty() and str(picked_move["id"]) == str(mv["id"])
		b.pressed.connect(func() -> void: pick_move(str(mv["id"])))
		move_row.add_child(b)
		buttons["move:" + str(mv["id"])] = b


static func short_name(u: RefCounted) -> String:
	var n: String = u.display_name
	var i: int = n.find(" (placeholder")
	return n.substr(0, i) if i > 0 else n


static func _auto_target(mv: Dictionary) -> bool:
	return mv.has("burst")


func pick_move(move_id: String) -> void:
	var u: RefCounted = current()
	if u == null or done:
		return
	for mv in lab.encounter_moves(u):
		if str(mv["id"]) == move_id and _ready_in(u, mv) == 0:
			picked_move = mv
	if picked_move.is_empty():
		return
	var foes: Array = _foes(u)
	if _auto_target(picked_move) or foes.size() == 1:
		_act(u, picked_move, foes[0])
		return
	_refresh()


func _target_pressed(t: RefCounted) -> void:
	var u: RefCounted = current()
	if u == null or picked_move.is_empty() or done:
		return
	_act(u, picked_move, t)


func _foes(u: RefCounted) -> Array:
	var out: Array = []
	for o in sides[1 - _side_of(u)]:
		if _alive(o):
			out.append(o)
	return out


func _ai_act(u: RefCounted) -> void:
	var best_mv: Dictionary = {}
	var best_t: RefCounted = null
	var best_sc: float = -INF
	for mv in lab.encounter_moves(u):
		if _ready_in(u, mv) > 0:
			continue
		for t in _foes(u):
			var sc: float = 0.0
			if _auto_target(mv):
				for o in _foes(u):
					sc += float(lab.encounter_damage(u, o, mv))
			else:
				var d: int = lab.encounter_damage(u, t, mv)
				sc = float(d) + (100.0 if d >= int(hp[t.id]) else 0.0) + (10.0 if t.is_commander() else 0.0)
			if sc > best_sc:
				best_sc = sc
				best_mv = mv
				best_t = t
	if best_mv.is_empty():
		_next()
		return
	_act(u, best_mv, best_t)


func _act(u: RefCounted, mv: Dictionary, t: RefCounted) -> void:
	var victims: Array = []
	if _auto_target(mv):
		for o in _foes(u):
			victims.append([o, lab.encounter_damage(u, o, mv)])
	else:
		victims.append([t, lab.encounter_damage(u, t, mv)])
		if mv.has("splash"):
			for o in _foes(u):
				if o != t:
					victims.append([o, lab.encounter_damage(u, o, mv, true)])
	var parts: Array[String] = []
	for v in victims:
		hp[v[0].id] = int(hp[v[0].id]) - int(v[1])
		parts.append("%s -%d%s" % [short_name(v[0]), v[1], "  [color=#ff6b78]DOWN[/color]" if int(hp[v[0].id]) <= 0 else ""])
	if bool(mv.get("scorch", false)):
		burn_cells[t.cell] = u.owner
	if int(mv.get("cooldown", 0)) > 0:
		if not cds.has(u.id):
			cds[u.id] = {}
		cds[u.id][str(mv["id"])] = round_no + int(mv["cooldown"]) + 1
	var col: String = "#5fe0ff" if game.players[u.owner].faction == "tera" else "#ff8a5a"
	_log("[color=%s]%s used %s![/color]  %s" % [col, short_name(u), str(mv["name"]).to_upper(), ",  ".join(parts)])
	_next()


func _log(s: String) -> void:
	log_lines.append(s)
	if log_lbl != null:
		log_lbl.text = "\n".join(log_lines)


## Writes the result back to the map: HP, fallen units (remains / Ash Egg as usual), Scorch.
func _finish() -> void:
	if done:
		return
	done = true
	var a0: bool = _side_alive(0)
	var d0: bool = _side_alive(1)
	var res: String = "Draw: both sides still stand." if a0 and d0 else ("%s's side wins the encounter." % short_name(sides[0][0]) if a0 else "%s's side wins the encounter." % short_name(sides[1][0]))
	_log("[color=#f2c14e]%s[/color]" % res)
	for s in sides:
		for u in s:
			if not game.units.has(u.id):
				continue
			u.hp = int(hp[u.id])
			# Everyone who fought has used their attack for this turn.
			u.attacks_made = u.max_attacks
			if u.owner == game.active:
				u.ap = maxi(0, u.ap - 1) if u == initiator else u.ap
	for c in burn_cells.keys():
		game.burning[c] = int(burn_cells[c])
	for s in sides:
		for u in s:
			if game.units.has(u.id) and u.hp <= 0:
				game._remove_unit(u, true)
	game._check_defeat_all()
	game._log("Encounter: " + res)
	title_lbl.text = "ENCOUNTER OVER  -  " + res
	for c in move_row.get_children():
		c.queue_free()
	close_btn.visible = true
	_refresh_cards_final()


func _refresh_cards_final() -> void:
	for s in sides:
		for o in s:
			var c: Dictionary = cards[o.id]
			(c["hp"] as Label).text = "HP %d / %d" % [maxi(0, int(hp[o.id])), o.max_hp]
			(c["box"] as Control).modulate = Color(1, 1, 1) if int(hp[o.id]) > 0 else Color(0.35, 0.35, 0.38)
			(c["name"] as Button).disabled = true


func _close() -> void:
	visible = false
	finished.emit(log_lines[log_lines.size() - 1] if not log_lines.is_empty() else "")

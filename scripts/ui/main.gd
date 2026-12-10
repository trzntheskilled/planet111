extends Control
## Main menu, battle screen, Pass & Play handoff screen and game-over screen.
## All rules live in scripts/core/game_engine.gd; this file only shows state and sends commands.

const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const SimpleAI = preload("res://scripts/ai/simple_ai.gd")

const PANEL_W: float = 410.0
const BG: Color = Color("#0b1020")
const ACCENT: Color = Color("#f2c14e")

var game: GameEngine = null
var ai := SimpleAI.new()
var mode: String = "hotseat"
var ai_running: bool = false
var show_research: bool = false
var scenario_id: String = "standard"
var scenario_btn: Button
var target_uid: Dictionary = {}   # cell -> enemy unit id the selected unit would hit there

var menu_root: Control
var battle_root: Control
var board_holder: Control
var board: BoardView
var header_label: RichTextLabel
var resource_label: RichTextLabel
var info_label: RichTextLabel
var actions_box: VBoxContainer
var reserve_label: RichTextLabel
var log_label: RichTextLabel
var end_turn_btn: Button
var research_btn: Button
var handoff: Control
var handoff_label: Label
var handoff_btn: Button
var gameover: Control
var gameover_label: Label
var toast_label: Label


func _ready() -> void:
	# The root screen must not swallow clicks meant for the map.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font_size = 15
	theme = th
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_build_menu()
	_build_battle()
	_build_handoff()
	_build_gameover()
	_show_menu()
	resized.connect(_layout_board)


# ------------------------------------------------------------------ building the screens

func _build_menu() -> void:
	menu_root = CenterContainer.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu_root)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_root.add_child(v)

	var title := Label.new()
	title.text = "KAIJU NOIDS"
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := Label.new()
	sub.text = "THE GREAT SURFACE WAR"
	sub.add_theme_font_size_override("font_size", 24)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var studio := Label.new()
	studio.text = "Planet 111 Studio  ·  Milestone B2 prototype (draft art)"
	studio.modulate = Color(1, 1, 1, 0.6)
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(studio)

	var art := HBoxContainer.new()
	art.alignment = BoxContainer.ALIGNMENT_CENTER
	art.add_theme_constant_override("separation", 40)
	for path in ["res://assets/units/atlas.png", "res://assets/units/ignarok_stage_1.png"]:
		var tr := TextureRect.new()
		if ResourceLoader.exists(path):
			tr.texture = load(path)
		tr.custom_minimum_size = Vector2(170, 170)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.add_child(tr)
	var vs := Label.new()
	vs.text = "VS"
	vs.add_theme_font_size_override("font_size", 32)
	vs.add_theme_color_override("font_color", ACCENT)
	art.add_child(vs)
	art.move_child(vs, 1)
	v.add_child(art)

	scenario_btn = _menu_button("", _cycle_scenario)
	v.add_child(scenario_btn)
	_update_scenario_btn()
	v.add_child(_menu_button("Pass & Play  (2 players, one device)", func() -> void: _start("hotseat")))
	v.add_child(_menu_button("Play TERA vs computer Kaiju", func() -> void: _start("ai_kaiju")))
	v.add_child(_menu_button("Play Kaiju vs computer TERA", func() -> void: _start("ai_tera")))
	v.add_child(_menu_button("Quit", func() -> void: get_tree().quit()))
	var note := Label.new()
	note.text = "Local play only. No online features."
	note.modulate = Color(1, 1, 1, 0.5)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)


func _scenario_list() -> Array:
	return Rules.load_default().get_value(["scenarios"], [{"id": "standard", "name": "Standard battle"}])


func _cycle_scenario() -> void:
	var list: Array = _scenario_list()
	var i: int = 0
	for k in list.size():
		if str(list[k]["id"]) == scenario_id:
			i = k
	scenario_id = str(list[(i + 1) % list.size()]["id"])
	_update_scenario_btn()


func _update_scenario_btn() -> void:
	for sc in _scenario_list():
		if str(sc["id"]) == scenario_id:
			scenario_btn.text = "Map: %s   (click to change)" % str(sc["name"])


func _menu_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(380, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b


func _build_battle() -> void:
	battle_root = Control.new()
	battle_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	battle_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(battle_root)

	board_holder = Control.new()
	board_holder.anchor_right = 1.0
	board_holder.anchor_bottom = 1.0
	board_holder.offset_right = -PANEL_W
	board_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	board_holder.clip_contents = true
	board_holder.gui_input.connect(func(ev: InputEvent) -> void: board.handle_input(ev))
	battle_root.add_child(board_holder)
	board = BoardView.new()
	board_holder.add_child(board)
	board.cell_clicked.connect(_on_cell_clicked)
	board_holder.resized.connect(_layout_board)

	toast_label = Label.new()
	toast_label.position = Vector2(12, 8)
	toast_label.add_theme_color_override("font_color", Color(1, 0.55, 0.5))
	toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	toast_label.add_theme_constant_override("outline_size", 6)
	toast_label.add_theme_font_size_override("font_size", 17)
	board_holder.add_child(toast_label)

	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -PANEL_W
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#121a2e")
	sb.border_color = Color("#2b3a5e")
	sb.border_width_left = 2
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	battle_root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	header_label = _rich(46)
	outer.add_child(header_label)
	resource_label = _rich(26)
	outer.add_child(resource_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	scroll.add_child(inner)
	info_label = _rich(0)
	inner.add_child(info_label)
	actions_box = VBoxContainer.new()
	actions_box.add_theme_constant_override("separation", 4)
	inner.add_child(actions_box)
	inner.add_child(HSeparator.new())
	reserve_label = _rich(0)
	inner.add_child(reserve_label)

	log_label = _rich(110)
	log_label.scroll_following = true
	log_label.fit_content = false
	log_label.add_theme_font_size_override("normal_font_size", 13)
	outer.add_child(log_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	outer.add_child(row)
	end_turn_btn = Button.new()
	end_turn_btn.text = "END TURN"
	end_turn_btn.custom_minimum_size = Vector2(130, 44)
	end_turn_btn.add_theme_font_size_override("font_size", 18)
	end_turn_btn.pressed.connect(_on_end_turn)
	row.add_child(end_turn_btn)
	research_btn = Button.new()
	research_btn.text = "Research"
	research_btn.custom_minimum_size = Vector2(90, 44)
	research_btn.toggle_mode = true
	research_btn.toggled.connect(func(on: bool) -> void:
		show_research = on
		_refresh())
	row.add_child(research_btn)
	var rb := Button.new()
	rb.text = "Restart"
	rb.custom_minimum_size = Vector2(70, 44)
	rb.pressed.connect(func() -> void: _start(mode))
	row.add_child(rb)
	var mb := Button.new()
	mb.text = "Menu"
	mb.custom_minimum_size = Vector2(60, 44)
	mb.pressed.connect(_show_menu)
	row.add_child(mb)


func _rich(min_h: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = min_h > 100
	r.custom_minimum_size = Vector2(0, min_h)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


func _build_handoff() -> void:
	handoff = ColorRect.new()
	(handoff as ColorRect).color = Color("#05070d")
	handoff.set_anchors_preset(Control.PRESET_FULL_RECT)
	handoff.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(handoff)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	handoff.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	c.add_child(v)
	handoff_label = Label.new()
	handoff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	handoff_label.add_theme_font_size_override("font_size", 26)
	v.add_child(handoff_label)
	handoff_btn = Button.new()
	handoff_btn.custom_minimum_size = Vector2(360, 56)
	handoff_btn.add_theme_font_size_override("font_size", 20)
	handoff_btn.pressed.connect(_on_handoff_ready)
	v.add_child(handoff_btn)


func _build_gameover() -> void:
	gameover = ColorRect.new()
	(gameover as ColorRect).color = Color(0, 0, 0, 0.82)
	gameover.set_anchors_preset(Control.PRESET_FULL_RECT)
	gameover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(gameover)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	gameover.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	c.add_child(v)
	gameover_label = Label.new()
	gameover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gameover_label.add_theme_font_size_override("font_size", 30)
	gameover_label.add_theme_color_override("font_color", ACCENT)
	v.add_child(gameover_label)
	v.add_child(_menu_button("Play again", func() -> void: _start(mode)))
	v.add_child(_menu_button("Main menu", _show_menu))


# ------------------------------------------------------------------ flow

func _show_menu() -> void:
	ai_running = false
	game = null
	menu_root.visible = true
	battle_root.visible = false
	handoff.visible = false
	gameover.visible = false


func _start(p_mode: String) -> void:
	mode = p_mode
	var ai_players: Array = []
	if mode == "ai_kaiju":
		ai_players = [1]
	elif mode == "ai_tera":
		ai_players = [0]
	game = GameEngine.new()
	var r: Dictionary = game.new_match(Rules.load_scenario_id(scenario_id), ai_players)
	if not r["ok"]:
		push_error(r["error"])
		_toast("Could not start: " + str(r["error"]))
	board.game = game
	show_research = false
	research_btn.set_pressed_no_signal(false)
	board.selected_uid = -1
	board.focus_cell = Vector2i(-99, -99)
	menu_root.visible = false
	battle_root.visible = true
	gameover.visible = false
	handoff.visible = false
	_layout_board()
	_refresh()
	_after_turn_change()


## Whose eyes the screen shows. In Pass & Play it is the side whose turn it is;
## against the computer it is always the human, even while the computer moves.
func viewer() -> int:
	if game == null:
		return 0
	if mode == "ai_kaiju":
		return 0
	if mode == "ai_tera":
		return 1
	return game.active


func _after_turn_change() -> void:
	if game == null:
		return
	_clear_selection()
	show_research = false
	research_btn.set_pressed_no_signal(false)
	if game.is_over():
		_show_gameover()
		return
	if game.players[game.active].is_ai:
		_run_ai()
	elif mode == "hotseat":
		_show_handoff()
	else:
		_refresh()


func _run_ai() -> void:
	ai_running = true
	board.input_enabled = false
	_refresh()
	_toast("Computer is thinking...")
	await get_tree().create_timer(0.6).timeout
	if game == null or not ai_running:
		return
	ai.take_turn(game)
	ai_running = false
	board.input_enabled = true
	_toast("")
	_after_turn_change()


func _show_handoff() -> void:
	# Hide everything the previous player could see before the device changes hands.
	board.visible = false
	battle_root.visible = false
	var p = game.players[game.active]
	var fac: Dictionary = game.rules.faction(p.faction)
	handoff_label.text = "Pass the device to %s\n%s\n\n%s: please look away." % [p.label, str(fac.get("name", "")), game.players[1 - game.active].label]
	handoff_btn.text = "I am %s - start my turn" % p.label
	handoff.visible = true


func _on_handoff_ready() -> void:
	handoff.visible = false
	battle_root.visible = true
	board.visible = true
	_refresh()


func _show_gameover() -> void:
	_refresh()
	var p = game.players[game.winner]
	gameover_label.text = "%s (%s) WINS!\n%s" % [p.label, str(game.rules.faction(p.faction).get("name", "")), game.win_reason]
	gameover.visible = true


func _on_end_turn() -> void:
	if game == null or ai_running or game.is_over():
		return
	var r: Dictionary = game.cmd_end_turn()
	if not r["ok"]:
		_toast(r["error"])
	_after_turn_change()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and game != null:
		_clear_selection()
		_refresh()


# ------------------------------------------------------------------ clicks and commands

func _on_cell_clicked(cell: Vector2i) -> void:
	if game == null or game.is_over() or ai_running or handoff.visible:
		return
	_toast("")
	var sel = game.get_unit(board.selected_uid)
	if sel != null and sel.owner == game.active:
		if board.reach.has(cell):
			_apply(game.cmd_move(sel.id, cell))
			board.focus_cell = cell
			_refresh()
			return
		if target_uid.has(cell):
			_attack(sel.id, int(target_uid[cell]))
			return
	board.focus_cell = cell
	# Several of your units can share a hex on different layers (air, surface, submerged).
	# Clicking the same hex again cycles through them.
	var mine: Array = []
	for u in game.units_at(cell):
		if u.owner == game.active:
			mine.append(u)
	if mine.is_empty():
		board.selected_uid = -1
	elif sel != null and sel.cell == cell and sel in mine:
		board.selected_uid = mine[(mine.find(sel) + 1) % mine.size()].id
	else:
		board.selected_uid = mine[0].id
	_refresh()


func _attack(uid: int, tid: int) -> void:
	_apply(game.cmd_attack(uid, tid))
	if game.is_over():
		_show_gameover()
		return
	_refresh()


func _apply(r: Dictionary) -> void:
	if not r["ok"]:
		_toast(r["error"])


func _clear_selection() -> void:
	board.selected_uid = -1
	board.focus_cell = Vector2i(-99, -99)


func _toast(msg: String) -> void:
	toast_label.text = msg


# ------------------------------------------------------------------ drawing the panel

func _layout_board() -> void:
	if board == null:
		return
	var avail: Vector2 = board_holder.size
	var bs: Vector2 = board.pixel_size()
	var s: float = minf(avail.x / bs.x, avail.y / bs.y)
	s = maxf(s, 0.3)
	board.scale = Vector2(s, s)
	board.position = (avail - bs * s) * 0.5


func _refresh() -> void:
	if game == null:
		return
	var sel = game.get_unit(board.selected_uid)
	board.reach = {}
	board.targets = {}
	target_uid = {}
	board.viewer = viewer()
	if sel != null and sel.owner == game.active and not ai_running:
		if game.can_move(sel):
			board.reach = game.reachable(sel)
		for t in game.attack_targets(sel):
			var dmg: int = game.damage_preview(sel, t)
			if not target_uid.has(t.cell) or dmg > int(board.targets[t.cell]):
				board.targets[t.cell] = dmg
				target_uid[t.cell] = t.id
	board.queue_redraw()

	var p = game.players[game.active]
	var fac: Dictionary = game.rules.faction(p.faction)
	var col: String = "#3fb8e0" if game.active == 0 else "#e0465a"
	header_label.text = "[font_size=20][color=%s][b]%s - %s[/b][/color][/font_size]\nTurn %d%s" % [col, p.label, str(fac.get("name", "")), game.turn, "  (computer)" if p.is_ai else ""]
	resource_label.text = "[b]%s:[/b] [color=#f2c14e]%d[/color]   (+%d next turn from nodes)" % [game.resource_label(game.active), p.resource, game.income_for(game.active)]
	end_turn_btn.disabled = ai_running or game.is_over()
	research_btn.disabled = ai_running or game.is_over()

	_fill_info()
	_fill_reserve()
	var all_lines: Array[String] = game.log_for(viewer())
	var lines: Array = all_lines.slice(maxi(0, all_lines.size() - 40))
	log_label.text = "[color=#9aa7c7]" + "\n".join(lines) + "[/color]"


func _fill_info() -> void:
	for ch in actions_box.get_children():
		ch.queue_free()
	if show_research and not ai_running:
		_fill_research()
		return
	var cell: Vector2i = board.focus_cell
	if not game.in_bounds(cell):
		info_label.text = "[color=#9aa7c7]Click one of your units to see where it can move (blue) and what it can attack (red).\nClick one of your nodes to recruit there.\n\n[b]Goal:[/b] capture the enemy HQ, or wipe out their commanders and reserves.\n\n[b]Capture:[/b] move onto a node and hold it until your next turn.[/color]"
		return
	var txt: String = ""
	for u in game.units_at(cell):
		if game.is_visible_to(u, viewer()):
			txt += _unit_text(u) + "\n"
	var t: String = game.terrain_at(cell)
	var cover: int = game.rules.terrain_cover(t)
	txt += "[b]Terrain:[/b] %s%s\n" % [t.capitalize(), ("  (cover -%d damage)" % cover) if cover > 0 else ""]
	var n = game.node_at(cell)
	if n != null:
		txt += "\n" + _node_text(n)
	info_label.text = txt
	var sel = game.get_unit(board.selected_uid)
	if sel != null and sel.owner == game.active and not game.players[game.active].is_ai:
		_add_flight_buttons(sel)
		_add_upgrade_button(sel)
		_add_attack_buttons(sel)
	if n != null and not n.is_hq and n.owner == game.active and not game.players[game.active].is_ai:
		_add_production_buttons(n)


func _add_flight_buttons(sel) -> void:
	if not sel.can_land:
		return
	if sel.layer == "air":
		_action_button("Land here (1 action)", game.land_error(sel.id), func() -> void: _do(game.cmd_land(sel.id)))
	else:
		_action_button("Take off (1 action)", game.takeoff_error(sel.id), func() -> void: _do(game.cmd_takeoff(sel.id)))


func _add_upgrade_button(sel) -> void:
	if not sel.is_commander() or game.players[sel.owner].faction != "tera":
		return
	if sel.status == "upgrading" or sel.tier >= game.max_tier():
		return
	var to_tier: int = sel.tier + 1
	var turns: int = game.rules.get_int(["evolution", "evolution_turns"], 1)
	_action_button("Upgrade to %s in the HQ hangar (%d %s, out of action %d turn%s)" % [game.tier_name(to_tier), game.upgrade_cost(to_tier), game.resource_label(sel.owner), turns, "" if turns == 1 else "s"],
		game.upgrade_error(sel.id), func() -> void: _do(game.cmd_upgrade(sel.id)))


func _add_attack_buttons(sel) -> void:
	var ts: Array = game.attack_targets(sel)
	if ts.is_empty():
		return
	var head := Label.new()
	head.text = "%s can attack:" % sel.display_name
	head.add_theme_color_override("font_color", ACCENT)
	actions_box.add_child(head)
	for t in ts:
		var tid: int = t.id
		_action_button("Attack %s (%s) for %d damage" % [t.display_name, t.layer, game.damage_preview(sel, t)], "",
			func() -> void: _attack(sel.id, tid))


func _unit_text(u) -> String:
	var owner_p = game.players[u.owner]
	var col: String = "#3fb8e0" if u.owner == 0 else "#e0465a"
	var s: String = "[color=%s][b]%s[/b][/color]  (%s)\n" % [col, u.display_name, owner_p.label]
	if u.is_commander():
		var slot: Dictionary = owner_p.slot(u.reserve_slot_id)
		if owner_p.faction == "tera":
			s += "Commander: TERA TEK mech, %s chassis, piloted by a human Oni.\nEngineering tier: %s of %s (mechs are upgraded, never evolved).\n" % [str(slot.get("cls", "")).capitalize(), game.tier_name(u.tier), game.tier_name(game.max_tier())]
			if u.status == "upgrading":
				s += "[color=#f2c14e]IN THE HANGAR: installing %s. Cannot move, attack or retaliate. Back in action in %d of its side's turns.[/color]\n" % [game.tier_name(u.status_target), game.upgrade_turns_left(u)]
		else:
			s += "Commander: Kaiju, %s size, Stage I of 3.\n" % str(slot.get("cls", "")).capitalize()
	elif u.kind == "scout":
		s += "Scout: fast, fragile, can capture nodes.\n"
	else:
		s += "Support unit. %s\n" % str(game.rules.support_stats(u.def_id).get("role", ""))
	var rng: String = str(u.attack_range) if u.range_min <= 1 else "%d-%d" % [u.range_min, u.attack_range]
	s += "HP %d/%d   ATK %d   ARM %d   MOVE %d   RANGE %s   ACTIONS %d\n" % [u.hp, u.max_hp, u.attack, u.armor, u.move, rng, u.actions]
	var extra: Array[String] = []
	if u.indirect:
		extra.append("indirect fire (ignores line of sight)")
	if u.status == "upgrading":
		extra.append("powered down in the hangar, cannot retaliate")
	elif not u.retaliates:
		extra.append("never retaliates")
	else:
		extra.append("retaliation ready" if u.reactions > 0 else "retaliation used this round")
	if u.can_land:
		extra.append("landed" if u.layer == "surface" else "can land to capture")
	s += "[color=#9aa7c7]%s[/color]\n" % ", ".join(extra)
	s += "Layer: %s.  Hits: %s.%s%s\n" % [_layer_name(u.layer), ", ".join(u.targets.map(func(x): return _layer_name(x))), ("  Detects submerged units within %d." % u.detect) if u.detect > 0 else "", "" if u.can_capture else "  Cannot capture."]
	if u.layer == "submerged" and u.owner == viewer():
		s += "[color=#9fd3ff]%s[/color]\n" % ("Revealed: it attacked, so the enemy can see it for now." if u.revealed_until >= game.turn else "Hidden from the enemy unless one of their detectors is close.")
	if u.owner == game.active:
		var st: Array[String] = []
		st.append("can move" if game.can_move(u) else "moved")
		st.append("can attack" if game.can_attack(u) else "attacked")
		s += "AP %d  (%s)\n" % [u.ap, ", ".join(st)]
	return s


func _node_text(n) -> String:
	if n.is_hq:
		var hp = game.players[n.home_player]
		var s: String = "[b]%s's HQ[/b]\nNot a production node. If an enemy holds this tile until their next turn, %s loses.\n" % [hp.label, hp.label]
		if n.pending_player >= 0:
			s += "[color=#ff6a6a]Enemy unit is capturing it![/color]\n"
		return s
	var owner: String = "Neutral" if n.owner < 0 else game.players[n.owner].label
	var s2: String = "[b]%s node[/b]   owner: %s\n" % [n.element.capitalize(), owner]
	s2 += "Pays %d %s at the start of its owner's turn.\n" % [game.rules.get_int(["economy", "node_income"], 3), game.resource_label(n.owner) if n.owner >= 0 else "EP / Biomass"]
	if game.is_contested(n):
		s2 += "[color=#ff6a6a]Contested: no income or production.[/color]\n"
	if n.pending_player >= 0:
		s2 += "[color=#f2c14e]%s is capturing (completes at their next turn if the unit stays).[/color]\n" % game.players[n.pending_player].label
	elif n.owner != game.active:
		s2 += "Move a unit here and hold it until your next turn to capture.\n"
	if n.element == "wind":
		s2 += "[color=#bfe8ff]Wind node: flying units launch straight into the air above it.[/color]\n"
	elif n.element == "water":
		s2 += "[color=#7fb2ff]Water node: boats launch at its dock (the water hex marked with an anchor). Capture it with a land unit on this hex.[/color]\n"
	var bonus: int = game.research_income_bonus(n.owner, n.element) if n.owner >= 0 else 0
	if bonus > 0:
		s2 += "Research bonus: +%d income here.\n" % bonus
	return s2


func _layer_name(l: String) -> String:
	return {"air": "air", "surface": "surface", "submerged": "submerged"}.get(l, l)


func _add_production_buttons(n) -> void:
	var p = game.players[game.active]
	var res: String = game.resource_label(game.active)
	var head := Label.new()
	head.text = "Recruit here (unit appears on this node):"
	head.add_theme_color_override("font_color", ACCENT)
	actions_box.add_child(head)
	for entry in game.rules.catalog_for(n.element, p.faction):
		var uid: String = str(entry["id"])
		var err: String = game.recruit_error(n.id, uid)
		var st: Dictionary = game.rules.support_stats(uid)
		var layer: String = game.rules.domain_layer(str(st.get("domain", "land")))
		if str(st.get("domain", "")) == "aquatic":
			layer = "dock"
		_action_button("%s  -  %d %s%s" % [str(entry["name"]), int(entry["cost"]), res, "" if layer == "surface" else "  [" + layer + "]"], err,
			func() -> void: _do(game.cmd_recruit(n.id, uid)))
		if not st.is_empty():
			var l := Label.new()
			l.text = "   HP %d  ATK %d  ARM %d  MOVE %d  RNG %d  ACT %d.  %s" % [int(st.get("hp", 0)), int(st.get("attack", 0)), int(st.get("armor", 0)), int(st.get("move", 0)), int(st.get("range", 0)), int(st.get("actions", 2)), str(st.get("role", ""))]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 12)
			l.add_theme_color_override("font_color", Color(0.7, 0.78, 0.9))
			actions_box.add_child(l)
	var any_reserve: bool = false
	for s in p.reserve:
		if s["state"] != "reserved":
			continue
		if not any_reserve:
			var h2 := Label.new()
			h2.text = "Deploy a reserve commander here:"
			h2.add_theme_color_override("font_color", ACCENT)
			actions_box.add_child(h2)
			any_reserve = true
		var sid: String = str(s["id"])
		var err2: String = game.deploy_error(n.id, sid)
		_action_button("%s  -  %d %s" % [str(s["name"]), int(s["cost"]), res], err2,
			func() -> void: _do(game.cmd_deploy_reserve(n.id, sid)))


func _action_button(text: String, err: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = err != ""
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 34)
	b.pressed.connect(cb)
	actions_box.add_child(b)
	if err != "":
		var l := Label.new()
		l.text = "   " + err
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(0.75, 0.6, 0.6))
		actions_box.add_child(l)


func _do(r: Dictionary) -> void:
	_apply(r)
	_refresh()


func _fill_research() -> void:
	var p = game.players[game.active]
	var res: String = game.resource_label(game.active)
	info_label.text = "[b]Research[/b]  (paid with %s, you have [color=#f2c14e]%d[/color])\nBasic research boosts income from nodes of that element. Advanced research unlocks the second unit at those nodes. Research is kept even if you lose the node.%s" % [res, p.resource, "\nEngineering research lets your HQ hangar install mech upgrades. It upgrades nothing by itself: each mech still pays and spends a turn in the hangar." if p.faction == "tera" else ""]
	var last_elem: String = ""
	for t in game.rules.techs_for(p.faction):
		var tid: String = str(t["id"])
		var elem: String = str(t.get("element", ""))
		if elem != last_elem:
			var h := Label.new()
			h.text = elem.capitalize()
			h.add_theme_color_override("font_color", Color(str(game.rules.scenario.get("element_colors", {}).get(elem, "#ffffff"))))
			actions_box.add_child(h)
			last_elem = elem
		if tid in p.research:
			var done := Label.new()
			done.text = "   ✓ %s (%s): %s" % [str(t["name"]), str(t["tier"]), str(t.get("text", ""))]
			done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			done.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
			actions_box.add_child(done)
			continue
		_action_button("%s (%s)  -  %d %s" % [str(t["name"]), str(t["tier"]), int(t["cost"]), res], game.research_error(tid),
			func() -> void: _do(game.cmd_research(tid)))
		var l := Label.new()
		l.text = "   " + str(t.get("text", ""))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(0.7, 0.78, 0.9))
		actions_box.add_child(l)


func _fill_reserve() -> void:
	var p = game.players[game.active]
	var res: String = game.resource_label(game.active)
	var s: String = "[b]Commander roster: %s[/b]  (%d / %d DP)\n" % [p.preset_name, p.committed_dp(), game.rules.get_int(["deployment", "cap_dp"], 6)]
	for slot in p.reserve:
		var state: String = str(slot["state"])
		var tag: String
		match state:
			"active":
				tag = "[color=#6dff8a]ON THE FIELD[/color]"
			"destroyed":
				tag = "[color=#ff6a6a]DESTROYED[/color]"
			_:
				tag = "[color=#f2c14e]reserve: %d %s, deploy at Earth or %s node[/color]" % [int(slot["cost"]), res, str(slot["affinity"]).capitalize()]
		s += "- %s (%s, %d DP)  %s\n" % [str(slot["name"]), str(slot["cls"]), int(slot["dp"]), tag]
	var cap: int = game.rules.get_int(["deployment", "support_cap"], 0)
	s += "Support units: %d%s" % [game.support_count(game.active), (" / %d" % cap) if cap > 0 else " (no cap)"]
	if not p.research.is_empty():
		var names: Array = []
		for tid in p.research:
			names.append(str(game.rules.tech(tid).get("name", tid)))
		s += "\nResearched: " + ", ".join(names)
	reserve_label.text = s

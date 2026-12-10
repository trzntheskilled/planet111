extends Control
## Main menu, battle screen, Pass & Play handoff screen and game-over screen.
## All rules live in scripts/core/game_engine.gd; this file only shows state and sends commands.

const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const SimpleAI = preload("res://scripts/ai/simple_ai.gd")

const BG: Color = Color("#14151c")
const ACCENT: Color = Color("#e0b030")       # TERA hazard gold (official style sheet)
const KAIJU_RED: Color = Color("#e0284a")    # Kaiju crimson
const CYAN: Color = Color("#5fe0ff")         # information and selection
const PANEL_BG: Color = Color("#1c1d26")
const ROW_BG: Color = Color("#262836")
const TEXT: Color = Color("#f2f6fa")
const TEXT_DIM: Color = Color("#b6c4d2")
const TOP_H: float = 64.0
const BOTTOM_H: float = 72.0
const POPUP_W: float = 360.0

var game: GameEngine = null
var ai := SimpleAI.new()
var mode: String = "hotseat"
var ai_running: bool = false
var show_research: bool = false
var scenario_id: String = "standard"
var scenario_btn: Button
var target_uid: Dictionary = {}   # cell -> enemy unit id the selected unit would hit there
var pending_attack: Array = []     # [attacker id, target id] waiting for CONFIRM, or empty
var recruit_tab: String = "units"  # node popup tab: "units" or "commanders"
var recruit_pick: String = ""      # catalog id or reserve slot id highlighted in the node popup
var show_details: bool = false     # unit popup "Info" toggle
var toast_msg: String = ""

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
var log_btn: Button
var log_panel: PanelContainer
var popup: PanelContainer
var popup_scroll: ScrollContainer
var popup_vbox: VBoxContainer
var confirm_btn: Button
var cancel_btn: Button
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
	studio.text = "Planet 111 Studio  ·  Milestone B2 prototype v0.3.1 (draft art)"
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

	# The battlefield fills the space between a slim top bar and a slim bottom bar.
	board_holder = Control.new()
	board_holder.anchor_right = 1.0
	board_holder.anchor_bottom = 1.0
	board_holder.offset_top = TOP_H
	board_holder.offset_bottom = -BOTTOM_H
	board_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	board_holder.clip_contents = true
	board_holder.gui_input.connect(_on_board_gui_input)
	battle_root.add_child(board_holder)
	board = BoardView.new()
	board_holder.add_child(board)
	board.cell_clicked.connect(_on_cell_clicked)
	board_holder.resized.connect(_layout_board)

	# ---- top bar: who is playing, turn, resources, Research, Restart, Menu
	var top := PanelContainer.new()
	top.anchor_right = 1.0
	top.offset_bottom = TOP_H
	top.add_theme_stylebox_override("panel", _box(PANEL_BG, Color("#3a3d4a"), 0, 0, 0, 2))
	battle_root.add_child(top)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	top.add_child(trow)
	header_label = _rich(0)
	header_label.custom_minimum_size = Vector2(380, 0)
	header_label.size_flags_horizontal = Control.SIZE_FILL
	trow.add_child(header_label)
	resource_label = _rich(0)
	resource_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(resource_label)
	research_btn = _bar_button("Research", 120)
	research_btn.toggle_mode = true
	research_btn.toggled.connect(func(on: bool) -> void:
		show_research = on
		_refresh())
	trow.add_child(research_btn)
	var rb := _bar_button("Restart", 100)
	rb.pressed.connect(func() -> void: _start(mode))
	trow.add_child(rb)
	var mb := _bar_button("Menu", 90)
	mb.pressed.connect(_show_menu)
	trow.add_child(mb)

	# ---- bottom bar: Log, hints/messages, CONFIRM/CANCEL while targeting, END TURN
	var bottom := PanelContainer.new()
	bottom.anchor_top = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -BOTTOM_H
	bottom.add_theme_stylebox_override("panel", _box(PANEL_BG, Color("#3a3d4a"), 0, 2, 0, 0))
	battle_root.add_child(bottom)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	bottom.add_child(brow)
	log_btn = _bar_button("Log & Roster", 140)
	log_btn.toggle_mode = true
	log_btn.toggled.connect(func(on: bool) -> void:
		log_panel.visible = on)
	brow.add_child(log_btn)
	toast_label = Label.new()
	toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 16)
	brow.add_child(toast_label)
	confirm_btn = _bar_button("CONFIRM", 140)
	confirm_btn.add_theme_color_override("font_color", Color("#ff6b78"))
	confirm_btn.pressed.connect(_confirm_attack)
	brow.add_child(confirm_btn)
	cancel_btn = _bar_button("CANCEL", 110)
	cancel_btn.pressed.connect(func() -> void:
		pending_attack = []
		_refresh())
	brow.add_child(cancel_btn)
	end_turn_btn = _bar_button("END TURN", 160)
	end_turn_btn.add_theme_font_size_override("font_size", 20)
	end_turn_btn.pressed.connect(_on_end_turn)
	brow.add_child(end_turn_btn)

	# ---- Log & Roster overlay (right side, opened from the bottom bar)
	log_panel = PanelContainer.new()
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -430
	log_panel.offset_top = TOP_H + 6
	log_panel.offset_bottom = -BOTTOM_H - 6
	log_panel.offset_right = -6
	log_panel.add_theme_stylebox_override("panel", _box(PANEL_BG, Color("#3a3d4a"), 2, 2, 2, 2))
	log_panel.visible = false
	battle_root.add_child(log_panel)
	var lv := VBoxContainer.new()
	log_panel.add_child(lv)
	reserve_label = _rich(0)
	lv.add_child(reserve_label)
	lv.add_child(HSeparator.new())
	log_label = _rich(200)
	log_label.scroll_following = true
	log_label.fit_content = false
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.add_theme_font_size_override("normal_font_size", 13)
	lv.add_child(log_label)

	# ---- the context popup: unit actions, node recruiting, enemy info, research
	popup = PanelContainer.new()
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.visible = false
	popup.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_close_popup())
	popup.add_theme_stylebox_override("panel", _box(PANEL_BG, ACCENT, 2, 2, 2, 2))
	battle_root.add_child(popup)
	popup_vbox = VBoxContainer.new()
	popup_vbox.add_theme_constant_override("separation", 6)
	popup.add_child(popup_vbox)
	var hrow := HBoxContainer.new()
	popup_vbox.add_child(hrow)
	info_label = _rich(0)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.custom_minimum_size = Vector2(POPUP_W - 80, 0)
	hrow.add_child(info_label)
	var xb := Button.new()
	xb.text = "X"
	xb.custom_minimum_size = Vector2(44, 44)
	xb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	xb.pressed.connect(_close_popup)
	hrow.add_child(xb)
	popup_scroll = ScrollContainer.new()
	popup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	popup_vbox.add_child(popup_scroll)
	actions_box = VBoxContainer.new()
	actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_box.add_theme_constant_override("separation", 5)
	popup_scroll.add_child(actions_box)


func _rich(min_h: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = min_h > 100
	r.custom_minimum_size = Vector2(0, min_h)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


func _box(bg: Color, border: Color, l: int, t: int, r: int, b: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = l
	sb.border_width_top = t
	sb.border_width_right = r
	sb.border_width_bottom = b
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _bar_button(text: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 52)
	b.add_theme_font_size_override("font_size", 17)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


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
	board._last_viewer = -1
	board.floaters.clear()
	show_research = false
	research_btn.set_pressed_no_signal(false)
	log_btn.set_pressed_no_signal(false)
	log_panel.visible = false
	pending_attack = []
	toast_msg = ""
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
	# Pass & Play privacy: close every popup, preview and the log before the device changes hands.
	log_btn.set_pressed_no_signal(false)
	log_panel.visible = false
	popup.visible = false
	board.floaters.clear()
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
		_close_popup()


func _close_popup() -> void:
	pending_attack = []
	show_research = false
	research_btn.set_pressed_no_signal(false)
	_clear_selection()
	_refresh()


func _on_board_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		_close_popup()
		return
	board.handle_input(ev)


# ------------------------------------------------------------------ clicks and commands

func _on_cell_clicked(cell: Vector2i) -> void:
	if game == null or game.is_over() or ai_running or handoff.visible:
		return
	_toast("")
	show_research = false
	research_btn.set_pressed_no_signal(false)
	var sel = game.get_unit(board.selected_uid)
	if sel != null and sel.owner == game.active:
		if board.reach.has(cell):
			pending_attack = []
			_apply(game.cmd_move(sel.id, cell))
			board.focus_cell = cell
			_refresh()
			return
		if target_uid.has(cell):
			# Attacks need a CONFIRM so a stray tap never starts a fight.
			pending_attack = [sel.id, int(target_uid[cell])]
			_refresh()
			return
	pending_attack = []
	if cell != board.focus_cell:
		recruit_pick = ""
		show_details = false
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


func _confirm_attack() -> void:
	if pending_attack.size() != 2:
		return
	var a: int = int(pending_attack[0])
	var t: int = int(pending_attack[1])
	pending_attack = []
	_attack(a, t)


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
	toast_msg = msg
	_update_hint()


func _update_hint() -> void:
	if toast_label == null:
		return
	if toast_msg != "":
		toast_label.text = toast_msg
		toast_label.add_theme_color_override("font_color", Color("#ff8a8a"))
		return
	toast_label.add_theme_color_override("font_color", TEXT_DIM)
	if game == null:
		toast_label.text = ""
		return
	if pending_attack.size() == 2:
		var a = game.get_unit(int(pending_attack[0]))
		var t = game.get_unit(int(pending_attack[1]))
		if a != null and t != null:
			var dmg: int = game.damage_preview(a, t)
			var back: String = ""
			if t.hp - dmg > 0 and game.can_retaliate(t, a):
				back = "  It hits back for -%d." % game.damage_preview(t, a)
			elif t.hp - dmg <= 0:
				back = "  This destroys it."
			toast_label.text = "PREVIEW: %s attacks %s for -%d.%s  Press CONFIRM." % [a.display_name, t.display_name, dmg, back]
			toast_label.add_theme_color_override("font_color", TEXT)
			return
	var sel = game.get_unit(board.selected_uid)
	if sel != null and sel.owner == game.active:
		toast_label.text = "Blue hexes: move.  Red hexes: attack.  Right-click or Esc closes the menu."
	elif game.in_bounds(board.focus_cell):
		var t2: String = game.terrain_at(board.focus_cell)
		var cover: int = game.rules.terrain_cover(t2)
		toast_label.text = "%s%s" % [t2.capitalize(), ("  (cover -%d damage)" % cover) if cover > 0 else ""]
	else:
		toast_label.text = "Click your unit for its actions. Click your node to recruit. Capture the enemy HQ to win."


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
	board.sync_hp()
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
	header_label.text = "[font_size=19][color=%s][b]%s - %s[/b][/color][/font_size]\nTurn %d%s" % [col, p.label, str(fac.get("name", "")), game.turn, "  (computer)" if p.is_ai else ""]
	resource_label.text = "[font_size=19][b]%s:[/b] [color=#e0b030]%d[/color][/font_size]\n(+%d next turn from nodes)" % [game.resource_label(game.active), p.resource, game.income_for(game.active)]
	end_turn_btn.disabled = ai_running or game.is_over()
	research_btn.disabled = ai_running or game.is_over()
	confirm_btn.visible = pending_attack.size() == 2
	cancel_btn.visible = pending_attack.size() == 2
	_update_hint()

	_fill_info()
	_fill_reserve()
	var all_lines: Array[String] = game.log_for(viewer())
	var lines: Array = all_lines.slice(maxi(0, all_lines.size() - 40))
	log_label.text = "[color=#9aa7c7]" + "\n".join(lines) + "[/color]"


func _fill_info() -> void:
	for ch in actions_box.get_children():
		ch.queue_free()
	popup.visible = false
	if ai_running or game.is_over():
		return
	var faction_col: Color = ACCENT if game.players[game.active].faction == "tera" else KAIJU_RED
	popup.add_theme_stylebox_override("panel", _box(PANEL_BG, faction_col, 2, 2, 2, 2))
	if show_research:
		_fill_research()
		_place_popup.call_deferred(Vector2i(-99, -99))
		return
	var cell: Vector2i = board.focus_cell
	if not game.in_bounds(cell):
		return
	var human: bool = not game.players[game.active].is_ai
	var sel = game.get_unit(board.selected_uid)
	var n = game.node_at(cell)
	var shown: bool = false
	info_label.text = ""
	if sel != null and sel.owner == game.active and human:
		info_label.text = _unit_header(sel)
		_fill_unit_actions(sel)
		shown = true
	else:
		# Read-only info for whatever the viewer can see here (enemy units never show hidden details).
		var txt: String = ""
		for u in game.units_at(cell):
			if game.is_visible_to(u, viewer()):
				txt += _unit_text(u) + "\n"
		if txt != "":
			info_label.text = txt.strip_edges()
			shown = true
	if n != null:
		if n.owner == game.active and not n.is_hq and human:
			if not shown:
				info_label.text = _node_header(n)
			else:
				_section(_node_header(n))
			_fill_node_recruit(n)
			shown = true
		elif not shown:
			info_label.text = _node_text(n).strip_edges()
			shown = true
		else:
			_section(_node_text(n))
	if shown:
		_place_popup.call_deferred(cell)


## Puts the popup at the battlefield edge away from the clicked hex, inside the battlefield,
## never covering the hex itself. A cell of (-99,-99) centers it (Research).
func _place_popup(cell: Vector2i) -> void:
	if not popup.visible and actions_box.get_child_count() == 0 and info_label.text == "":
		return
	popup.visible = true
	var area: Rect2 = board_holder.get_global_rect().grow(-8)
	var w: float = POPUP_W if cell != Vector2i(-99, -99) else 560.0
	# Give text its final width first, so wrapped labels report their real height.
	info_label.custom_minimum_size = Vector2(w - 80, 0)
	popup.size = Vector2(w, 0)
	var content_h: float = popup.get_combined_minimum_size().y + actions_box.get_combined_minimum_size().y
	var h: float = clampf(content_h, 120.0, minf(560.0, area.size.y))
	popup.size = Vector2(w, h)
	if popup.size.y > h + 1.0:
		# Wrapped text measures itself one frame late; size again once it has.
		await get_tree().process_frame
		content_h = popup.get_combined_minimum_size().y + actions_box.get_combined_minimum_size().y
		h = clampf(content_h, 120.0, minf(560.0, area.size.y))
		popup.size = Vector2(w, 0)
		popup.size = Vector2(w, h)
	popup_scroll.custom_minimum_size = Vector2(0, 0)
	var pos: Vector2
	if cell == Vector2i(-99, -99):
		pos = area.get_center() - popup.size * 0.5
	else:
		# Dock it to the far side of the battlefield from the clicked hex, level with it, so the
		# blue/red hexes around the unit stay visible and clickable.
		var gp: Vector2 = board.get_global_transform_with_canvas() * board.cell_center(cell)
		pos.x = area.end.x - w if gp.x < area.get_center().x else area.position.x
		pos.y = clampf(gp.y - h * 0.4, area.position.y, area.end.y - h)
	popup.global_position = pos


func _section(bb: String) -> void:
	actions_box.add_child(HSeparator.new())
	var r := _rich(0)
	r.text = bb.strip_edges()
	actions_box.add_child(r)


func _unit_header(u) -> String:
	var col: String = "#5fe0ff"
	var s: String = "[font_size=19][color=%s][b]%s[/b][/color][/font_size]\n" % [col, u.display_name]
	s += "[color=#62e6a2]HP %d/%d[/color]   ACTIONS %d/%d   %s\n" % [u.hp, u.max_hp, u.ap, u.actions, _layer_name(u.layer).to_upper()]
	if u.is_commander() and game.players[u.owner].faction == "tera":
		s += "Engineering tier %s\n" % game.tier_name(u.tier)
	if u.status == "upgrading":
		s += "[color=#e0b030]IN THE HANGAR: installing %s. Cannot move, attack or retaliate. Back in action in %d of its side's turns.[/color]\n" % [game.tier_name(u.status_target), game.upgrade_turns_left(u)]
	if show_details:
		s += "\n" + _unit_text(u)
	return s.strip_edges()


## The unit action list: Move, Attack, Land/Take off, Upgrade, Wait, Info. Actions a unit can never do
## are left out; ones it cannot do right now stay visible and say why.
func _fill_unit_actions(sel) -> void:
	var move_err: String = ""
	if sel.status == "upgrading":
		move_err = "In the hangar."
	elif sel.moves_made >= sel.max_moves:
		move_err = "Already moved this turn."
	elif sel.ap <= 0:
		move_err = "No actions left."
	_action_button("Move  (blue hexes)", move_err, func() -> void:
		_toast("Click a blue hex to move there."))
	var ts: Array = game.attack_targets(sel)
	if ts.is_empty():
		var atk_err: String = "No enemy in range."
		if sel.status == "upgrading":
			atk_err = "In the hangar."
		elif sel.attacks_made >= sel.max_attacks:
			atk_err = "Already attacked."
		elif sel.ap <= 0:
			atk_err = "No actions left."
		_action_button("Attack", atk_err, func() -> void: pass)
	for t in ts:
		var tid: int = t.id
		var dmg: int = game.damage_preview(sel, t)
		var back: String = ""
		if t.hp - dmg > 0 and game.can_retaliate(t, sel):
			back = ", hits back -%d" % game.damage_preview(t, sel)
		elif t.hp - dmg <= 0:
			back = ", destroys it"
		_action_button("Attack %s (%s): -%d%s" % [t.display_name, t.layer, dmg, back], "", func() -> void:
			pending_attack = [sel.id, tid]
			_refresh())
	_add_flight_buttons(sel)
	_add_upgrade_button(sel)
	_action_button("Wait (end this unit's actions)", "" if sel.ap > 0 else "No actions left.", func() -> void:
		_do(game.cmd_wait(sel.id)))
	_action_button("Hide info" if show_details else "Info", "", func() -> void:
		show_details = not show_details
		_refresh())


func _node_header(n) -> String:
	var bonus: int = game.research_income_bonus(n.owner, n.element)
	var used: bool = n.production_used_turn == game.turn
	return "[font_size=19][b]%s node[/b][/font_size]  (%s)\nYours. Pays %d%s per turn.  %s" % [n.element.capitalize(), n.id,
		game.rules.get_int(["economy", "node_income"], 3) + bonus, " (research +%d)" % bonus if bonus > 0 else "",
		"[color=#ff8a8a]Already produced this turn.[/color]" if used else ("[color=#ff8a8a]Contested: no production.[/color]" if game.is_contested(n) else "[color=#62e6a2]Ready to produce.[/color]")]


## Node recruit menu: Units / Commanders tabs, one row per option (picking a row never buys),
## then a RECRUIT or DEPLOY button at the bottom that runs the engine's own checks.
func _fill_node_recruit(n) -> void:
	var p = game.players[game.active]
	var res: String = game.resource_label(game.active)
	var tabs := HBoxContainer.new()
	for tab in ["units", "commanders"]:
		var tb := Button.new()
		tb.text = "Units" if tab == "units" else "Commanders"
		tb.toggle_mode = true
		tb.button_pressed = recruit_tab == tab
		tb.custom_minimum_size = Vector2(150, 48)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func() -> void:
			recruit_tab = tab
			recruit_pick = ""
			_refresh())
		tabs.add_child(tb)
	actions_box.add_child(tabs)
	var pick_err: String = "Pick a row first."
	var pick_cb: Callable = func() -> void: pass
	var pick_label: String = "RECRUIT"
	if recruit_tab == "units":
		for entry in game.rules.catalog_for(n.element, p.faction):
			var uid: String = str(entry["id"])
			var err: String = game.recruit_error(n.id, uid)
			var st: Dictionary = game.rules.support_stats(uid)
			var layer: String = game.rules.domain_layer(str(st.get("domain", "land")))
			if str(st.get("domain", "")) == "aquatic":
				layer = "dock"
			var tag: String = {"air": "AIR", "submerged": "SUBMERGED", "dock": "WATER (dock)"}.get(layer, "LAND")
			var txt: String = "%s   %d %s   %s\nHP %d  ATK %d  ARM %d  MOV %d  RNG %d  ACT %d\n%s" % [str(entry["name"]), int(entry["cost"]), res, tag,
				int(st.get("hp", 0)), int(st.get("attack", 0)), int(st.get("armor", 0)), int(st.get("move", 0)), int(st.get("range", 0)), int(st.get("actions", 2)),
				"Ready" if err == "" else err]
			_row_button(txt, str(st.get("asset", "")), recruit_pick == uid, err == "", func() -> void:
				recruit_pick = uid
				_refresh())
			if recruit_pick == uid:
				pick_err = err
				pick_label = "RECRUIT %s (%d %s)" % [str(entry["name"]), int(entry["cost"]), res]
				pick_cb = func() -> void:
					recruit_pick = ""
					_do(game.cmd_recruit(n.id, uid))
	else:
		var any: bool = false
		for sl in p.reserve:
			if sl["state"] != "reserved":
				continue
			any = true
			var sid: String = str(sl["id"])
			var err2: String = game.deploy_error(n.id, sid)
			var txt2: String = "%s   %d %s\n%s, %d DP, deploys at Earth or %s nodes\n%s" % [str(sl["name"]), int(sl["cost"]), res, str(sl["cls"]).capitalize(), int(sl["dp"]), str(sl["affinity"]).capitalize(), "Ready" if err2 == "" else err2]
			_row_button(txt2, "", recruit_pick == sid, err2 == "", func() -> void:
				recruit_pick = sid
				_refresh())
			if recruit_pick == sid:
				pick_err = err2
				pick_label = "DEPLOY %s (%d %s)" % [str(sl["name"]), int(sl["cost"]), res]
				pick_cb = func() -> void:
					recruit_pick = ""
					_do(game.cmd_deploy_reserve(n.id, sid))
		if not any:
			var l := Label.new()
			l.text = "No commanders left in reserve."
			l.add_theme_color_override("font_color", TEXT_DIM)
			actions_box.add_child(l)
		pick_label = pick_label.replace("RECRUIT", "DEPLOY")
	_action_button(pick_label, pick_err, pick_cb)


func _row_button(text: String, asset: String, picked: bool, ok: bool, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = picked
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 72)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", TEXT if ok else TEXT_DIM)
	b.add_theme_color_override("font_pressed_color", CYAN)
	var sb := _box(ROW_BG, CYAN if picked else Color("#3a3d4a"), 1, 1, 1, 1)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("pressed", sb)
	if asset != "" and ResourceLoader.exists("res://" + asset):
		b.icon = load("res://" + asset)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 56)
	b.pressed.connect(cb)
	actions_box.add_child(b)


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
	var turns: int = game.rules.get_int(["evolution", "tera_install_turns"], 1)
	_action_button("Upgrade to %s in the HQ hangar (%d %s)" % [game.tier_name(to_tier), game.upgrade_cost(to_tier), game.resource_label(sel.owner)],
		game.upgrade_error(sel.id), func() -> void: _do(game.cmd_upgrade(sel.id)))
	var b: Dictionary = game.rules.get_value(["evolution", "tera_tier_bonus"], [])[to_tier]
	var a: Dictionary = game.rules.get_value(["evolution", "tera_tier_bonus"], [])[sel.tier]
	var info := Label.new()
	info.text = "   Now: this mech's turn ends. Your next %s: it sits in the hangar. The turn after: it rolls out and can act.\n   HP %d/%d -> %d/%d (damage taken is kept), ATK %d -> %d, ARM %d -> %d" % [
		"turn" if turns == 1 else "%d turns" % turns,
		sel.hp, sel.max_hp, sel.hp + int(b.get("hp", 0)) - int(a.get("hp", 0)), sel.max_hp + int(b.get("hp", 0)) - int(a.get("hp", 0)),
		sel.attack, sel.attack + int(b.get("attack", 0)) - int(a.get("attack", 0)), sel.armor, sel.armor + int(b.get("armor", 0)) - int(a.get("armor", 0))]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	actions_box.add_child(info)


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


func _action_button(text: String, err: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = err != ""
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	actions_box.add_child(b)
	if err != "":
		var l := Label.new()
		l.text = "   " + err
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color("#ffd37a"))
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

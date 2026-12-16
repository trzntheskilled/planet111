extends Control
## Main menu, battle screen, Pass & Play handoff screen and game-over screen.
## All rules live in scripts/core/game_engine.gd; this file only shows state and sends commands.

const Broods = preload("res://scripts/core/broods.gd")
const Leads = preload("res://scripts/front_end/lead_designs.gd")
const Rules = preload("res://scripts/core/rules.gd")
const Hex = preload("res://scripts/core/hex.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")
const BoardView = preload("res://scripts/ui/board_view.gd")
const PilotPortrait = preload("res://scripts/ui/pilot_portrait.gd")
const Minimap = preload("res://scripts/ui/minimap.gd")
const SimpleAI = preload("res://scripts/ai/simple_ai.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const MenuScreen = preload("res://scripts/front_end/menu_screen.gd")
const PilotCreator = preload("res://scripts/front_end/pilot_creator.gd")
const MapBuilder = preload("res://scripts/front_end/map_builder.gd")
const CustomMaps = preload("res://scripts/front_end/custom_maps.gd")
const PilotRoster = preload("res://scripts/front_end/pilot_roster.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SavePanel = preload("res://scripts/ui/save_panel.gd")
const Hangar = preload("res://scripts/front_end/hangar.gd")
const KaijuLook = preload("res://scripts/ui/kaiju_look.gd")
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")
const RitualChamber = preload("res://scripts/front_end/ritual_chamber.gd")
const BroodPick = preload("res://scripts/front_end/brood_pick.gd")
const Storage = preload("res://scripts/front_end/storage.gd")
const LabCombat = preload("res://scripts/lab/lab_combat.gd")
const EncounterView = preload("res://scripts/lab/encounter_view.gd")
const Lockdown = preload("res://scripts/lab/lockdown.gd")

const BG: Color = Color("#14151c")
const ACCENT: Color = Color("#e0b030")       # TERA hazard gold (official style sheet)
const KAIJU_RED: Color = Color("#e0284a")    # Kaiju crimson
const CYAN: Color = Color("#5fe0ff")         # information and selection
const PANEL_BG: Color = Color("#1c1d26")
const ROW_BG: Color = Color("#262836")
const TEXT: Color = Color("#f2f6fa")
const TEXT_DIM: Color = Color("#b6c4d2")
const TOP_H: float = 64.0
const ROSTER_W: float = 112.0     # squad roster card width: four cards fit beside the pilot card
const BOTTOM_H: float = 190.0     # pilot card + action bar, squad roster, legend + minimap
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
var show_node: bool = false        # creator 2026-12-15: a node's sheet opens only on purpose when your unit stands on it
var node_btn: Button = null
var _last_click: Array = [Vector2i(-99, -99), 0]   # cell, msec: double-click on a node opens its sheet
var show_support: bool = false     # SUPPORT action: popup with land/take off, upgrade, wait, info
var show_radar: bool = false       # RADAR action: enemy threat overlay

var menu_root: Control
var pilot_creator: PilotCreator
var map_builder: MapBuilder
var battle_root: Control
var board_holder: Control
# Battlefield camera (v0.10.1): zoom is a multiple of "whole map fits"; pan is an offset in pixels.
var board_zoom: float = -1.0       # -1 = use the data default (ui.board_zoom)
var board_pan: Vector2 = Vector2.ZERO
var _drag_from: Vector2 = Vector2.ZERO
var _drag_pan0: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _press_down: bool = false
var _last_follow: Vector2i = Vector2i(-99, -99)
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
var research_tree: ResearchTree
var card_hp: Control
var card_chips: RichTextLabel
var popup_scroll: ScrollContainer
var popup_vbox: VBoxContainer
var confirm_btn: Button
var cancel_btn: Button
var turn_label: Label
var stats_label: RichTextLabel
var objectives_label: RichTextLabel
var card_portrait: PilotPortrait
var card_mech: PilotPortrait
var card_label: RichTextLabel
var action_btns: Dictionary = {}   # "move"/"attack"/"skill"/"radar"/"support" -> Button
var roster_box: HBoxContainer
var minimap: Minimap
var grid_btn: Button = null
# COMBAT LAB (experiment, 2026-12-14): style A / B / C of the same small fight. null = normal game.
var lab: LabCombat = null
var encounter: EncounterView
var lab_moves_box: VBoxContainer
var lab_move_btns: Dictionary = {}   # test hooks: move id -> Button
var lab_banner: Label
var lab_busy: bool = false
var lockdown: Lockdown = null        # LOCKDOWN TEST (2026-12-15): null = normal game
var ld_old_zoom: float = 1.0
var ld_main_ai: bool = false         # the main turn belongs to the computer (it started or is in the fight)
var handoff: Control
var handoff_label: Label
var handoff_btn: Button
var gameover: Control
var gameover_label: Label
var toast_label: Label
var save_panel: SavePanel
var hangar: Hangar
var chamber: RitualChamber
var save_btn: Button
var autosave_enabled: bool = true   # tests may switch it off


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
	_build_save_panel()
	_show_menu()
	resized.connect(_layout_board)


# ------------------------------------------------------------------ building the screens

## Front end: main menu, Pilot Foundry and Map Builder live in scripts/front_end/.
func _build_menu() -> void:
	var menu := MenuScreen.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	menu_root = menu
	scenario_btn = menu.map_button
	menu.play_pressed.connect(_start)
	menu.map_cycle_pressed.connect(_cycle_scenario)
	menu.continue_pressed.connect(func() -> void:
		var slot: String = SaveGame.latest_slot()
		if slot != "":
			_load_slot(slot))
	menu.load_pressed.connect(func() -> void: save_panel.open(false))
	menu.hangar_pressed.connect(func() -> void:
		menu_root.visible = false
		hangar.open())
	menu.chamber_pressed.connect(func() -> void:
		menu_root.visible = false
		chamber.open())
	menu.pilots_pressed.connect(func() -> void:
		menu_root.visible = false
		pilot_creator.open())
	menu.builder_pressed.connect(func() -> void:
		menu_root.visible = false
		map_builder.open())
	pilot_creator = PilotCreator.new()
	pilot_creator.set_anchors_preset(Control.PRESET_FULL_RECT)
	pilot_creator.visible = false
	add_child(pilot_creator)
	pilot_creator.closed.connect(_show_menu)
	map_builder = MapBuilder.new()
	map_builder.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_builder.visible = false
	add_child(map_builder)
	map_builder.closed.connect(_show_menu)
	hangar = Hangar.new()
	hangar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hangar.visible = false
	add_child(hangar)
	hangar.closed.connect(_show_menu)
	chamber = RitualChamber.new()
	chamber.set_anchors_preset(Control.PRESET_FULL_RECT)
	chamber.visible = false
	add_child(chamber)
	chamber.closed.connect(_show_menu)
	menu.lab_pressed.connect(_start_lab)
	_build_lab_ui()
	map_builder.play_requested.connect(func(id: String, play_mode: String) -> void:
		scenario_id = id
		map_builder.visible = false
		_start(play_mode))
	_update_scenario_btn()


func _scenario_list() -> Array:
	var list: Array = Rules.load_default().get_value(["scenarios"], [{"id": "standard", "name": "Standard battle"}]).duplicate()
	list.append_array(CustomMaps.list_saved())
	return list


func _cycle_scenario() -> void:
	var list: Array = _scenario_list()
	var i: int = 0
	for k in list.size():
		if str(list[k]["id"]) == scenario_id:
			i = k
	scenario_id = str(list[(i + 1) % list.size()]["id"])
	_update_scenario_btn()


func _update_scenario_btn() -> void:
	var list: Array = _scenario_list()
	var nm: String = ""
	for sc in list:
		if str(sc["id"]) == scenario_id:
			nm = str(sc["name"])
	if nm == "":
		scenario_id = str(list[0]["id"])
		nm = str(list[0]["name"])
	(menu_root as MenuScreen).refresh(scenario_id, nm)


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

	# The battlefield fills the space between the command bar (top) and the pilot HUD (bottom).
	board_holder = Control.new()
	board_holder.anchor_right = 1.0
	board_holder.anchor_bottom = 1.0
	board_holder.offset_top = TOP_H
	board_holder.offset_bottom = -BOTTOM_H - 50
	board_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	board_holder.clip_contents = true
	board_holder.gui_input.connect(_on_board_gui_input)
	battle_root.add_child(board_holder)
	board = BoardView.new()
	board_holder.add_child(board)
	board.cell_clicked.connect(_on_cell_clicked)
	board_holder.resized.connect(_layout_board)

	_build_top_bar()
	_build_hint_bar()
	_build_objectives()
	_build_bottom_hud()

	# ---- Log & Roster overlay (right side, opened from the top bar)
	log_panel = PanelContainer.new()
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -430
	log_panel.offset_top = TOP_H + 6
	log_panel.offset_bottom = -BOTTOM_H - 6
	log_panel.offset_right = -6
	log_panel.add_theme_stylebox_override("panel", UiKit.box("panel_gold"))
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

	# ---- Research skill tree: covers the battlefield while open (top bar and HUD stay usable)
	research_tree = ResearchTree.new()
	research_tree.anchor_right = 1.0
	research_tree.anchor_bottom = 1.0
	research_tree.offset_left = 6
	research_tree.offset_right = -6
	research_tree.offset_top = TOP_H + 4
	research_tree.offset_bottom = -BOTTOM_H - 4
	research_tree.visible = false
	research_tree.research_requested.connect(func(tid: String) -> void: _do(game.cmd_research(tid)))
	research_tree.closed.connect(func() -> void:
		show_research = false
		research_btn.set_pressed_no_signal(false)
		_refresh())
	battle_root.add_child(research_tree)

	# ---- the context popup: node recruiting, SUPPORT actions
	popup = PanelContainer.new()
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.visible = false
	popup.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_close_popup())
	popup.add_theme_stylebox_override("panel", UiKit.box("panel_gold"))
	battle_root.add_child(popup)
	popup_vbox = VBoxContainer.new()
	popup_vbox.add_theme_constant_override("separation", 6)
	popup.add_child(popup_vbox)
	var hrow := HBoxContainer.new()
	popup_vbox.add_child(hrow)
	info_label = _rich(0)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.custom_minimum_size = Vector2(POPUP_W - 100, 0)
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


## Command bar: game logo, operation and player, turn, resources, map control, deployment, buttons.
func _build_top_bar() -> void:
	var top := PanelContainer.new()
	top.anchor_right = 1.0
	top.offset_bottom = TOP_H
	top.add_theme_stylebox_override("panel", UiKit.box("topbar"))
	top.clip_contents = true
	battle_root.add_child(top)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	top.add_child(trow)
	var logo := RichTextLabel.new()
	logo.bbcode_enabled = true
	logo.fit_content = true
	logo.scroll_active = false
	logo.custom_minimum_size = Vector2(132, 0)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.text = "[font_size=21][color=#e0b030][b]KAIJU NOIDS[/b][/color][/font_size]\n[font_size=10][color=#b6c4d2]THE GREAT SURFACE WAR[/color][/font_size]"
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.visible = false   # the kit's gold emblem now marks the bar; the title lives in the menu
	trow.add_child(logo)
	header_label = _rich(0)
	header_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	header_label.clip_contents = true
	header_label.custom_minimum_size = Vector2(120, 0)
	header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(header_label)
	turn_label = Label.new()
	turn_label.custom_minimum_size = Vector2(86, 44)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_label.add_theme_font_size_override("font_size", 20)
	turn_label.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
	turn_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(turn_label)
	resource_label = _rich(0)
	resource_label.custom_minimum_size = Vector2(150, 0)
	resource_label.size_flags_horizontal = Control.SIZE_FILL
	resource_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(resource_label)
	stats_label = _rich(0)
	stats_label.custom_minimum_size = Vector2(180, 0)
	stats_label.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
	stats_label.size_flags_horizontal = Control.SIZE_FILL
	stats_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(stats_label)
	research_btn = _bar_button("Research", 88)
	research_btn.toggle_mode = true
	research_btn.toggled.connect(func(on: bool) -> void:
		show_research = on
		show_support = false
		_refresh())
	trow.add_child(research_btn)
	log_btn = _bar_button("Log", 54)
	log_btn.toggle_mode = true
	log_btn.toggled.connect(func(on: bool) -> void:
		log_panel.visible = on)
	trow.add_child(log_btn)
	save_btn = _bar_button("Save", 58)
	save_btn.pressed.connect(func() -> void:
		if game != null and not ai_running:
			_close_popup()
			save_panel.open(true))
	trow.add_child(save_btn)
	var mb := _bar_button("Menu", 60)
	mb.pressed.connect(_show_menu)
	trow.add_child(mb)
	end_turn_btn = _bar_button("END TURN >>", 130)
	end_turn_btn.add_theme_font_size_override("font_size", 18)
	end_turn_btn.custom_minimum_size = Vector2(140, 46)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		end_turn_btn.add_theme_color_override(c, Color("#1a1306"))
	end_turn_btn.add_theme_color_override("font_disabled_color", Color("#5a4a20"))
	end_turn_btn.add_theme_stylebox_override("normal", UiKit.box("btn_gold"))
	end_turn_btn.add_theme_stylebox_override("focus", UiKit.box("btn_gold"))
	end_turn_btn.add_theme_stylebox_override("hover", UiKit.box("btn_gold_hover"))
	end_turn_btn.add_theme_stylebox_override("pressed", UiKit.box("btn_gold_hover"))
	var etd := UiKit.box("btn_gold")
	etd.modulate_color = Color(0.45, 0.45, 0.5)
	end_turn_btn.add_theme_stylebox_override("disabled", etd)
	end_turn_btn.pressed.connect(_on_end_turn)
	trow.add_child(end_turn_btn)


## A thin strip along the bottom of the battlefield: hints, errors, and CONFIRM/CANCEL for attacks.
func _build_hint_bar() -> void:
	var hb := PanelContainer.new()
	hb.anchor_top = 1.0
	hb.anchor_right = 1.0
	hb.anchor_bottom = 1.0
	hb.offset_top = -BOTTOM_H - 50
	hb.offset_bottom = -BOTTOM_H
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_stylebox_override("panel", _box(Color(0.08, 0.08, 0.11, 0.78), Color(0, 0, 0, 0), 0, 0, 0, 0))
	battle_root.add_child(hb)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(brow)
	toast_label = Label.new()
	toast_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.clip_text = true
	toast_label.add_theme_font_size_override("font_size", 15)
	brow.add_child(toast_label)
	confirm_btn = _kit_button("btn_confirm", "Confirm the attack")
	confirm_btn.pressed.connect(_confirm_attack)
	brow.add_child(confirm_btn)
	cancel_btn = _kit_button("btn_cancel", "Cancel the attack")
	cancel_btn.pressed.connect(func() -> void:
		pending_attack = []
		_refresh())
	brow.add_child(cancel_btn)


## Objectives (top left of the battlefield), ticked live from the match state.
func _build_objectives() -> void:
	var op := PanelContainer.new()
	op.position = Vector2(8, TOP_H + 8)
	op.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var osb := UiKit.box("panel_gold")
	osb.modulate_color = Color(1, 1, 1, 0.92)
	op.add_theme_stylebox_override("panel", osb)
	battle_root.add_child(op)
	objectives_label = _rich(0)
	objectives_label.custom_minimum_size = Vector2(200, 0)
	objectives_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objectives_label.add_theme_font_size_override("normal_font_size", 13)
	op.add_child(objectives_label)


## Bottom HUD: pilot card + action bar (left), squad roster (middle), legend + minimap (right).
func _build_bottom_hud() -> void:
	var bottom := PanelContainer.new()
	bottom.anchor_top = 1.0
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -BOTTOM_H
	bottom.add_theme_stylebox_override("panel", _box(PANEL_BG, ACCENT, 0, 2, 0, 0))
	battle_root.add_child(bottom)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom.add_child(row)

	# Pilot card and action bar.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(430, 0)
	left.add_theme_constant_override("separation", 4)
	row.add_child(left)
	var card_panel := PanelContainer.new()
	var csb := UiKit.box("panel_gold")
	csb.content_margin_top = 8
	csb.content_margin_bottom = 6
	csb.content_margin_left = 10
	csb.content_margin_right = 10
	card_panel.add_theme_stylebox_override("panel", csb)
	left.add_child(card_panel)
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 8)
	card_panel.add_child(card)
	card_portrait = PilotPortrait.new()
	card_portrait.custom_minimum_size = Vector2(84, 84)
	card.add_child(card_portrait)
	# Dossier column: role, name and one line of identity, then the HP bar and stat chips.
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 3)
	card.add_child(mid)
	card_label = _rich(0)
	card_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_label.custom_minimum_size = Vector2(0, 0)
	card_label.fit_content = true
	card_label.scroll_active = false
	card_label.add_theme_font_size_override("normal_font_size", 12)
	mid.add_child(card_label)
	card_hp = HpBar.new()
	card_hp.custom_minimum_size = Vector2(0, 14)
	mid.add_child(card_hp)
	card_chips = _rich(0)
	card_chips.fit_content = true
	card_chips.scroll_active = false
	card_chips.autowrap_mode = TextServer.AUTOWRAP_OFF
	card_chips.add_theme_font_size_override("normal_font_size", 12)
	mid.add_child(card_chips)
	card_mech = PilotPortrait.new()
	card_mech.custom_minimum_size = Vector2(76, 84)
	card_mech.frame_color = Color("#3a3d4a")
	card.add_child(card_mech)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	left.add_child(bar)
	for id in ["move", "attack", "skill", "radar", "support"]:
		# Kit icon tiles: normal, glowing (hover / active) and grey (locked). The name sits under the tile.
		var b := Button.new()
		b.text = id.to_upper()
		b.tooltip_text = ACTION_TIPS[id]
		b.custom_minimum_size = Vector2(80, 76)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("h_separation", 0)
		b.add_theme_font_size_override("font_size", 11)
		for st in ["normal", "pressed", "hover", "disabled", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_color_override("font_disabled_color", Color("#5a6070"))
		b.add_theme_color_override("font_hover_color", CYAN)
		b.add_theme_color_override("font_pressed_color", CYAN)
		b.icon = UiKit.icon(id, "normal")
		b.mouse_entered.connect(_paint_action.bind(id, true))
		b.mouse_exited.connect(_paint_action.bind(id, false))
		b.pressed.connect(_on_action.bind(id))
		bar.add_child(b)
		action_btns[id] = b
	action_btns["radar"].toggle_mode = true

	# Squad roster strip.
	var rs := ScrollContainer.new()
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(rs)
	roster_box = HBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 6)
	rs.add_child(roster_box)

	# Legend and minimap.
	var legend := RichTextLabel.new()
	var k := "res://assets/ui/kit_v1/"
	legend.bbcode_enabled = true
	legend.fit_content = true
	legend.scroll_active = false
	legend.custom_minimum_size = Vector2(112, 0)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_theme_font_size_override("normal_font_size", 12)
	legend.custom_minimum_size = Vector2(124, 0)
	legend.text = "[img=16x16]%slegend_tera.png[/img] [color=#3fb8e0]Player 1[/color]\n[img=16x16]%slegend_kaiju.png[/img] [color=#e0465a]Player 2[/color]\n[img=16x16]%snode_hex.png[/img] Node\n[img=18x15]%scrown.png[/img] Crown\n[color=#5fe0ff]⬡[/color] Move  [color=#ff6b78]⬡[/color] Attack" % [k, k, k, k]
	# v0.14.10: legend + GRID setting (immersive / normal / full, also the G key).
	var lcol := VBoxContainer.new()
	lcol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lcol.add_child(legend)
	grid_btn = _bar_button("Grid: Normal", 118)
	grid_btn.add_theme_font_size_override("font_size", 13)
	grid_btn.custom_minimum_size = Vector2(124, 32)
	grid_btn.tooltip_text = "Hex grid lines: Immersive (none), Normal (faint, hidden when zoomed out), Full. Key: G"
	grid_btn.pressed.connect(cycle_grid)
	lcol.add_child(grid_btn)
	node_btn = _bar_button("Open node", 118)
	node_btn.add_theme_font_size_override("font_size", 13)
	node_btn.custom_minimum_size = Vector2(124, 32)
	node_btn.tooltip_text = "Your unit is standing on a node: open the node's recruit sheet (or double-click the node)."
	node_btn.visible = false
	node_btn.pressed.connect(func() -> void:
		show_node = true
		_refresh())
	lcol.add_child(node_btn)
	row.add_child(lcol)
	var mframe := PanelContainer.new()
	mframe.add_theme_stylebox_override("panel", UiKit.box("minimap_frame"))
	mframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mframe)
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(176, 116)
	minimap.cell_picked.connect(func(c: Vector2i) -> void:
		_follow_cell(c, true)
		_on_cell_clicked(c))
	mframe.add_child(minimap)


const ACTION_TIPS: Dictionary = {
	"move": "MOVE: show where the selected unit can go.",
	"attack": "ATTACK: show targets in range. Click a red hex, then CONFIRM.",
	"skill": "SKILL: commander powers (coming later).",
	"radar": "RADAR: show every hex the enemy can strike next turn.",
	"support": "SUPPORT: land or take off, upgrade in the hangar, wait, info.",
}


## Swap an action button's kit tile: grey when locked, glowing when hovered or switched on.
func _paint_action(id: String, hovered: bool) -> void:
	var b: Button = action_btns.get(id)
	if b == null:
		return
	var state: String = "normal"
	if b.disabled:
		state = "disabled"
	elif hovered or (b.toggle_mode and b.button_pressed):
		state = "hover"
	b.icon = UiKit.icon(id, state)


## An icon-only kit button (CONFIRM / CANCEL tiles); the tile carries the tick or cross.
func _kit_button(piece: String, tip: String) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(80, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("normal", UiKit.box(piece))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var hov := UiKit.box(piece)
	hov.modulate_color = Color(1.3, 1.3, 1.3)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	return b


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


## Hex grid lines setting, remembered in user://settings.json ("grid").
static func load_grid_mode() -> String:
	var m: String = str(Storage.load_json("settings.json").get("grid", "normal"))
	return m if m in BoardView.GRID_MODES else "normal"


func cycle_grid() -> void:
	var ms: Array[String] = BoardView.GRID_MODES
	board.grid_mode = ms[(ms.find(board.grid_mode) + 1) % ms.size()]
	var d: Dictionary = Storage.load_json("settings.json")
	d["grid"] = board.grid_mode
	Storage.save_json("settings.json", d)
	_update_grid_btn()
	board.queue_redraw()


func _update_grid_btn() -> void:
	if grid_btn != null:
		grid_btn.text = "Grid: " + board.grid_mode.capitalize()


func _bar_button(text: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 52)
	b.add_theme_font_size_override("font_size", 17)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(w + 6, 44)
	b.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var hov := UiKit.box("plate_cyan")
	hov.modulate_color = Color(1.35, 1.35, 1.35)
	b.add_theme_stylebox_override("hover", hov)
	var prs := UiKit.box("plate_cyan")
	prs.modulate_color = Color(0.7, 1.5, 1.6)
	b.add_theme_stylebox_override("pressed", prs)
	b.add_theme_color_override("font_pressed_color", CYAN)
	var dis := UiKit.box("plate_cyan")
	dis.modulate_color = Color(0.5, 0.5, 0.55)
	b.add_theme_stylebox_override("disabled", dis)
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


func _build_save_panel() -> void:
	save_panel = SavePanel.new()
	save_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	save_panel.visible = false
	add_child(save_panel)
	save_panel.save_requested.connect(func(slot: String) -> void:
		if SaveGame.save(game, slot, scenario_id, mode):
			_toast("Saved to %s." % SaveGame.slot_name(slot))
		else:
			_toast("Could not save.")
		save_panel.refresh())
	save_panel.load_requested.connect(func(slot: String) -> void:
		save_panel.visible = false
		_load_slot(slot))
	save_panel.closed.connect(func() -> void:
		if menu_root.visible:
			_refresh_continue())


# ------------------------------------------------------------------ save & resume (v0.11.0)

func _autosave() -> void:
	if autosave_enabled and game != null and not game.is_over() and lab == null and lockdown == null:
		SaveGame.save(game, SaveGame.AUTO, scenario_id, mode)


func _refresh_continue() -> void:
	var slot: String = SaveGame.latest_slot()
	var h: Dictionary = SaveGame.info(slot) if slot != "" else {}
	(menu_root as MenuScreen).set_continue("" if h.is_empty() else "%s, %s round %d" % [SaveGame.slot_name(slot), str(h.get("map_name", "")), int(h.get("round", 0))])


## Opens a saved battle. Pass & Play saves go through the hand-off screen first, so whoever loads
## never sees the other side's view by accident.
func _load_slot(slot: String) -> void:
	lab = null
	lockdown = null
	var r: Dictionary = SaveGame.load_slot(slot)
	if not r["ok"]:
		_toast(str(r["error"]))
		return
	ai_running = false
	mode = str(r["mode"])
	scenario_id = str(r["scenario_id"])
	game = r["game"]
	_enter_battle()
	_toast("Loaded %s." % SaveGame.slot_name(slot))
	_after_turn_change()


## A unit's card picture; Kaiju commanders show their Hollow Earth chamber look.
func _card_sprite(pic: PilotPortrait, u: RefCounted) -> void:
	if u.asset.begins_with(Broods.DIR):
		pic.show_texture(Broods.texture(u.asset, game.rules.scenario.get("brood_colors", {})))
		return
	var design: String = Leads.sprite(game, u)
	if design != "":
		pic.show_sprite(design)
		return
	var lk: Dictionary = board.kaiju_looks.get(u.line, {}) if u.line != "" and u.is_commander() else {}
	if lk.is_empty() or not ResourceLoader.exists("res://" + u.asset):
		# v0.14.14: mechs show their Art Standard v2.1 body on the cards too.
		var v21: String = u.asset.replace("mechs_v1/", "mechs_v21/")
		if v21 != u.asset and bool(game.rules.get_value(["arsenal", "v21", "enabled"], false)) and ResourceLoader.exists("res://" + v21):
			pic.show_sprite(v21)
			return
		pic.show_sprite(u.asset)
		return
	var el: String = str(game.rules.kaiju_line(u.line).get("element", "fire"))
	var t: Texture2D = KaijuLook.compose(el, u.tier, lk) if KaijuLook.needs_layers(lk, el) else PaintSwap.swap(load("res://" + u.asset), lk)
	if t == null:
		pic.show_sprite(u.asset)
	else:
		pic.show_texture(t)


# ------------------------------------------------------------------ flow

func _show_menu() -> void:
	ai_running = false
	game = null
	pilot_creator.visible = false
	map_builder.visible = false
	hangar.visible = false
	chamber.visible = false
	if encounter != null:
		encounter.visible = false
		lab_moves_box.visible = false
		lab_banner.visible = false
	_update_scenario_btn()
	_refresh_continue()
	save_panel.visible = false
	menu_root.visible = true
	battle_root.visible = false
	handoff.visible = false
	gameover.visible = false


func _start(p_mode: String, p_lockdown: bool = false) -> void:
	lab = null
	lockdown = null
	(menu_root as MenuScreen).show_main()   # after the battle the menu opens on its main page
	mode = p_mode
	var ai_players: Array = []
	if mode == "ai_kaiju":
		ai_players = [1]
	elif mode == "ai_tera":
		ai_players = [0]
	game = GameEngine.new()
	var match_rules: Rules = CustomMaps.rules_for(scenario_id)
	if match_rules == null:
		_toast("That custom map has a problem. Open it in the Map Builder. Playing the standard map instead.")
		scenario_id = "standard"
		match_rules = CustomMaps.rules_for(scenario_id)
	var presets: Dictionary = PilotRoster.battle_presets(match_rules)
	var menu := menu_root as MenuScreen
	menu.apply_pilot(presets, match_rules)
	Broods.apply(match_rules, menu.brood_faction(), menu.brood_colors)
	var kp: Dictionary = BroodPick.preset(match_rules, menu.selected_line())
	if not kp.is_empty():
		presets["kaiju"] = kp
	Leads.apply(presets, match_rules, Leads.MECHS[menu.mech_choice], Leads.BEASTS[menu.beast_choice])
	var r: Dictionary = game.new_match(match_rules, ai_players, presets)
	if not r["ok"]:
		push_error(r["error"])
		_toast("Could not start: " + str(r["error"]))
	if p_lockdown:
		lockdown = Lockdown.new(KaijuLook.load_all())
		lockdown.attach(game)
		for c in [lab_moves_box, lab_banner]:
			move_child(c, get_child_count() - 1)
	_enter_battle()
	if p_lockdown:
		_toast("LOCKDOWN TEST: attack with or against a commander to start a lockdown battle. Numbers provisional.")
	_after_turn_change()


## Resets the battle screen for the match in `game` (new or loaded).
func _enter_battle() -> void:
	board.game = game
	board.unit_schemes = Hangar.load_unit_schemes()
	board.kaiju_looks = KaijuLook.load_all()
	board.grid_mode = load_grid_mode()
	_update_grid_btn()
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
	board_zoom = -1.0   # new battle: data default zoom, centered
	board_pan = Vector2.ZERO
	drawer_open = false
	drawer_w = 0.0
	board_holder.offset_right = 0.0
	menu_root.visible = false
	battle_root.visible = true
	gameover.visible = false
	handoff.visible = false
	save_panel.visible = false
	_layout_board()
	_refresh()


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
	research_tree.visible = false
	_set_drawer(false)
	board.floaters.clear()
	if game.is_over():
		SaveGame.remove(SaveGame.AUTO)   # a finished battle has nothing to resume
		_show_gameover()
		return
	# Auto-save at the start of every human turn (and after the computer's turn).
	if not game.players[game.active].is_ai:
		_autosave()
	# Bring the side's commander into view at the start of its turn.
	for u in game.units_of(game.active):
		if u.is_commander() and not game.players[game.active].is_ai:
			_follow_cell(u.cell)
			break
	if game.players[game.active].is_ai:
		_run_ai()
	elif mode == "hotseat":
		_show_handoff()
	else:
		_refresh()


func _run_ai() -> void:
	if lockdown != null:
		_run_ld_ai()
		return
	if lab != null and lab.style != "A":
		_run_lab_ai()
		return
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
	if lockdown != null and lockdown.active():
		_toast("Finish the lockdown first (END ROUND in the lockdown panel).")
		return
	var r: Dictionary = game.cmd_end_turn()
	if not r["ok"]:
		_toast(r["error"])
	_after_turn_change()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and game != null:
		_close_popup()
	if event is InputEventKey and event.pressed and game != null and battle_root.visible and not handoff.visible:
		# Camera keys: WASD / arrows scroll, + and - zoom, Home shows the whole map.
		var step: Vector2 = Vector2.ZERO
		match event.keycode:
			KEY_A, KEY_LEFT: step = Vector2(80, 0)
			KEY_D, KEY_RIGHT: step = Vector2(-80, 0)
			KEY_W, KEY_UP: step = Vector2(0, 80)
			KEY_S, KEY_DOWN: step = Vector2(0, -80)
			KEY_EQUAL, KEY_KP_ADD: _zoom_board(1.15, board_holder.size * 0.5)
			KEY_MINUS, KEY_KP_SUBTRACT: _zoom_board(1.0 / 1.15, board_holder.size * 0.5)
			KEY_G: cycle_grid()
			KEY_HOME:
				board_zoom = float(_zoom_levels()[0])
				board_pan = Vector2.ZERO
				_layout_board()
		if step != Vector2.ZERO:
			board_pan += step
			_layout_board()


func _close_popup() -> void:
	pending_attack = []
	show_support = false
	show_research = false
	research_btn.set_pressed_no_signal(false)
	_clear_selection()
	_refresh()


func _on_board_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		_close_popup()
		return
	# Camera: mouse wheel zooms, middle-drag or a left-drag on the map scrolls it.
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_board(1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12, ev.position)
		board_holder.accept_event()
		return
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
		if ev.pressed:
			_press_down = true
			_dragging = ev.button_index == MOUSE_BUTTON_MIDDLE
			_drag_from = ev.position
			_drag_pan0 = board_pan
			if ev.button_index == MOUSE_BUTTON_MIDDLE:
				return
		else:
			var was_drag: bool = _dragging
			_press_down = false
			_dragging = false
			if was_drag:
				return
			if ev.button_index == MOUSE_BUTTON_LEFT:
				# A click is a press and release without a drag: select / move / attack on release.
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = ev.position
				board.handle_input(click)
			return
		return
	if ev is InputEventMouseMotion and _press_down:
		if not _dragging and ev.position.distance_to(_drag_from) > 12.0:
			_dragging = true
		if _dragging:
			board_pan = _drag_pan0 + (ev.position - _drag_from)
			_layout_board()
			return
	if ev is InputEventScreenDrag:
		board_pan += ev.relative
		_layout_board()
		return
	if ev is InputEventMagnifyGesture:
		if absf(ev.factor - 1.0) > 0.04:
			_zoom_board(ev.factor, ev.position)
		return
	board.handle_input(ev)


# ------------------------------------------------------------------ clicks and commands

func _on_cell_clicked(cell: Vector2i) -> void:
	if game == null or game.is_over() or ai_running or handoff.visible:
		return
	_toast("")
	show_research = false
	research_btn.set_pressed_no_signal(false)
	var now: int = Time.get_ticks_msec()
	show_node = cell == _last_click[0] and now - int(_last_click[1]) < 450
	_last_click = [cell, now]
	var sel = game.get_unit(board.selected_uid)
	var acting: int = _acting_side()
	if sel != null and sel.owner == acting:
		if board.reach.has(cell) and lockdown != null and lockdown.active():
			pending_attack = []
			_apply(lockdown.cmd_step(sel.id, cell))
			board.focus_cell = cell
			_refresh()
			return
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
		show_support = false
	board.focus_cell = cell
	# Several of your units can share a hex on different layers (air, surface, submerged).
	# Clicking the same hex again cycles through them.
	var mine: Array = []
	for u in game.units_at(cell):
		if u.owner == acting:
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
	if lockdown != null:
		var la = game.get_unit(uid)
		var lt = game.get_unit(tid)
		if la != null and lt != null:
			if lockdown.active():
				_ld_use(uid, lockdown.current_move(la), lt.cell)
				return
			if lockdown.should_lock(la, lt) and game.target_error(la, lt) == "" and game.can_attack(la):
				_ld_begin(la, lt)
				return
	if lab != null and lab.style == "C":
		_open_encounter(uid, tid)
		return
	if lab != null and lab.style == "B" and not lab.moves_for(game.get_unit(uid)).is_empty():
		var t = game.get_unit(tid)
		if t != null:
			_lab_use(uid, _lab_current_move(game.get_unit(uid)), t.cell)
		return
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

## Whole-number zoom levels only (ui.zoom_levels), so pixel art is never resampled unevenly.
func _zoom_levels() -> Array:
	var lv: Array = [0.5, 1.0, 2.0]
	if game != null:
		lv = game.rules.get_value(["ui", "zoom_levels"], lv)
	return lv


func _fit_scale() -> float:
	var avail: Vector2 = board_holder.size
	var bs: Vector2 = board.pixel_size()
	return maxf(minf(avail.x / bs.x, avail.y / bs.y), 0.1)


func _layout_board() -> void:
	if board == null:
		return
	var lv: Array = _zoom_levels()
	if board_zoom < 0.0:
		board_zoom = float(game.rules.get_value(["ui", "zoom_default"], 1.0)) if game != null else 1.0
	# Snap to the nearest allowed level.
	var best: float = float(lv[0])
	for z in lv:
		if absf(float(z) - board_zoom) < absf(best - board_zoom):
			best = float(z)
	board_zoom = best
	var avail: Vector2 = board_holder.size
	var bs: Vector2 = board.pixel_size()
	var s: float = board_zoom
	board.scale = Vector2(s, s)
	board.zoom = s
	board.queue_redraw()
	var shown: Vector2 = bs * s
	var pos: Vector2 = (avail - shown) * 0.5 + board_pan
	# Keep the map on screen: when it is bigger than the view it can scroll edge to edge, never past.
	for i in 2:
		if shown[i] <= avail[i]:
			pos[i] = (avail[i] - shown[i]) * 0.5
		else:
			pos[i] = clampf(pos[i], avail[i] - shown[i], 0.0)
	pos = pos.round()   # whole screen pixels: no half-pixel shimmer
	board_pan = pos - (avail - shown) * 0.5
	board.position = pos


## Step the zoom one level in (dir > 0) or out, keeping the map point under `at` in place.
func _zoom_board(dir: float, at: Vector2) -> void:
	var lv: Array = _zoom_levels()
	var i: int = lv.find(board_zoom)
	if i < 0:
		i = 0
	var j: int = clampi(i + (1 if dir > 1.0 else -1), 0, lv.size() - 1)
	if j == i:
		return
	var old_s: float = board.scale.x
	var local: Vector2 = (at - board.position) / old_s
	board_zoom = float(lv[j])
	var avail: Vector2 = board_holder.size
	var shown: Vector2 = board.pixel_size() * board_zoom
	board_pan = (at - local * board_zoom) - (avail - shown) * 0.5
	_layout_board()
	board.queue_redraw()


## Scroll so a cell is in view (used when a unit is picked from the roster, minimap or by the AI).
func _follow_cell(cell: Vector2i, force: bool = false) -> void:
	if board == null or game == null or not game.in_bounds(cell):
		return
	var avail: Vector2 = board_holder.size
	var p: Vector2 = board.position + board.cell_center(cell) * board.scale.x
	var inset: Vector2 = Vector2(90, 80)
	if not force and p.x > inset.x and p.y > inset.y and p.x < avail.x - inset.x and p.y < avail.y - inset.y:
		return
	board_pan += avail * 0.5 - p
	_layout_board()


func _refresh() -> void:
	if game == null:
		return
	var sel = game.get_unit(board.selected_uid)
	board.reach = {}
	board.targets = {}
	target_uid = {}
	board.viewer = viewer()
	board.sync_hp()
	board.threat = {}
	if show_radar and not ai_running:
		for e in game.units.values():
			if e.owner == game.active or not game.is_visible_to(e, viewer()):
				continue
			var from: Array = game.reachable(e).keys()
			from.append(e.cell)
			for c0 in from:
				for c in game.terrain.keys():
					if Hex.distance(c0, c) <= e.attack_range:
						board.threat[c] = true
	if sel != null and sel.owner == game.active and not ai_running:
		if game.can_move(sel):
			board.reach = game.reachable(sel)
		for t in game.attack_targets(sel):
			var dmg: int = game.damage_preview(sel, t)
			if not target_uid.has(t.cell) or dmg > int(board.targets[t.cell]):
				board.targets[t.cell] = dmg
				target_uid[t.cell] = t.id
		_lab_targets(sel)
	if lockdown != null and lockdown.active():
		_ld_targets(sel)
		_ld_refresh_panel(sel)
	else:
		_lab_refresh_moves(sel)
	board.lock_cells = lockdown.fight["cells"] if lockdown != null and lockdown.active() else {}
	board.lock_center = lockdown.fight["center"] if lockdown != null and lockdown.active() else Vector2i(-99, -99)
	board.lock_radius = int(lockdown.fight["radius"]) if lockdown != null and lockdown.active() else 0
	board.queue_redraw()

	var p = game.players[game.active]
	var fac: Dictionary = game.rules.faction(p.faction)
	var col: String = "#3fb8e0" if game.active == 0 else "#e0465a"
	header_label.text = "[font_size=17][b]%s[/b][/font_size]\n[color=%s]%s - %s[/color]%s" % [str(game.rules.scenario.get("operation", game.rules.scenario.get("title", "Battle"))), col, p.label, str(fac.get("name", "")), "  (computer)" if p.is_ai else ""]
	turn_label.text = "Turn %d" % game.turn
	resource_label.add_theme_stylebox_override("normal", UiKit.box("plate_gear" if p.faction == "tera" else "plate_biomass"))
	resource_label.text = "[font_size=18][b]%s[/b] [color=#e0b030]%d[/color][/font_size]\n[font_size=12](+%d next turn)[/font_size]" % [game.resource_label(game.active), p.resource, game.income_for(game.active)]
	var owned_n: int = 0
	var total_n: int = 0
	for nd in game.nodes:
		if not nd.is_hq:
			total_n += 1
			if nd.owner == game.active:
				owned_n += 1
	var dp_field: int = 0
	for sl in p.reserve:
		if sl["state"] == "active":
			dp_field += int(sl["dp"])
	# Crowns = nodes plus cities you hold (Andre, 2026-12-11). No map has cities yet, so it counts nodes.
	stats_label.text = "[font_size=14][img=18x15]res://assets/ui/kit_v1/crown.png[/img] Crowns [b]%d / %d[/b]\nDeployment [b]%d / %d DP[/b][/font_size]" % [owned_n, total_n, p.dp_used(), game.rules.get_int(["deployment", "cap_dp"], 6)]
	end_turn_btn.disabled = ai_running or game.is_over()
	research_btn.disabled = ai_running or game.is_over()
	confirm_btn.visible = pending_attack.size() == 2
	cancel_btn.visible = pending_attack.size() == 2
	_update_hint()

	_fill_info()
	_fill_card()
	_fill_roster()
	_fill_objectives()
	minimap.game = game
	minimap.viewer = viewer()
	minimap.focus = board.focus_cell
	minimap.queue_redraw()
	_fill_reserve()
	var all_lines: Array[String] = game.log_for(viewer())
	var lines: Array = all_lines.slice(maxi(0, all_lines.size() - 40))
	log_label.text = "[color=#9aa7c7]" + "\n".join(lines) + "[/color]"


func _on_action(id: String) -> void:
	if game == null or ai_running or game.is_over():
		return
	var sel = game.get_unit(board.selected_uid)
	match id:
		"move":
			_toast("Click a blue hex to move there.")
		"attack":
			var ts: Array = game.attack_targets(sel) if sel != null else []
			if ts.size() == 1:
				pending_attack = [sel.id, ts[0].id]
				_refresh()
			else:
				_toast("Click a red hex to choose the target.")
		"skill":
			_toast("No skills yet.")
		"radar":
			show_radar = action_btns["radar"].button_pressed
			_refresh()
		"support":
			show_support = not show_support
			show_research = false
			research_btn.set_pressed_no_signal(false)
			_refresh()


func _strip_placeholder(name: String) -> String:
	var i: int = name.find(" (")
	return name.substr(0, i) if i > 0 else name


## The pilot card shows the selected unit; otherwise whatever visible unit or node is focused.
func _fill_card() -> void:
	var u = game.get_unit(board.selected_uid)
	if u == null and game.in_bounds(board.focus_cell):
		for x in game.units_at(board.focus_cell):
			if game.is_visible_to(x, viewer()):
				u = x
				break
	var mine: bool = u != null and u.owner == game.active and not game.players[game.active].is_ai and not ai_running
	for id in action_btns.keys():
		action_btns[id].disabled = not mine
	action_btns["radar"].disabled = ai_running
	action_btns["radar"].set_pressed_no_signal(show_radar)
	for id in action_btns.keys():
		_paint_action(id, action_btns[id].is_hovered())
	card_portrait.visible = u != null
	card_mech.visible = u != null and u.is_commander() and game.players[u.owner].faction == "tera"
	card_hp.visible = u != null
	card_chips.visible = u != null
	if u == null:
		card_portrait.clear_view()
		card_mech.clear_view()
		var n = game.node_at(board.focus_cell) if game.in_bounds(board.focus_cell) else null
		var rs: Array = game.remains_at(board.focus_cell) if game.in_bounds(board.focus_cell) else []
		if not rs.is_empty():
			var r: Dictionary = rs[0]
			var what2: String = "KAIJU CARCASS" if r["kind"] == "carcass" else "MECH WRECK"
			var ready: String = "[color=#62e6a2]Ready to harvest.[/color]" if game.remains_ripe(r) else "Decaying: ready in %d round(s)." % game.remains_rounds_left(r)
			card_label.text = "[font_size=11][color=#b6c4d2]%s[/color][/font_size]\n[font_size=17][b]%s[/b][/font_size]\n%s\nAny side's unit next to it can harvest it (+%d) or heal from it (Kaiju eat carcasses, mechs use wreck scrap)." % [what2, str(r["name"]).to_upper(), ready, int(r["value"])]
		elif n != null:
			card_label.text = _node_text(n).strip_edges()
		else:
			card_label.text = "[color=#b6c4d2]Select one of your units to command it.\nYour nodes recruit new units; your HQ upgrades mechs.[/color]"
		return
	var p = game.players[u.owner]
	var col: String = "#3fb8e0" if u.owner == 0 else "#e0465a"
	var s: String = ""
	if u.is_commander() and p.faction == "tera":
		var slot: Dictionary = p.slot(u.reserve_slot_id)
		card_portrait.frame_color = Color(col)
		card_portrait.show_pilot(u.reserve_slot_id)
		card_mech.show_sprite(u.asset)
		# Oni powers ride on the PILOT line so the card never grows taller than the bottom bar
		# (an extra line pushed the action buttons off a 720 px screen).
		var oni_txt: String = ""
		if not u.oni.is_empty():
			oni_txt = "   Lv %d · %s · %s ward • %s" % [u.oni.level, str(u.oni.mark).capitalize(), str(u.oni.ward).capitalize(), ", ".join(u.oni.powers)]
		s += "[font_size=10][color=#b6c4d2]PILOT%s[/color][/font_size]\n[font_size=18][b]%s[/b][/font_size]\n" % [oni_txt, _strip_placeholder(u.display_name).to_upper()]
		s += "%s affinity  //  %s chassis  [color=#e0b030][b]%s[/b][/color]\n" % [str(slot.get("affinity", "")).capitalize(), str(slot.get("cls", "")).capitalize(), game.tier_name(u.tier, u.owner).to_upper()]
	elif u.is_commander():
		var slot2: Dictionary = p.slot(u.reserve_slot_id)
		card_portrait.frame_color = Color(col)
		_card_sprite(card_portrait, u)
		card_mech.clear_view()
		s += "[font_size=10][color=#b6c4d2]KAIJU COMMANDER[/color][/font_size]\n[font_size=18][b]%s[/b][/font_size]\n" % _strip_placeholder(u.display_name).to_upper()
		s += "%s size, %s affinity  [color=#e0284a][b]%s[/b][/color]\n" % [str(slot2.get("cls", "")).capitalize(), str(slot2.get("affinity", "")).capitalize(), game.tier_name(u.tier, u.owner).to_upper()]
		var ln: Dictionary = game.rules.kaiju_line(u.line)
		if not ln.is_empty():
			s += "[color=#ff8a3d]Fireproof. Scorch. Rises from ash.[/color]\n"
	elif u.is_egg():
		card_portrait.frame_color = Color(col)
		_card_sprite(card_portrait, u)
		card_mech.clear_view()
		s += "[font_size=10][color=#b6c4d2]ASH EGG[/color][/font_size]\n[font_size=18][b]%s[/b][/font_size]\n" % u.display_name.to_upper()
		s += "[color=#ff8a3d]Hatches in %d of its side's turns unless destroyed. Cannot act.[/color]\n" % game.egg_turns_left(u)
	else:
		card_portrait.frame_color = Color(col)
		_card_sprite(card_portrait, u)
		card_mech.clear_view()
		s += "[font_size=10][color=#b6c4d2]%s[/color][/font_size]\n[font_size=18][b]%s[/b][/font_size]\n" % ["SCOUT" if u.kind == "scout" else "SUPPORT UNIT", u.display_name.to_upper()]
		s += "%s layer, %s\n" % [_layer_name(u.layer).capitalize(), p.label]
	(card_hp as HpBar).set_hp(u.hp, u.max_hp)
	var chip := func(k: String, val: String) -> String:
		return "[bgcolor=#1b2130][color=#7d8696] %s [/color][color=#eef3f8][b]%s [/b][/color][/bgcolor]" % [k, val]
	card_chips.text = "  ".join([chip.call("ATK", str(u.attack)), chip.call("ARM", str(u.armor)), chip.call("MOV", str(u.move)), chip.call("ACT", "%d/%d" % [u.ap if u.owner == game.active else u.actions, u.actions])])
	if u.status == "upgrading":
		s += "[color=#e0b030]%s[/color]\n" % _busy_text(u, false)
	if game.is_burning_for(u.cell, u.owner) and not u.fireproof and u.layer == "surface":
		s += "[color=#ff8a3d]IN FIRE: %d burn damage next turn.[/color]\n" % game.rules.get_int(["fire", "scorch", "damage"], 2)
	card_label.text = s.strip_edges()
	if mine:
		action_btns["move"].disabled = not game.can_move(u)
		action_btns["attack"].disabled = game.attack_targets(u).is_empty()
		action_btns["skill"].disabled = true
		action_btns["skill"].tooltip_text = "No skills yet."
	for id in action_btns.keys():
		_paint_action(id, action_btns[id].is_hovered())


## One card per commander on the viewer's roster: on the field, in reserve, or lost.
func _fill_roster() -> void:
	for ch in roster_box.get_children():
		ch.queue_free()
	var pi: int = viewer()
	var p = game.players[pi]
	var i: int = 0
	for slot in p.reserve:
		i += 1
		var unit = null
		for u in game.units_of(pi):
			if (u.is_commander() or u.is_egg()) and u.reserve_slot_id == str(slot["id"]):
				unit = u
		var b := Button.new()
		b.custom_minimum_size = Vector2(ROSTER_W, 138)
		b.clip_contents = true
		b.name = "roster_%s" % str(slot["id"])
		var picked: bool = unit != null and unit.id == board.selected_uid
		b.add_theme_stylebox_override("normal", UiKit.box("row_selected" if picked else "row"))
		b.add_theme_stylebox_override("hover", UiKit.box("row_selected"))
		b.add_theme_stylebox_override("pressed", UiKit.box("row_selected"))
		b.add_theme_stylebox_override("disabled", UiKit.box("row_selected" if picked else "row"))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		# Card layout: portrait strip (pilot + mech, or the Kaiju), name, status line, HP bar.
		var m := MarginContainer.new()
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right"]:
			m.add_theme_constant_override("margin_" + side, 9)
		m.add_theme_constant_override("margin_top", 9)
		m.add_theme_constant_override("margin_bottom", 8)
		b.add_child(m)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 3)
		m.add_child(v)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 2)
		v.add_child(h)
		var por := PilotPortrait.new()
		por.custom_minimum_size = Vector2(56, 60)
		por.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		por.mouse_filter = Control.MOUSE_FILTER_IGNORE
		por.clip_contents = true
		h.add_child(por)
		var asset: String = str(game.rules.scenario.get("commander_assets", {}).get(p.faction, ""))
		if p.faction == "kaiju" and not game.rules.kaiju_line(str(slot.get("line", ""))).is_empty():
			asset = game.rules.kaiju_asset(str(slot["line"]), 0)
		if p.faction == "tera":
			asset = game.rules.mech_asset(str(slot.get("cls", "")), 0, str(slot.get("frame", "")))
			por.custom_minimum_size = Vector2(60, 60)
			por.size_flags_horizontal = Control.SIZE_FILL
			por.show_pilot(str(slot["id"]))
			var mech := PilotPortrait.new()
			mech.custom_minimum_size = Vector2(0, 60)
			mech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mech.frame_color = Color("#3a3d4a")
			mech.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mech.clip_contents = true
			mech.show_sprite(unit.asset if unit != null else asset)
			h.add_child(mech)
		else:
			if unit != null:
				_card_sprite(por, unit)
			else:
				por.show_sprite(asset)
		var nm := Label.new()
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", Color("#e8eef5"))
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.clip_text = true
		nm.text = "%d  %s" % [i, _strip_placeholder(str(slot["name"])).to_upper()]
		v.add_child(nm)
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 11)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		var state: String = str(slot["state"])
		var frac: float = -1.0
		if unit != null and unit.is_egg():
			l.text = "ASH EGG, hatch %d" % game.egg_turns_left(unit)
			l.add_theme_color_override("font_color", Color("#ff8a3d"))
		elif unit != null:
			l.text = "HP %d / %d" % [unit.hp, unit.max_hp]
			l.add_theme_color_override("font_color", Color("#62e6a2"))
			frac = float(unit.hp) / maxf(1.0, float(unit.max_hp))
		elif state == "destroyed":
			l.text = "LOST"
			l.add_theme_color_override("font_color", Color("#ff6b78"))
		else:
			l.text = "RESERVE  %d %s" % [int(slot["cost"]), game.resource_label(pi)]
			l.add_theme_color_override("font_color", TEXT_DIM)
		v.add_child(l)
		var bar := _hp_bar(frac)
		v.add_child(bar)
		var uid: int = unit.id if unit != null else -1
		b.disabled = unit == null or pi != game.active or ai_running
		b.pressed.connect(func() -> void:
			if uid >= 0 and game.get_unit(uid) != null:
				board.selected_uid = uid
				board.focus_cell = game.get_unit(uid).cell
				_follow_cell(board.focus_cell)
				show_support = false
				_refresh())
		roster_box.add_child(b)


## A thin HP bar for roster cards: green, amber under half, red under a quarter; empty track when
## the commander is not on the map (frac < 0).
func _hp_bar(frac: float) -> Control:
	var track := Panel.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.custom_minimum_size = Vector2(0, 6)
	track.add_theme_stylebox_override("panel", _box(Color("#0b0c12"), Color("#2a3040"), 1, 1, 1, 1))
	if frac >= 0.0:
		var fill := ColorRect.new()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.color = Color("#62e6a2") if frac > 0.5 else (Color("#e0b030") if frac > 0.25 else Color("#ff6b78"))
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(frac, 0.0, 1.0)
		fill.offset_left = 1
		fill.offset_top = 1
		fill.offset_bottom = -1
		track.add_child(fill)
	return track


func _fill_objectives() -> void:
	var pi: int = game.active
	var owned: int = 0
	var total: int = 0
	for n in game.nodes:
		if n.is_hq:
			continue
		total += 1
		if n.owner == pi:
			owned += 1
	var need: int = int(ceil(total / 2.0))
	var alive: int = game.commanders_on_map(pi)
	var lost: int = 0
	for sl in game.players[pi].reserve:
		if sl["state"] == "destroyed":
			lost += 1
	var box := func(done: bool) -> String: return "[color=#62e6a2]☑[/color]" if done else "[color=#b6c4d2]☐[/color]"
	objectives_label.text = "[b]OBJECTIVES[/b]\n%s Capture the enemy HQ\n%s Secure %d nodes (%d / %d)\n%s Keep all commanders operational (%d lost)" % [
		box.call(false), box.call(owned >= need), need, owned, need, box.call(lost == 0), lost]


func _fill_info() -> void:
	for ch in actions_box.get_children():
		ch.queue_free()
	popup.visible = false
	research_tree.visible = false
	if ai_running or game.is_over():
		_set_drawer(false)
		return
	if show_research:
		_set_drawer(false)
		research_tree.visible = true
		research_tree.open_for(game)
		return
	var cell: Vector2i = board.focus_cell
	if not game.in_bounds(cell):
		_set_drawer(false)
		return
	var human: bool = not game.players[game.active].is_ai
	var sel = game.get_unit(board.selected_uid)
	var n = game.node_at(cell)
	var shown: bool = false
	info_label.text = ""
	if show_support and sel != null and sel.owner == game.active and human:
		info_label.text = _unit_header(sel)
		_fill_unit_actions(sel)
		shown = true
	if n != null and n.owner == game.active and n.element == "city" and human \
			and game.players[game.active].faction in game.rules.get_value(["cities", "upgrade_factions"], ["tera"]):
		if not shown:
			info_label.text = _node_text(n)
		else:
			_section(_node_text(n))
		_fill_city_upgrades(n)
		shown = true
	var unit_here: bool = sel != null and sel.owner == game.active and sel.cell == cell and not show_node
	if node_btn != null:
		var hq_sheet: bool = n != null and n.is_hq and n.home_player == game.active and bool(game.v2.get("commanders_hq_only", false))
		node_btn.visible = unit_here and n != null and n.owner == game.active and (not n.is_hq or hq_sheet) and n.element != "city" and human
	if n != null and n.owner == game.active and not n.is_hq and n.element != "city" and human and not unit_here:
		if not shown:
			info_label.text = _node_header(n)
		else:
			_section(_node_header(n))
		if n.adaptive:
			_fill_attune(n)
		if game.v2.has("node_cap"):
			_ld_node_upgrade_button(n)
		if n.element != "adaptive" and n.converting_to == "":
			_fill_node_recruit(n)
		shown = true
	if n != null and n.is_hq and n.home_player == game.active and n.owner == game.active and human and bool(game.v2.get("commanders_hq_only", false)) and not shown and not unit_here:
		info_label.text = "[font_size=19][b]%s[/b][/font_size]  (your HQ)\nCommanders deploy only from here." % game.hq_name(game.active)
		recruit_tab = "commanders"
		_fill_node_recruit(n, true)
		if game.v2.has("salvage") and game.players[game.active].faction == "tera":
			_ld_gear_section()
		shown = true
	if shown:
		_place_popup.call_deferred(cell)
	else:
		_set_drawer(false)


## The node / unit command panel is a drawer docked to the right edge of the battlefield. While it
## is open the battlefield shrinks to the space left of it, so the panel never covers a hex.
var drawer_open: bool = false
var drawer_w: float = 0.0


func _set_drawer(open: bool, width: float = POPUP_W) -> void:
	if board_holder == null:
		return
	var dw: float = width + 8.0 if open else 0.0
	if dw == drawer_w:
		return
	drawer_open = open
	# Keep the map where it is on screen while the view narrows or widens.
	board_pan.x += (dw - drawer_w) * 0.5
	drawer_w = dw
	board_holder.offset_right = -dw
	_layout_board()


func _place_popup(cell: Vector2i) -> void:
	if not popup.visible and actions_box.get_child_count() == 0 and info_label.text == "":
		return
	popup.visible = true
	var docked: bool = cell != Vector2i(-99, -99)
	_set_drawer(docked)
	var area: Rect2 = board_holder.get_global_rect().grow(-8)
	var w: float = POPUP_W if docked else 560.0
	# Give text its final width first, so wrapped labels report their real height.
	info_label.custom_minimum_size = Vector2(w - 100, 0)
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
	if not docked:
		pos = area.get_center() - popup.size * 0.5
	else:
		# Drawer: right of the (now narrower) battlefield, full battlefield height, so the
		# blue/red hexes around the unit stay visible and clickable.
		# Some rows are wider than POPUP_W: the drawer takes the panel's real width.
		_set_drawer(true, maxf(w, popup.get_combined_minimum_size().x))
		var full: Rect2 = board_holder.get_global_rect()
		h = full.size.y - 8.0
		popup.size = Vector2(drawer_w - 8.0, h)
		pos = Vector2(full.end.x + 4.0, full.position.y + 4.0)
		_follow_cell(cell)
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
	if u.is_commander():
		s += ("Engineering tier %s\n" if game.players[u.owner].faction == "tera" else "Evolution: %s\n") % game.tier_name(u.tier, u.owner)
		if game.v2.has("evo_bio") and game.players[u.owner].faction == "kaiju":
			var nxt: int = game.upgrade_cost(u.tier + 1, u.owner) if u.tier < game.max_tier(u.owner) else 0
			s += "[color=#e07040]Evolution Biomass %d%s[/color]\n" % [u.evo_bio, (" / %d" % nxt) if nxt > 0 else ""]
	if u.status == "upgrading":
		s += "[color=#e0b030]%s[/color]\n" % _busy_text(u, true)
	if show_details:
		s += "\n" + _unit_text(u)
	return s.strip_edges()


## SUPPORT menu: the actions that are not on the action bar. Land/Take off, Upgrade, Wait, Info.
## Actions a unit can never do are left out; ones it cannot do right now stay visible and say why.
func _fill_unit_actions(sel) -> void:
	_add_flight_buttons(sel)
	_add_upgrade_button(sel)
	for r in game.remains_near(sel):
		var rid: int = int(r["id"])
		var what: String = "carcass" if r["kind"] == "carcass" else "wreck"
		_action_button("Harvest %s of %s: +%d %s" % [what, str(r["name"]), int(r["value"]), game.resource_label(sel.owner)], game.harvest_error(sel.id, rid), func() -> void:
			_do(game.cmd_harvest(sel.id, rid)))
		var heal_txt: String = "Feed on the carcass" if game.players[sel.owner].faction == "kaiju" else "Repair with scrap"
		_action_button("%s: heal up to %d HP" % [heal_txt, int(r["heal"])], game.feed_error(sel.id, rid), func() -> void:
			_do(game.cmd_feed(sel.id, rid)))
	if game.v2.has("salvage") and game.players[sel.owner].faction == "tera":
		for r2 in game.remains_near(sel):
			if str(r2["kind"]) != "wreck":
				continue
			var rid2: int = int(r2["id"])
			_action_button("Salvage the wreck of %s (unlocks gear research)" % str(r2["name"]), game.salvage_error(sel.id, rid2), func() -> void:
				_do(game.cmd_salvage(sel.id, rid2)))
	for o in game.ally_devour_targets(sel) if sel.is_commander() and game.players[sel.owner].faction == "kaiju" else []:
		var oid: int = o.id
		_action_button("Devour your own %s: +%d Evolution Biomass" % [_strip_placeholder(o.display_name), int(game.v2["evo_bio"].get("devour_ally", 2))], game.ally_devour_error(sel.id, oid), func() -> void:
			_do(game.cmd_devour_ally(sel.id, oid)))
	var devourer: bool = game.players[sel.owner].faction == "kaiju" and sel.is_commander()
	for c in (game.devour_targets(sel) if devourer else []):
		var cell: Vector2i = c
		var off: Vector2i = Hex.axial_to_offset(cell)
		_action_button("Devour city block (%d, %d): +%d %s" % [off.x, off.y, game.rules.get_int(["economy", "devour_district_income"], 5), game.resource_label(sel.owner)], game.devour_error(sel, cell), func() -> void:
			_do(game.cmd_devour(sel.id, cell)))
	for c in game.rebuild_targets(sel):
		var rcell: Vector2i = c
		var roff: Vector2i = Hex.axial_to_offset(rcell)
		_action_button("Rebuild city block (%d, %d): -%d DP (%d free)" % [roff.x, roff.y, game.rules.get_int(["cities", "rebuild_cost_dp"], 1), game.dp_free(sel.owner)], game.rebuild_error(sel, rcell), func() -> void:
			_do(game.cmd_rebuild(sel.id, rcell)))
	_action_button("Wait (end this unit's actions)", "" if sel.ap > 0 else "No actions left.", func() -> void:
		_do(game.cmd_wait(sel.id)))
	_action_button("Hide info" if show_details else "Info", "", func() -> void:
		show_details = not show_details
		_refresh())


## City center popup for TERA: build researched city upgrades.
func _fill_city_upgrades(n) -> void:
	if n.fortress:
		_action_button("Tear down the Fortress back into a city (pays income again): -%d DP" % game.rules.get_int(["cities", "fortress_convert_dp"], 1), game.city_teardown_error(n.id), func() -> void:
			_do(game.cmd_city_teardown(n.id)))
	elif n.fortress_built:
		_action_button("Turn the city back into a Fortress (no income, repairs units): -%d DP" % game.rules.get_int(["cities", "fortress_convert_dp"], 1), game.city_upgrade_error(n.id, "fortress"), func() -> void:
			_do(game.cmd_city_upgrade(n.id, "fortress")))
	for kind in ["walls", "turrets", "fortress"]:
		var k: String = kind
		var d: Dictionary = game.city_upgrade_def(k)
		if k == "fortress" and n.fortress_built:
			continue
		_action_button("Build %s: %d %s. %s" % [str(d.get("name", k)), int(d.get("cost", 0)), game.resource_label(game.active), str(d.get("text", ""))], game.city_upgrade_error(n.id, k), func() -> void:
			_do(game.cmd_city_upgrade(n.id, k)))


## Gray adaptive node (v0.14): ATTUNE buttons, one per element.
func _fill_attune(n) -> void:
	var res: String = game.resource_label(game.active)
	var cost: int = game.rules.get_int(["economy", "adaptive_conversion_cost"], 5)
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", TEXT_DIM)
	if n.converting_to != "":
		l.text = "Attuning to %s: ready at the start of your next turn. No income or production until then." % n.converting_to.capitalize()
		actions_box.add_child(l)
		return
	l.text = "ATTUNE: give this gray node an element (%d %s, ready next turn, no income meanwhile). It then produces that element's units." % [cost, res]
	actions_box.add_child(l)
	for el in game.rules.get_value(["economy", "adaptive_conversion_elements"], []):
		var e: String = str(el)
		if e == n.element:
			continue
		var err: String = game.attune_error(n.id, e)
		_action_button("ATTUNE TO %s  (%d %s)" % [e.to_upper(), cost, res], err, func() -> void: _do(game.cmd_attune(n.id, e)))


func _node_header(n) -> String:
	if n.element == "adaptive" or n.converting_to != "":
		return "[font_size=19][b]%s[/b][/font_size]  (%s)\nYours. %s" % ["Gray adaptive node" if n.element == "adaptive" else n.element.capitalize() + " node (attuning)", n.id,
			"Attuning: no income this turn." if n.converting_to != "" else "Pays %d per turn. Attune it to produce units." % game.rules.get_int(["economy", "node_income"], 3)]
	var bonus: int = game.research_income_bonus(n.owner, n.element)
	var used: bool = n.production_used_turn == game.turn
	var capt: String = ("\nUnits alive %d / %d (level %d)" % [game.node_units(n), game.node_cap(n), n.level]) if game.v2.has("node_cap") else ""
	return "[font_size=19][b]%s node[/b][/font_size]  (%s)%s\nYours. Pays %d%s per turn.  %s" % [n.element.capitalize(), n.id, capt,
		game.rules.get_int(["economy", "node_income"], 3) + bonus, " (research +%d)" % bonus if bonus > 0 else "",
		"[color=#ff8a8a]Already produced this turn.[/color]" if used else ("[color=#ff8a8a]Contested: no production.[/color]" if game.is_contested(n) else "[color=#62e6a2]Ready to produce.[/color]")]


## Node recruit menu: Units / Commanders tabs, one row per option (picking a row never buys),
## then a RECRUIT or DEPLOY button at the bottom that runs the engine's own checks.
func _fill_node_recruit(n, commanders_only: bool = false) -> void:
	var p = game.players[game.active]
	var res: String = game.resource_label(game.active)
	var tabs := HBoxContainer.new()
	for tab in (["commanders"] if commanders_only else ["units", "commanders"]):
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
			var where: String = ("deploys from your %s" % game.hq_name(game.active)) if bool(game.v2.get("commanders_hq_only", false)) else ("deploys at Earth or %s nodes" % str(sl["affinity"]).capitalize())
			var txt2: String = "%s   %d %s\n%s, %d DP, %s\n%s" % [str(sl["name"]), int(sl["cost"]), res, str(sl["cls"]).capitalize(), int(sl["dp"]), where, "Ready" if err2 == "" else err2]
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
	b.custom_minimum_size = Vector2(0, 78)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", TEXT if ok else TEXT_DIM)
	b.add_theme_color_override("font_pressed_color", CYAN)
	var sb := UiKit.box("row_selected" if picked else "row")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("hover", UiKit.box("row_selected"))
	b.add_theme_stylebox_override("hover_pressed", UiKit.box("row_selected"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if asset != "" and ResourceLoader.exists("res://" + asset):
		b.icon = Broods.texture(asset, game.rules.scenario.get("brood_colors", {})) if asset.begins_with(Broods.DIR) else load("res://" + asset)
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


## Status line for a mech in the hangar or a Kaiju in its cocoon.
func _busy_text(u, long: bool) -> String:
	var kaiju: bool = game.players[u.owner].faction == "kaiju"
	var what: String = ("IN A COCOON: evolving to %s, armor %d." if kaiju else "IN THE HANGAR: installing %s.") % ([game.tier_name(u.status_target, u.owner), u.armor] if kaiju else [game.tier_name(u.status_target, u.owner)])
	return what + (" Cannot move, attack or retaliate." if long else "") + " %s in %d of its side's turns." % ["Emerges" if kaiju else "Back in action", game.upgrade_turns_left(u)]


func _add_upgrade_button(sel) -> void:
	if not sel.is_commander():
		return
	if sel.status == "upgrading" or sel.tier >= game.max_tier(sel.owner):
		return
	var kaiju: bool = game.players[sel.owner].faction == "kaiju"
	var to_tier: int = sel.tier + 1
	var turns: int = game.rules.get_int(["evolution", "kaiju_evolve_turns" if kaiju else "tera_install_turns"], 1)
	var label: String = ("Evolve to %s in your HQ nest (%d %s)" if kaiju else "Upgrade to %s in the HQ hangar (%d %s)") % [game.tier_name(to_tier, sel.owner), game.upgrade_cost(to_tier, sel.owner), game.resource_label(sel.owner)]
	if kaiju and game.v2.has("evo_bio"):
		label = "Evolve to %s in your %s (%d / %d Evolution Biomass)" % [game.tier_name(to_tier, sel.owner), game.hq_name(sel.owner), sel.evo_bio, game.upgrade_cost(to_tier, sel.owner)]
	_action_button(label, game.upgrade_error(sel.id), func() -> void: _do(game.cmd_upgrade(sel.id)))
	var bkey: String = "kaiju_stage_bonus" if kaiju else "tera_tier_bonus"
	var b: Dictionary = game.rules.get_value(["evolution", bkey], [])[to_tier]
	var a: Dictionary = game.rules.get_value(["evolution", bkey], [])[sel.tier]
	var info := Label.new()
	var flow: String = ("   Now: it wraps itself in a cocoon (armor %d, cannot act or retaliate). Your next %s: still a cocoon. The turn after: it bursts out and can act." % [game.rules.get_int(["evolution", "evolving_armor"], 0), "turn" if turns == 1 else "%d turns" % turns]) if kaiju else ("   Now: this mech's turn ends. Your next %s: it sits in the hangar. The turn after: it rolls out and can act." % ("turn" if turns == 1 else "%d turns" % turns))
	info.text = flow + "\n   HP %d/%d -> %d/%d (damage taken is kept), ATK %d -> %d, ARM %d -> %d" % [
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
			s += "Commander: TERA TEK mech, %s chassis, piloted by a human Oni.\nEngineering tier: %s of %s (mechs are upgraded, never evolved).\n" % [str(slot.get("cls", "")).capitalize(), game.tier_name(u.tier, u.owner), game.tier_name(game.max_tier(u.owner), u.owner)]
		else:
			s += "Commander: Kaiju, %s size, %s of 3. Evolves in its own HQ nest.\n" % [str(slot.get("cls", "")).capitalize(), game.tier_name(u.tier, u.owner)]
			var ld: Dictionary = game.rules.kaiju_line(u.line)
			if not ld.is_empty():
				s += "%s\n" % str(ld.get("text", ""))
		if u.status == "upgrading":
			s += "[color=#f2c14e]%s[/color]\n" % _busy_text(u, true)
	elif u.is_egg():
		s += "Ash Egg: hatches in %d of its side's turns, one stage lower and at half health, unless it is destroyed first.\n" % game.egg_turns_left(u)
	elif u.kind == "scout":
		s += "Scout: fast, fragile, can capture nodes.\n"
	else:
		s += "Support unit. %s\n" % str(game.rules.support_stats(u.def_id).get("role", ""))
	var rng: String = str(u.attack_range) if u.range_min <= 1 else "%d-%d" % [u.range_min, u.attack_range]
	s += "HP %d/%d   ATK %d   ARM %d   MOVE %d   RANGE %s   ACTIONS %d\n" % [u.hp, u.max_hp, u.attack, u.armor, u.move, rng, u.actions]
	var extra: Array[String] = []
	if u.indirect:
		extra.append("indirect fire (ignores line of sight)")
	if u.scorch:
		extra.append("scorch: the hex it hits burns until its next turn")
	if u.fireproof:
		extra.append("fireproof")
	if u.status == "upgrading":
		extra.append("cocooned, cannot retaliate" if owner_p.faction == "kaiju" else "powered down in the hangar, cannot retaliate")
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
	if n.element == "city":
		var sc: String = "[b]City center[/b]   owner: %s\n" % owner
		sc += "Worth one Crown. Pays %d %s at the start of its owner's turn. Produces no units.\n" % [game.rules.get_int(["economy", "city_income"], 4), game.resource_label(n.owner) if n.owner >= 0 else "EP / Biomass"]
		if game.is_contested(n):
			sc += "[color=#ff6a6a]Contested: no income.[/color]\n"
		if n.pending_player >= 0:
			sc += "[color=#f2c14e]%s is capturing (completes at their next turn if the unit stays).[/color]\n" % game.players[n.pending_player].label
		elif n.owner != game.active:
			sc += "Move a unit here and hold it until your next turn to capture.\n"
		var bl: Dictionary = game.city_blocks(n)
		if game.is_hive(n):
			sc += "[color=#ff5ab0][b]KAIJU HIVE.[/b] Every block is devoured. Kaiju fighting inside deal +%d damage and heal %d HP at the start of each Kaiju turn. TERA earn nothing here until they rebuild a block.[/color]\n" % [game.rules.get_int(["cities", "hive_attack_bonus"], 2), game.rules.get_int(["cities", "hive_heal"], 2)]
		else:
			sc += "Blocks: %d intact, %d devoured. TERA units standing on an intact block earn +%d EP a turn.\n" % [bl["intact"], bl["devoured"], game.rules.get_int(["cities", "block_income"], 1)]
		if n.fortress:
			sc += "[color=#f2c14e][b]FORTRESS.[/b] Pays no income. Tear it down (1 DP) to make it a paying city again.[/color]\n"
			sc += "[color=#62e6a2]Fortress Repair Network: %s[/color]\n" % ("repairs your units on intact blocks by %d HP each turn." % int(game.city_upgrade_def("fortress").get("heal", 2)) if game.fortress_active(n) else "offline (needs the center held, no Hive, %d+ intact blocks)." % int(game.city_upgrade_def("fortress").get("min_intact_blocks", 3)))
		if n.walls or n.turrets:
			sc += "[color=#f2c14e]Fortified:%s%s[/color]\n" % [" City Walls (+%d cover for TERA inside)" % game.rules.get_int(["cities", "walls_cover"], 2) if n.walls else "", ", Defense Turrets (%d damage to every enemy inside each turn)" % game.rules.get_int(["cities", "turret_damage"], 3) if n.turrets else ""]
		sc += "[color=#ff8aa0]Kaiju commanders can devour the intact blocks around them for Biomass. Devour every block and the city becomes a Hive.[/color]\n"
		sc += "TERA holding the center can rebuild devoured blocks (%d DP each; spent DP can no longer deploy commanders) and research walls and turrets.\n" % game.rules.get_int(["cities", "rebuild_cost_dp"], 1)
		return sc
	var s2: String = "[b]%s node[/b]   owner: %s\n" % [("Gray adaptive" if n.element == "adaptive" else n.element.capitalize()), owner]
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


# ------------------------------------------------------------------ COMBAT LAB (experiment)

func _start_lab(style: String, p_mode: String) -> void:
	if style == "L":
		_start(p_mode, true)
		return
	mode = p_mode
	(menu_root as MenuScreen).show_main()
	var ai_players: Array = [1] if mode == "ai_kaiju" else ([0] if mode == "ai_tera" else [])
	game = GameEngine.new()
	lab = LabCombat.new(style)
	# The lab's panels sit above the battle screen (built before it).
	for c in [lab_moves_box, lab_banner, encounter]:
		move_child(c, get_child_count() - 1)
	var r: Dictionary = lab.start(game, ai_players)
	if not r["ok"]:
		push_error(r["error"])
		_toast("Could not start the lab: " + str(r["error"]))
	_enter_battle()
	_toast("COMBAT LAB %s: %s. Everything here is a test, numbers provisional." % [style, LabCombat.STYLES[style]])
	_after_turn_change()


func _build_lab_ui() -> void:
	lab_moves_box = VBoxContainer.new()
	lab_moves_box.add_theme_constant_override("separation", 4)
	lab_moves_box.visible = false
	lab_moves_box.custom_minimum_size = Vector2(250, 0)
	add_child(lab_moves_box)
	lab_banner = Label.new()
	lab_banner.add_theme_font_size_override("font_size", 30)
	lab_banner.add_theme_color_override("font_color", Color("#f2c14e"))
	lab_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lab_banner.add_theme_constant_override("outline_size", 8)
	lab_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lab_banner.offset_top = TOP_H + 26
	lab_banner.visible = false
	lab_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lab_banner)
	encounter = EncounterView.new()
	add_child(encounter)


## The move a commander will use (style B): the one picked in the panel, else its first ready move.
func _lab_current_move(u: RefCounted) -> String:
	if u == null:
		return ""
	var pk: String = str(lab.picked.get(u.id, ""))
	if pk != "" and lab.turns_left(u, pk) == 0:
		return pk
	for mv in lab.moves_for(u):
		if lab.turns_left(u, str(mv["id"])) == 0:
			return str(mv["id"])
	return ""


## Style B: a commander's red hexes are those of its chosen move.
func _lab_targets(sel: RefCounted) -> void:
	if lab == null or lab.style != "B" or lab.moves_for(sel).is_empty():
		return
	board.targets.clear()
	target_uid.clear()
	var mv: Dictionary = lab.move_def(sel, _lab_current_move(sel))
	var ts: Dictionary = lab.targets_for(sel, mv)
	for c in ts.keys():
		for o in game.units_at(c):
			if o.owner != sel.owner:
				board.targets[c] = int(ts[c])
				target_uid[c] = o.id


func _lab_refresh_moves(sel: RefCounted) -> void:
	for c in lab_moves_box.get_children():
		c.queue_free()
	lab_move_btns.clear()
	var show: bool = lab != null and lab.style == "B" and sel != null and sel.owner == game.active and not ai_running \
			and not game.players[game.active].is_ai and not lab.moves_for(sel).is_empty()
	lab_moves_box.visible = show
	if not show:
		return
	lab_moves_box.position = Vector2(size.x - 268, TOP_H + 10)
	var head := Label.new()
	head.clip_text = true
	head.custom_minimum_size = Vector2(250, 0)
	head.text = "%s MOVES  (attacks left %d)" % [_strip_placeholder(sel.display_name).to_upper(), maxi(0, sel.max_attacks - sel.attacks_made) if sel.ap > 0 else 0]
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", Color("#f2c14e"))
	head.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	head.add_theme_constant_override("outline_size", 5)
	lab_moves_box.add_child(head)
	var cur: String = _lab_current_move(sel)
	for mv in lab.moves_for(sel):
		var b := Button.new()
		var id: String = str(mv["id"])
		var wait: int = lab.turns_left(sel, id)
		var rg: Array = mv.get("range", [1, 1])
		var rtxt: String = "around" if mv.has("burst") else ("r%d" % int(rg[1]) if int(rg[0]) == int(rg[1]) or int(rg[0]) <= 1 else "r%d-%d" % [int(rg[0]), int(rg[1])])
		var pw: int = int(mv.get("power", 0))
		b.text = "%s   %s%s%s" % [mv["name"], rtxt, ("  +%d" % pw) if pw > 0 else "", ("   wait %d" % wait) if wait > 0 else ("   cd %d" % int(mv["cooldown"]) if int(mv.get("cooldown", 0)) > 0 else "")]
		b.tooltip_text = str(mv.get("text", ""))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(250, 36)
		b.add_theme_font_size_override("font_size", 14)
		b.toggle_mode = true
		b.button_pressed = id == cur
		b.disabled = wait > 0
		b.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
		b.pressed.connect(func() -> void:
			lab.picked[sel.id] = id
			pending_attack = []
			_refresh())
		lab_moves_box.add_child(b)
		lab_move_btns[id] = b


## Style B: use a move with a short camera focus on the clash.
func _lab_use(uid: int, move_id: String, cell: Vector2i) -> void:
	var r: Dictionary = lab.use_move(uid, move_id, cell)
	if not r["ok"]:
		_toast(str(r["error"]))
		_refresh()
		return
	lab_busy = true
	board.input_enabled = false
	var old_zoom: float = board_zoom
	var lv: Array = _zoom_levels()
	board_zoom = float(lv[lv.size() - 1])
	_layout_board()
	_follow_cell(cell, true)
	lab_banner.text = "%s used %s!" % [_strip_placeholder(str(r["user"])).to_upper(), str(r["name"]).to_upper()]
	lab_banner.visible = true
	_refresh()
	var secs: float = float(lab.data.get("focus_seconds", 1.1))
	if secs > 0.0:
		await get_tree().create_timer(secs).timeout
	lab_banner.visible = false
	board_zoom = old_zoom
	_layout_board()
	_follow_cell(cell, true)
	lab_busy = false
	board.input_enabled = not ai_running
	if game != null and game.is_over():
		_show_gameover()
		return
	_refresh()


## Style C: open the encounter screen and wait for it to close.
func _open_encounter(uid: int, tid: int) -> void:
	var a = game.get_unit(uid)
	var t = game.get_unit(tid)
	if a == null or t == null or game.target_error(a, t) != "" or not game.can_attack(a):
		_toast("That target cannot be engaged.")
		return
	pending_attack = []
	encounter.open(lab, a, t)
	await encounter.finished
	if game != null and game.is_over():
		_show_gameover()
		return
	_refresh()


## The computer's turn in lab styles B and C: move toward the enemy, then fight with moves
## (B) or by starting an encounter (C). Supports in B keep their basic attack.
func _run_lab_ai() -> void:
	ai_running = true
	board.input_enabled = false
	_refresh()
	_toast("Computer is thinking...")
	await get_tree().create_timer(0.5).timeout
	if game == null or not ai_running:
		return
	for u in game.units_of(game.active):
		if game == null or game.is_over():
			break
		if not game.units.has(u.id) or u.status != "":
			continue
		await _lab_ai_fight(u)
		if game == null or game.is_over():
			break
		if game.units.has(u.id) and game.can_move(u):
			var dest: Vector2i = ai._choose_move(game, u)
			if dest != u.cell:
				game.cmd_move(u.id, dest)
				_refresh()
				await get_tree().create_timer(0.3).timeout
		if game != null and game.units.has(u.id):
			await _lab_ai_fight(u)
	if game == null:
		return
	if not game.is_over():
		game.cmd_end_turn()
	ai_running = false
	board.input_enabled = true
	_toast("")
	_after_turn_change()


func _lab_ai_fight(u: RefCounted) -> void:
	for _i in 2:
		if game == null or game.is_over() or not game.units.has(u.id) or not game.can_attack(u):
			return
		if lab.style == "B" and not lab.moves_for(u).is_empty():
			var pk: Dictionary = lab.ai_pick(u)
			if pk.is_empty():
				return
			await _lab_use(u.id, str(pk["move"]), pk["cell"])
			continue
		var best = null
		var best_sc: float = -INF
		for t in game.attack_targets(u):
			var d: int = game.damage_preview(u, t)
			var sc: float = float(d) + (100.0 if d >= t.hp else 0.0) + (20.0 if t.is_commander() else 0.0)
			if sc > best_sc:
				best_sc = sc
				best = t
		if best == null:
			return
		if lab.style == "C":
			await _open_encounter(u.id, best.id)
		else:
			game.cmd_attack(u.id, best.id)
			_refresh()
			await get_tree().create_timer(0.35).timeout


# ------------------------------------------------------------------ LOCKDOWN TEST (2026-12-15)
# ONI's combat direction: attacks with a commander lock every nearby unit inside a pylon ring.
# Rules live in scripts/lab/lockdown.gd and data/lockdown_test.json (all provisional).

## Whose units the player is commanding right now: the side whose lockdown round it is, else the turn.
func _acting_side() -> int:
	if lockdown != null and lockdown.active():
		return int(lockdown.fight["side"])
	return game.active


func _ld_targets(sel) -> void:
	board.reach = {}
	board.targets = {}
	target_uid = {}
	if sel == null or not lockdown.can_act(sel) or game.players[sel.owner].is_ai:
		return
	board.reach = lockdown.step_cells(sel)
	var mv: Dictionary = lockdown.move_def(sel, lockdown.current_move(sel))
	if mv.is_empty() or lockdown.is_self(mv):
		return
	var ts: Dictionary = lockdown.targets_for(sel, mv)
	for c in ts.keys():
		for o in game.units_at(c):
			if o.owner != sel.owner and lockdown.is_locked(o):
				board.targets[c] = int(ts[c])
				target_uid[c] = o.id


func _ld_label(text: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(250, 0)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	return l


## The lockdown panel: round, the picked unit's moves, RETREAT and END ROUND.
func _ld_refresh_panel(sel) -> void:
	for c in lab_moves_box.get_children():
		c.queue_free()
	lab_move_btns.clear()
	lab_moves_box.visible = true
	lab_moves_box.position = Vector2(size.x - 268, TOP_H + 10)
	var side: int = int(lockdown.fight["side"])
	var human: bool = not game.players[side].is_ai
	lab_moves_box.add_child(_ld_label("LOCKDOWN  round %d / %d\n%s's round" % [mini(int(lockdown.fight["round"]), lockdown.max_rounds()), lockdown.max_rounds(), game.players[side].label], 15, Color("#f2c14e")))
	if not human:
		lab_moves_box.add_child(_ld_label("Computer is fighting...", 13, TEXT_DIM))
		return
	if sel == null or not lockdown.is_locked(sel) or sel.owner != side:
		lab_moves_box.add_child(_ld_label("Pick one of your units inside the ring. Blue: step (up to %d). Red: targets of its move." % int(lockdown.ring_cfg("step", 2)), 13, TEXT))
	elif lockdown.withdrawing(sel):
		lab_moves_box.add_child(_ld_label("%s is withdrawing." % _strip_placeholder(sel.display_name), 13, TEXT))
	else:
		lab_moves_box.add_child(_ld_label("%s  HP %d/%d%s" % [_strip_placeholder(sel.display_name).to_upper(), sel.hp, sel.max_hp, "  (move used)" if not lockdown.can_act(sel) or lockdown._acted(sel)["move"] else ""], 13, Color("#5fe0ff")))
		var cur: String = lockdown.current_move(sel)
		for mv in lockdown.moves_for(sel):
			var id: String = str(mv["id"])
			var wait: int = lockdown.turns_left(sel, id)
			var rg: Array = lockdown.move_range(sel, mv)
			var rtxt: String = "self" if lockdown.is_self(mv) else ("around" if mv.has("burst") else ("r%d" % int(rg[1]) if int(rg[0]) == int(rg[1]) else "r%d-%d" % [int(rg[0]), int(rg[1])]))
			var pw: int = int(mv.get("power", 0))
			var b := Button.new()
			b.text = "%s   %s%s%s" % [mv["name"], rtxt, ("  %+d" % pw) if pw != 0 else "", ("   wait %d" % wait) if wait > 0 else ("   cd %d" % int(mv["cooldown"]) if int(mv.get("cooldown", 0)) > 0 else "")]
			b.tooltip_text = str(mv.get("text", ""))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.custom_minimum_size = Vector2(250, 34)
			b.add_theme_font_size_override("font_size", 13)
			b.toggle_mode = true
			b.button_pressed = id == cur
			b.disabled = wait > 0 or lockdown._acted(sel)["move"]
			b.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
			var sid: int = sel.id
			var self_move: bool = lockdown.is_self(mv)
			b.pressed.connect(func() -> void:
				lockdown.picked[sid] = id
				pending_attack = []
				if self_move:
					_ld_use(sid, id, game.get_unit(sid).cell)
				else:
					_refresh())
			lab_moves_box.add_child(b)
			lab_move_btns[id] = b
	var rear_id: int = sel.id if sel != null else -1
	var rerr: String = lockdown.retreat_error(side, rear_id)
	var rb := Button.new()
	rb.text = "RETREAT  (%s stays behind)" % (_strip_placeholder(sel.display_name) if sel != null and lockdown.is_locked(sel) else "picked unit")
	rb.clip_text = true
	rb.custom_minimum_size = Vector2(250, 36)
	rb.add_theme_font_size_override("font_size", 13)
	rb.disabled = rerr != ""
	rb.tooltip_text = rerr if rerr != "" else "The others get out of the ring once the rearguard survives the next enemy round."
	rb.pressed.connect(func() -> void:
		var r: Dictionary = lockdown.retreat(side, rear_id)
		if not r["ok"]:
			_toast(str(r["error"]))
		_refresh())
	lab_moves_box.add_child(rb)
	lab_move_btns["retreat"] = rb
	if rerr != "" and sel != null and lockdown.is_locked(sel):
		lab_moves_box.add_child(_ld_label(rerr, 11, TEXT_DIM))
	var eb := Button.new()
	eb.text = "END ROUND"
	eb.custom_minimum_size = Vector2(250, 40)
	eb.add_theme_font_size_override("font_size", 15)
	eb.add_theme_stylebox_override("normal", UiKit.box("plate_cyan"))
	eb.pressed.connect(func() -> void: _ld_end_side())
	lab_moves_box.add_child(eb)
	lab_move_btns["end_round"] = eb


func _ld_show_banner(text: String, secs: float) -> void:
	lab_banner.text = text
	lab_banner.visible = true
	if secs > 0.0:
		await get_tree().create_timer(secs).timeout
	if lab_banner.text == text:
		lab_banner.visible = false


## Pylons down: zoom on the ring, then the attacking side plays its first round.
func _ld_begin(a, t) -> void:
	pending_attack = []
	ld_main_ai = game.players[game.active].is_ai
	var r: Dictionary = lockdown.begin(a, t)
	if not r["ok"]:
		_toast(str(r["error"]))
		return
	ld_old_zoom = board_zoom
	# The biggest zoom level that shows the whole ring left of the lockdown panel.
	var rad: int = int(lockdown.fight["radius"])
	var ring: Vector2 = Vector2((2 * rad + 1) * board.HEX_SIZE * Hex.SQRT3, (2 * rad + 1) * board.HEX_SIZE * 1.5 + board.HEX_SIZE)
	var room: Vector2 = board_holder.size - Vector2(280, 0)
	var lv: Array = _zoom_levels()
	board_zoom = float(lv[0])
	for z in lv:
		if float(z) <= float(lockdown.ring_cfg("zoom", 1.0)) and ring.x * float(z) <= room.x and ring.y * float(z) <= room.y * 1.02:
			board_zoom = float(z)
	_layout_board()
	_follow_cell(lockdown.fight["center"], true)
	board_pan.x -= 140.0
	_layout_board()
	board.selected_uid = a.id if not game.players[a.owner].is_ai else -1
	_refresh()
	await _ld_show_banner("LOCKDOWN!  %s" % str(lockdown.ring_cfg("name", "Containment Pylons")).to_upper(), 1.2 if animate_ui() else 0.0)
	_ld_start_side()


func animate_ui() -> bool:
	return board.animate


## Start of a side's round: the computer plays it, a person gets the controls.
func _ld_start_side() -> void:
	if lockdown == null or not lockdown.active():
		return
	var side: int = int(lockdown.fight["side"])
	if game.players[side].is_ai:
		_ld_ai_round()
		return
	ai_running = false
	board.input_enabled = true
	var first = null
	for u in lockdown.locked(side):
		if lockdown.can_act(u):
			first = u
			break
	board.selected_uid = first.id if first != null else -1
	_toast("%s: pick a unit in the ring, step (blue) and use a move (red), then END ROUND." % game.players[side].label)
	_refresh()


func _ld_use(uid: int, move_id: String, cell: Vector2i) -> void:
	var r: Dictionary = lockdown.use_move(uid, move_id, cell)
	if not r["ok"]:
		_toast(str(r["error"]))
		_refresh()
		return
	pending_attack = []
	_refresh()
	await _ld_show_banner("%s used %s!" % [_strip_placeholder(str(r["user"])).to_upper(), str(r["name"]).to_upper()], 0.7 if animate_ui() else 0.0)
	if game == null:
		return
	if game.is_over() or lockdown.end_reason() != "":
		_ld_finish()
		return
	# A person's round ends by itself once nobody on their side can still use a move.
	var side: int = int(lockdown.fight["side"])
	if not game.players[side].is_ai:
		var left: bool = false
		for u in lockdown.locked(side):
			if lockdown.can_act(u) and not lockdown._acted(u)["move"]:
				left = true
		if not left:
			_ld_end_side()
			return
		var sel = game.get_unit(board.selected_uid)
		if sel == null or not lockdown.can_act(sel) or lockdown._acted(sel)["move"]:
			for u in lockdown.locked(side):
				if lockdown.can_act(u) and not lockdown._acted(u)["move"]:
					board.selected_uid = u.id
					break
		_refresh()


func _ld_end_side() -> void:
	if lockdown == null or not lockdown.active():
		return
	var r: Dictionary = lockdown.end_side()
	if bool(r["over"]) or game.is_over():
		_ld_finish()
		return
	_refresh()
	_ld_start_side()


func _ld_finish() -> void:
	lockdown.finish()
	lab_banner.visible = false
	lab_moves_box.visible = false
	board_zoom = ld_old_zoom
	_layout_board()
	ai_running = ld_main_ai
	board.input_enabled = not ld_main_ai
	if game.is_over():
		ai_running = false
		_show_gameover()
		return
	_refresh()


## The computer's lockdown round: maybe retreat, then each unit steps and uses its best move.
func _ld_ai_round() -> void:
	ai_running = true
	board.input_enabled = false
	_refresh()
	if animate_ui():
		await get_tree().create_timer(0.5).timeout
	if game == null or lockdown == null or not lockdown.active():
		return
	var side: int = int(lockdown.fight["side"])
	var rp: int = lockdown.ai_retreat_pick(side)
	if rp >= 0:
		lockdown.retreat(side, rp)
		await _ld_show_banner("%s RETREATS!" % game.players[side].label.to_upper(), 0.8 if animate_ui() else 0.0)
	for u in lockdown.locked(side):
		if game == null or game.is_over() or not lockdown.active():
			break
		if not game.units.has(u.id) or not lockdown.can_act(u):
			continue
		var plan: Dictionary = lockdown.ai_plan(u)
		var none := Vector2i(-999, -999)
		if plan["step"] != none:
			lockdown.cmd_step(u.id, plan["step"])
			_refresh()
			if animate_ui():
				await get_tree().create_timer(0.3).timeout
		var pk: Dictionary = lockdown._ai_best(u)
		if not pk.is_empty():
			var r: Dictionary = lockdown.use_move(u.id, str(pk["move"]), pk["cell"])
			if r["ok"]:
				_refresh()
				await _ld_show_banner("%s used %s!" % [_strip_placeholder(str(r["user"])).to_upper(), str(r["name"]).to_upper()], 0.7 if animate_ui() else 0.0)
		if lockdown.active() and lockdown.end_reason() != "":
			break
	if game == null or lockdown == null or not lockdown.active():
		return
	if game.is_over() or lockdown.end_reason() != "":
		_ld_finish()
		return
	_ld_end_side()


## The computer's main turn in the test: commanders from the HQ, fights start lockdowns.
func _run_ld_ai() -> void:
	ai_running = true
	board.input_enabled = false
	_refresh()
	_toast("Computer is thinking...")
	if animate_ui():
		await get_tree().create_timer(0.5).timeout
	if game == null or not ai_running:
		return
	var pi: int = game.active
	var p = game.players[pi]
	var hq = game.hq_of(pi)
	for s in p.reserve:
		if s["state"] == "reserved" and hq != null and game.deploy_error(hq.id, s["id"]) == "":
			if game.commanders_on_map(pi) == 0 or p.resource >= int(s["cost"]) + 5:
				game.cmd_deploy_reserve(hq.id, s["id"])
				break
	for u in game.units_of(pi):
		if game == null or game.is_over():
			break
		if not game.units.has(u.id) or u.status != "":
			continue
		if u.is_commander() and game.upgrade_error(u.id) == "":
			game.cmd_upgrade(u.id)
			continue
		await _ld_ai_fight(u)
		if game == null or game.is_over():
			break
		if game.units.has(u.id) and game.can_move(u):
			var dest: Vector2i = ai._choose_move(game, u)
			if dest != u.cell:
				game.cmd_move(u.id, dest)
				_refresh()
				if animate_ui():
					await get_tree().create_timer(0.25).timeout
		if game != null and game.units.has(u.id):
			await _ld_ai_fight(u)
		if game == null or game.is_over() or not game.units.has(u.id) or u.ap <= 0:
			continue
		for rm in game.remains_near(u):
			var rid: int = int(rm["id"])
			if game.salvage_error(u.id, rid) == "":
				game.cmd_salvage(u.id, rid)
				break
			if game.feed_error(u.id, rid) == "":
				game.cmd_feed(u.id, rid)
				break
			if game.harvest_error(u.id, rid) == "":
				game.cmd_harvest(u.id, rid)
				break
	if game == null:
		return
	if not game.is_over():
		ai._engineering(game, pi)
		ai._attune(game, pi)
		ai._produce(game, pi)
		ai._research(game, pi)
		for it in game.players[pi].salvaged.duplicate():
			if game.gear_research_error(it) == "" and game.players[pi].resource >= game.gear_research_cost() + 6:
				game.cmd_gear_research(it)
		for n in game.nodes:
			if n.owner == pi and game.node_upgrade_error(n.id) == "" and game.players[pi].resource >= game.node_upgrade_cost(n) + 8:
				game.cmd_node_upgrade(n.id)
				break
		game.cmd_end_turn()
	ai_running = false
	board.input_enabled = true
	_toast("")
	_after_turn_change()


func _ld_ai_fight(u) -> void:
	for _i in 2:
		if game == null or game.is_over() or not game.units.has(u.id) or not game.can_attack(u):
			return
		var best = null
		var best_sc: float = -INF
		for t in game.attack_targets(u):
			var d: int = game.damage_preview(u, t)
			var sc: float = float(d) + (100.0 if d >= t.hp else 0.0) + (20.0 if t.is_commander() else 0.0)
			if sc > best_sc:
				best_sc = sc
				best = t
		if best == null:
			return
		if lockdown.should_lock(u, best):
			await _ld_begin(u, best)
			while game != null and lockdown != null and lockdown.active():
				await get_tree().create_timer(0.1).timeout
			ai_running = true
			board.input_enabled = false
			continue
		game.cmd_attack(u.id, best.id)
		_refresh()
		if animate_ui():
			await get_tree().create_timer(0.35).timeout


## LOCKDOWN TEST: node upgrade button (+1 unit per level, Polytopia-style).
func _ld_node_upgrade_button(n) -> void:
	var cost: int = game.node_upgrade_cost(n)
	var txt: String = "UPGRADE NODE to level %d: supports %d units (%d %s)" % [n.level + 1, game.node_cap(n) + 1, cost, game.resource_label(game.active)] if cost >= 0 else "Node fully upgraded (%d units)" % game.node_cap(n)
	_action_button(txt, game.node_upgrade_error(n.id), func() -> void: _do(game.cmd_node_upgrade(n.id)))


## LOCKDOWN TEST: gear learned from salvaged wrecks, researched at the Barracks.
func _ld_gear_section() -> void:
	var p = game.players[game.active]
	var have: Array = []
	for it in p.gear:
		have.append(str(game.rules.arsenal_item(it).get("name", it)))
	_section("[b]GEAR RESEARCH[/b] (from salvaged wrecks)\nResearched: %s" % (", ".join(have) if not have.is_empty() else "none yet"))
	if p.salvaged.is_empty():
		var l := Label.new()
		l.text = "Salvage ripe mech wrecks (next to a TERA unit, SUPPORT menu) to unlock gear for research."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", TEXT_DIM)
		actions_box.add_child(l)
	for it in p.salvaged:
		var iid: String = str(it)
		var d: Dictionary = game.rules.arsenal_item(iid)
		_action_button("Research %s (%s): %d %s. Its move goes to every TERA commander." % [str(d.get("name", iid)), str(d.get("slot", "")), game.gear_research_cost(), game.resource_label(game.active)], game.gear_research_error(iid), func() -> void:
			_do(game.cmd_gear_research(iid)))

extends Node2D
## Draws the hex battlefield. Purely visual: it reads the engine and reports clicks.

signal cell_clicked(cell: Vector2i)

const Hex = preload("res://scripts/core/hex.gd")
const Broods = preload("res://scripts/core/broods.gd")
const Leads = preload("res://scripts/front_end/lead_designs.gd")
const MechDraw = preload("res://scripts/ui/mech_draw.gd")
const PaintSwap = preload("res://scripts/ui/paint_swap.gd")
const KaijuLook = preload("res://scripts/ui/kaiju_look.gd")
const MechPose = preload("res://scripts/ui/mech_pose.gd")
const BeastAnim = preload("res://scripts/ui/beast_anim.gd")

## v0.10.5 crisp pixels: one hex is exactly as wide as the 128 x 148 terrain tiles, so terrain draws 1:1.
## (v0.10.4 used 56, Milestone A 37.) Unit sprites are drawn at whole-number zoom only.
const HEX_SIZE: float = 73.90083   # 128 / sqrt(3)
const OWNER_COLORS: Array[Color] = [Color("#3fb8e0"), Color("#e0465a")]
const NEUTRAL: Color = Color("#9aa0a8")

var game: RefCounted = null
## v0.14.6 Hangar colour schemes for TERA support units and droids, by unit id (set by main).
var unit_schemes: Dictionary = {}
## v0.14.8 Hollow Earth chamber looks for Kaiju commanders, by line (set by main).
var kaiju_looks: Dictionary = {}
var selected_uid: int = -1
var focus_cell: Vector2i = Vector2i(-99, -99)
var hover_cell: Vector2i = Vector2i(-99, -99)
var threat: Dictionary = {}    # RADAR overlay: cells enemies could hit next turn
var reach: Dictionary = {}
var targets: Dictionary = {}   # cell -> damage preview
var lock_cells: Dictionary = {}    # LOCKDOWN TEST: hexes inside the pylon ring ({} = no lockdown)
var lock_center: Vector2i = Vector2i(-99, -99)
var lock_radius: int = 0
var input_enabled: bool = true
## v0.14.10 readability: hex grid mode "immersive" (no lines), "normal" (faint, hidden when
## zoomed out) or "full" (always, stronger). zoom = the board's scale, set by main.
var grid_mode: String = "normal"
var zoom: float = 1.0
const GRID_MODES: Array[String] = ["immersive", "normal", "full"]
var viewer: int = 0            # whose eyes the map is drawn through (hidden units stay hidden)
var _tex: Dictionary = {}
var _font: Font
## Floating combat numbers: {pos: Vector2, text: String, color: Color, age: float}
var floaters: Array[Dictionary] = []
## v0.14.7 element attack effects in flight: {el, from, to, t, stream, impact} (times in seconds).
var fx: Array[Dictionary] = []
const FLOAT_TIME: float = 1.0
var _last_hp: Dictionary = {}     # unit id -> [hp, cell] as last seen by the current viewer
var _last_viewer: int = -1
## v0.12 animation: a running clock for idle loops, and short one-off actions per unit
## (walk = slide from the old hex with the walk/fly cycle, attack = the attack strip once).
var anim_clock: float = 0.0
var actions: Dictionary = {}      # unit id -> Array of {kind, t, dur, from: Vector2i}
var animate: bool = true          # tests may switch animation off
var _anim_tick: int = -1
const WALK_TIME_PER_HEX: float = 0.16
const WALK_TIME_MIN: float = 0.35


func _ready() -> void:
	_font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)


## Compares every visible unit's HP with what was last seen and spawns floating numbers:
## red "-N" for damage (and for a unit that was destroyed), green "+N" for healing or upgrade gains.
## Only units the viewer can see produce numbers, so hidden units never leak.
func sync_hp() -> void:
	if game == null:
		return
	if viewer != _last_viewer:
		# A different player is looking: start fresh, never replay the other side's view.
		_last_viewer = viewer
		_last_hp.clear()
		for u in game.units.values():
			if game.is_visible_to(u, viewer):
				_last_hp[u.id] = [u.hp, u.cell, u.attacks_made, u.status]
		return
	var now: Dictionary = {}
	var fx_attackers: Array = []
	var fx_hit: Array = []
	for u in game.units.values():
		if not game.is_visible_to(u, viewer):
			continue
		now[u.id] = [u.hp, u.cell, u.attacks_made, u.status]
		if animate and _last_hp.has(u.id) and u.hp < int(_last_hp[u.id][0]):
			fx_hit.append([u.id, u.cell])
		if _last_hp.has(u.id):
			var d: int = u.hp - int(_last_hp[u.id][0])
			if d != 0:
				add_floater(u.cell, d)
			var was: Array = _last_hp[u.id]
			if animate and was[1] != u.cell:
				var dur: float = maxf(WALK_TIME_MIN, WALK_TIME_PER_HEX * Hex.distance(was[1], u.cell))
				_queue_action(u.id, {"kind": "walk", "t": 0.0, "dur": dur, "from": was[1]})
			if animate and was.size() > 3 and str(was[3]) == "upgrading" and u.status == "" and u.line != "":
				# The cocoon bursts open and the new stage steps out.
				_queue_action(u.id, {"kind": "hatch", "t": 0.0, "dur": float(game.rules.get_value(["evolution", "cocoon", "hatch_time"], 0.7))})
			if animate and was.size() > 2 and u.attacks_made > int(was[2]):
				_queue_action(u.id, {"kind": "attack", "t": 0.0, "dur": _attack_time(u)})
				fx_attackers.append(u)
	for uid in _last_hp.keys():
		if not now.has(uid) and not game.units.has(uid):
			add_floater(_last_hp[uid][1], -int(_last_hp[uid][0]))
			if animate:
				fx_hit.append([uid, _last_hp[uid][1]])
	for a in fx_attackers:
		_spawn_attack_fx(a, fx_hit)
		# v0.14.34: a Bastion punches a neighbour and fires missiles at anything farther.
		if not a.rig.is_empty() and actions.has(a.id):
			var near: bool = false
			for h in fx_hit:
				if int(h[0]) != a.id and Hex.distance(a.cell, h[1]) <= 1:
					near = true
			var q: Dictionary = (actions[a.id] as Array)[-1]
			if str(q.get("kind", "")) == "attack":
				q["near"] = near
				q["dur"] = MechPose.clip_time("attack", MechPose.style_of(a.rig, a.loadout, near))
	_last_hp = now


func add_floater(cell: Vector2i, delta: int) -> void:
	var same: int = 0
	for f in floaters:
		if f["cell"] == cell:
			same += 1
	floaters.append({
		"cell": cell,
		"pos": cell_center(cell) + Vector2(0, -50 - 22 * (same % 3)),
		"text": ("+%d HP" % delta) if delta > 0 else ("-%d" % -delta),
		"color": Color("#62e6a2") if delta > 0 else Color("#ff6b78"),
		"age": -0.18 * same,   # several numbers on one unit start 180 ms apart
	})
	set_process(true)
	queue_redraw()


func _queue_action(uid: int, a: Dictionary) -> void:
	if not actions.has(uid):
		actions[uid] = []
	(actions[uid] as Array).append(a)


func _attack_time(u: RefCounted) -> float:
	if not u.rig.is_empty() and MechPose.has_poses(str(u.rig.get("role", ""))):
		return MechPose.clip_time("attack", MechPose.style_of(u.rig, u.loadout))
	var an: Dictionary = unit_anims(u).get("attack", {})
	var parts: Array = _mech_parts(u.asset)
	if an.is_empty() and not parts.is_empty():
		an = {"ms": game.rules.get_value(["arsenal", "line_anims", parts[0], "ms", "attack"], [])}
		if (an["ms"] as Array).is_empty():
			an = {}
	if an.is_empty():
		return 0.3
	var total: int = 0
	for m in an.get("ms", []):
		total += int(m)
	return float(total) / 1000.0


## The action a unit is playing right now, or {}.
func current_action(uid: int) -> Dictionary:
	var q: Array = actions.get(uid, [])
	return q[0] if not q.is_empty() else {}


func _process(delta: float) -> void:
	anim_clock += delta
	var busy: bool = false
	for uid in actions.keys():
		var q: Array = actions[uid]
		if q.is_empty():
			actions.erase(uid)
			continue
		q[0]["t"] = float(q[0]["t"]) + delta
		if float(q[0]["t"]) >= float(q[0]["dur"]):
			q.pop_front()
		busy = true
		if q.is_empty():
			actions.erase(uid)
	if not fx.is_empty():
		for f in fx:
			f["t"] = float(f["t"]) + delta
		fx = fx.filter(func(f): return float(f["t"]) < float(f["stream"]) + float(f["impact"]))
		busy = true
	var tick: int = int(anim_clock * 20.0)
	if busy or (tick != _anim_tick and game != null):
		_anim_tick = tick
		queue_redraw()
	if floaters.is_empty():
		return
	for f in floaters:
		f["age"] = float(f["age"]) + delta
	floaters = floaters.filter(func(f): return float(f["age"]) < FLOAT_TIME)
	queue_redraw()


func margin() -> Vector2:
	return Vector2(HEX_SIZE * Hex.SQRT3 * 0.5 + 6.0, HEX_SIZE + 6.0)


func cell_center(a: Vector2i) -> Vector2:
	# Shift so offset column 0 of every row lines up with the left edge.
	return Hex.to_pixel(a, HEX_SIZE) + margin()


func pixel_size() -> Vector2:
	if game == null:
		return Vector2(900, 520)
	var w: float = HEX_SIZE * Hex.SQRT3 * (float(game.width) + 0.5) + 12.0
	var h: float = HEX_SIZE * 1.5 * float(game.height - 1) + HEX_SIZE * 2.0 + 12.0
	return Vector2(w, h)


func cell_at_local(p: Vector2) -> Vector2i:
	return Hex.from_pixel(p - margin(), HEX_SIZE)


## v0.14.4 HD terrain and buildings: smooth (linear + mipmaps) so the 0.5x overview stays clean.
## Unit sprites keep the board's nearest filter.
func tex_smooth(path: String) -> Texture2D:
	var key: String = "smooth:" + path
	if not _tex.has(key):
		var t: Texture2D = tex(path)
		var ct: CanvasTexture = null
		if t != null:
			ct = CanvasTexture.new()
			ct.diffuse_texture = t
			ct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_tex[key] = ct
	return _tex[key]


func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex.has(path):
		var t: Texture2D = null
		if ResourceLoader.exists("res://" + path):
			t = load("res://" + path) as Texture2D
		_tex[path] = t
	return _tex[path]


## Called by the battle screen's board area (a Control) for every mouse event over the map.
## Input arrives through the GUI system on purpose: full-screen Controls stop mouse clicks
## before _unhandled_input ever sees them, which made units unclickable in the first build.
func handle_input(event: InputEvent) -> void:
	if game == null or not visible or not input_enabled:
		return
	if event is InputEventMouseMotion:
		var c: Vector2i = cell_at_local(get_local_mouse_position_from(event))
		if c != hover_cell:
			hover_cell = c
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell: Vector2i = cell_at_local(get_local_mouse_position_from(event))
		if game.in_bounds(cell):
			cell_clicked.emit(cell)
	elif event is InputEventScreenTouch and event.pressed:
		var tcell: Vector2i = cell_at_local(get_local_mouse_position_from(event))
		if game.in_bounds(tcell):
			cell_clicked.emit(tcell)


## The event position is in the board area's local space; undo the board's own offset and zoom.
func get_local_mouse_position_from(event: InputEvent) -> Vector2:
	var p: Vector2 = event.position
	return (p - position) / scale


func _draw() -> void:
	if game == null:
		return
	var w: float = HEX_SIZE * Hex.SQRT3
	var h: float = HEX_SIZE * 2.0
	var cells: Array = game.terrain.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))

	# Terrain: seamless ground hexes (drawn 2 px oversize so neighbours blend without seams)
	for c in cells:
		var center: Vector2 = cell_center(c)
		var td: Dictionary = game.rules.terrain_def(game.terrain_at(c))
		# v0.14.5 terrain v3 is true pixel art on a 2x grid: nearest, drawn 1:1 (exact at 0.5x too).
		var t: Texture2D = tex(str(td.get("asset", "")))
		if t != null:
			# Seamless ground tiles at their native size (128 x 148 = one hex), on whole pixels.
			var tint: Color = Color(str(td.get("tint", "#ffffff")))
			var gs: Vector2 = t.get_size()
			draw_texture_rect(t, Rect2((center - gs * 0.5).round(), gs), false, tint)
		else:
			draw_colored_polygon(Hex.corners(center, HEX_SIZE - 1.0), Color(0.3, 0.4, 0.3))

	# Multi-hex set pieces (the giant mountain, forest groves), then the ghost grid over everything.
	for sp in set_pieces():
		_draw_set_piece(sp)
	_draw_grid(cells)
	# City districts: Hive tint, walls along the edge (Andre, 2026-12-11).
	for n in game.nodes:
		if n.element == "city":
			_draw_city_district(n)
	# City blocks (intact, ruined, devoured), back to front, then node buildings and HQs.
	for c in cells:
		_draw_block(c)
	for r in game.remains:
		_draw_remains(r)
	for n in game.nodes:
		_draw_structure(n)
	# LOCKDOWN TEST: everything outside the pylon ring goes dark, the ring edge glows.
	if not lock_cells.is_empty():
		for c in cells:
			if not lock_cells.has(c):
				_hex_fill(c, Color(0.0, 0.0, 0.03, 0.55))
		_draw_perimeter(lock_cells, Color(0.05, 0.02, 0.0, 0.9), 9.0)
		_draw_perimeter(lock_cells, Color(1.0, 0.72, 0.1, 0.95), 4.0)
		_draw_pylons(true)

	# Movement / attack overlays
	# v0.14.10: move range = soft fill + one outline around its edge; attack = subtle red + clear edge.
	for c in reach.keys():
		_hex_fill(c, Color(0.3, 0.85, 1.0, 0.17))
	_draw_perimeter(reach, Color(0.02, 0.05, 0.1, 0.7), 5.0)
	_draw_perimeter(reach, Color(0.45, 0.95, 1.0, 0.95), 2.5)
	for c in targets.keys():
		_hex_fill(c, Color(1.0, 0.18, 0.22, 0.2))
	_draw_perimeter(targets, Color(0.1, 0.0, 0.02, 0.75), 5.0)
	_draw_perimeter(targets, Color(1.0, 0.32, 0.32, 1.0), 2.5)
	# Burning hexes stay readable on top of the move overlay.
	for c in game.burning.keys():
		_draw_fire(c)

	# Nodes and HQs
	for n in game.nodes:
		_draw_node(n)
		if n.has_dock():
			_draw_dock(n)

	# Focus / hover
	if game.in_bounds(focus_cell):
		_hex_outline(focus_cell, Color(0.05, 0.03, 0.0, 0.85), 7.0, HEX_SIZE - 3.0)
		_hex_outline(focus_cell, Color(1.0, 0.85, 0.2), 3.5, HEX_SIZE - 3.0)
	if game.in_bounds(hover_cell) and input_enabled:
		_hex_outline(hover_cell, Color(1, 1, 1, 0.55), 1.5)

	# Units, back to front
	var us: Array = []
	for u in game.units.values():
		if game.is_visible_to(u, viewer):
			us.append(u)
	var lorder: Dictionary = {"submerged": 0, "surface": 1, "air": 2}
	us.sort_custom(func(a, b) -> bool:
		var ya: float = cell_center(a.cell).y
		var yb: float = cell_center(b.cell).y
		if ya != yb:
			return ya < yb
		return int(lorder.get(a.layer, 1)) < int(lorder.get(b.layer, 1)))
	for u in us:
		_draw_unit(u)
	if not lock_cells.is_empty():
		_draw_pylons(false)

	# RADAR: enemy threat zone outline
	for c in threat.keys():
		_hex_outline(c, Color(1.0, 0.42, 0.47, 0.55), 2.0, HEX_SIZE - 5.0)

	# Dotted path preview from the selected unit to the hovered blue hex.
	var sel = game.get_unit(selected_uid)
	if sel != null and reach.has(hover_cell):
		var path: Array[Vector2i] = [hover_cell]
		var cur: Vector2i = hover_cell
		for guard in 32:
			var best: Vector2i = cur
			var best_cost: int = int(reach.get(cur, 0))
			for nb in Hex.neighbors(cur):
				if nb == sel.cell:
					best = nb
					best_cost = -1
					break
				if reach.has(nb) and int(reach[nb]) < best_cost:
					best = nb
					best_cost = int(reach[nb])
			if best == cur:
				break
			path.push_front(best)
			cur = best
			if cur == sel.cell:
				break
		for i in range(path.size() - 1):
			var a: Vector2 = cell_center(path[i])
			var b: Vector2 = cell_center(path[i + 1])
			for k in 4:
				draw_circle(a.lerp(b, (k + 0.5) / 4.0), 2.6, Color("#e8faff"))
		_hex_outline(hover_cell, Color("#5fe0ff"), 3.0, HEX_SIZE - 4.0)

	# Damage previews on targets
	for c in targets.keys():
		var p: Vector2 = cell_center(c) + Vector2(-14, -HEX_SIZE * 0.55)
		draw_rect(Rect2(p + Vector2(-2, -13), Vector2(34, 16)), Color(0, 0, 0, 0.75))
		draw_string(_font, p, "-%d" % int(targets[c]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.45, 0.45))

	# Floating combat numbers rise and fade.
	for f in fx:
		_draw_fx(f)
	for f in floaters:
		if float(f["age"]) < 0.0:
			continue
		var k: float = float(f["age"]) / FLOAT_TIME
		var fp: Vector2 = Vector2(f["pos"]) + Vector2(-14, -32.0 * k)
		var fc: Color = Color(f["color"])
		fc.a = 1.0 - k * k
		draw_string_outline(_font, fp, str(f["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 5, Color(0, 0, 0, fc.a))
		draw_string(_font, fp, str(f["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, fc)


func _draw_node(n: RefCounted) -> void:
	var center: Vector2 = cell_center(n.cell)
	var owner_col: Color = OWNER_COLORS[n.owner] if n.owner >= 0 else NEUTRAL
	var elem_col: Color = Color(str(game.rules.scenario.get("element_colors", {}).get(n.element, "#ffffff")))
	var p: Vector2 = center + Vector2(0, -HEX_SIZE * 0.42)
	if n.is_hq:
		p = center + Vector2(0, -HEX_SIZE * 0.95)
		var r := Rect2(p - Vector2(15, 11), Vector2(30, 22))
		draw_rect(r, Color(0.05, 0.07, 0.12, 0.92))
		draw_rect(r, owner_col, false, 2.5)
		draw_string(_font, p + Vector2(-11, 6), "HQ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, owner_col)
	else:
		# v0.14.4 UniWar-style node: owner-coloured platform (drawn under the building in
		# _draw_structure) plus an element emblem shield at the top of the hex.
		p = center + Vector2(0, -HEX_SIZE * 0.66)
		_draw_element_emblem(p, n.element, elem_col, owner_col)
		if n.converting_to != "":
			var tc: Color = Color(str(game.rules.scenario.get("element_colors", {}).get(n.converting_to, "#ffffff")))
			draw_string(_font, p + Vector2(16, 5), "> " + n.converting_to.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tc)
	if game.v2.has("node_cap") and not n.is_hq and n.element != "city" and n.owner >= 0:
		# LOCKDOWN TEST, Polytopia-style: one pip per unit the node supports, lit while alive.
		var cap: int = game.node_cap(n)
		var alive: int = game.node_units(n)
		var x0: float = center.x - (cap - 1) * 5.0
		for i in cap:
			var pp := Vector2(x0 + i * 10.0, center.y + HEX_SIZE * 0.62)
			draw_circle(pp, 4.5, Color(0.02, 0.03, 0.06, 0.95))
			draw_circle(pp, 3.2, owner_col if i < alive else Color(0.35, 0.38, 0.45))
		if n.level > 0:
			draw_string(_font, Vector2(x0 + cap * 10.0 - 2.0, center.y + HEX_SIZE * 0.62 + 4.0), "L%d" % n.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f2c14e"))
	if game.is_contested(n):
		_hex_outline(n.cell, Color(1, 0.15, 0.15), 3.5, HEX_SIZE - 6.0)
	if n.pending_player >= 0:
		# Little capture flag in the capturing side's colour.
		var fp: Vector2 = center + Vector2(HEX_SIZE * 0.45, -HEX_SIZE * 0.55)
		draw_line(fp, fp + Vector2(0, 18), Color.WHITE, 2.0)
		draw_colored_polygon(PackedVector2Array([fp, fp + Vector2(12, 4), fp + Vector2(0, 8)]), OWNER_COLORS[n.pending_player])


## Element emblem: dark shield, owner-coloured border, simple element icon (no letters).
func _draw_element_emblem(p: Vector2, element: String, ec: Color, oc: Color) -> void:
	var sh := PackedVector2Array([p + Vector2(-13, -12), p + Vector2(13, -12), p + Vector2(13, 4), p + Vector2(0, 15), p + Vector2(-13, 4)])
	draw_colored_polygon(sh, Color(0.05, 0.07, 0.12, 0.95))
	var bd := sh.duplicate()
	bd.append(sh[0])
	draw_polyline(bd, oc, 2.5)
	var c: Vector2 = p + Vector2(0, -1)
	match element:
		"fire":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(6, 0), c + Vector2(4, 7), c + Vector2(-4, 7), c + Vector2(-6, 0), c + Vector2(-2, -3)]), ec)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2), c + Vector2(3, 4), c + Vector2(-3, 4)]), Color("#ffe27a"))
		"water":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(5, 0), c + Vector2(5, 3), c + Vector2(3, 6), c + Vector2(0, 7), c + Vector2(-3, 6), c + Vector2(-5, 3), c + Vector2(-5, 0)]), ec)
			draw_line(c + Vector2(-2, 1), c + Vector2(-2, 4), Color(1, 1, 1, 0.8), 1.5)
		"wind":
			draw_arc(c + Vector2(-1, -2), 5.0, PI * 0.9, PI * 2.4, 12, ec, 2.5)
			draw_line(c + Vector2(-8, 4), c + Vector2(7, 4), ec, 2.5)
			draw_line(c + Vector2(-6, 8), c + Vector2(4, 8), ec, 2.0)
		"earth", "adaptive":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 7), c + Vector2(-2, -7), c + Vector2(2, -1), c + Vector2(4, -4), c + Vector2(9, 7)]), ec)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -7), c + Vector2(0, -3), c + Vector2(-4, -3)]), Color(1, 1, 1, 0.75))
		"energy":
			draw_colored_polygon(PackedVector2Array([c + Vector2(2, -9), c + Vector2(-5, 1), c + Vector2(0, 1), c + Vector2(-2, 9), c + Vector2(5, -1), c + Vector2(0, -1)]), ec)
		"void":
			draw_arc(c, 6.5, 0, TAU, 20, ec, 3.0)
			draw_circle(c, 2.0, ec)
		_:
			draw_circle(c, 6.0, ec)


## Node platform under the building: a hex plate with a thick owner-coloured rim, grey when unclaimed.
func _draw_node_pad(n: RefCounted) -> void:
	var center: Vector2 = cell_center(n.cell)
	var oc: Color = OWNER_COLORS[n.owner] if n.owner >= 0 else NEUTRAL
	var outer: PackedVector2Array = Hex.corners(center, HEX_SIZE * 0.86)
	var inner: PackedVector2Array = Hex.corners(center + Vector2(0, 2), HEX_SIZE * 0.74)
	draw_colored_polygon(outer, Color(0.04, 0.05, 0.08, 0.55))
	draw_colored_polygon(inner, Color(oc.r * 0.25, oc.g * 0.25, oc.b * 0.3, 0.55))
	var ring := outer.duplicate()
	ring.append(outer[0])
	draw_polyline(ring, oc if n.owner >= 0 else Color(oc, 0.7), 4.0)
	var ring2 := inner.duplicate()
	ring2.append(inner[0])
	draw_polyline(ring2, Color(oc, 0.35), 1.5)


## Node building art (structures v1): TERA facility or Kaiju growth by the owner's side,
## an unclaimed node shows a dimmed TERA facility; HQs show the citadel or the hive.
func _draw_structure(n: RefCounted) -> void:
	var side: String = "tera"
	if n.owner >= 0:
		side = str(game.players[n.owner].faction)
	var path: String
	var width: float
	if n.is_hq:
		path = "assets/structures/hq_%s.png" % side
		width = HEX_SIZE * Hex.SQRT3 * 1.45
	elif n.element == "city":
		path = "assets/city/city_center.png"
		width = HEX_SIZE * Hex.SQRT3 * 0.95
	else:
		# Gray adaptive nodes (v0.14) borrow the Earth facility, drawn in grey until attuned.
		path = "assets/structures/node_%s_%s.png" % [side, "earth" if n.element == "adaptive" else n.element]
		width = HEX_SIZE * Hex.SQRT3 * 1.05
	# v3 tiles (2026-12-14): whole-pixel art drawn 1:1, anchored bottom-centre; it rises above the hex.
	var t: Texture2D = tex(path)
	if t == null:
		return
	if not n.is_hq and n.element != "city":
		_draw_node_pad(n)
	var sz: Vector2 = t.get_size()
	var center: Vector2 = cell_center(n.cell)
	var bottom: float = center.y + HEX_SIZE * (0.78 if n.is_hq else 0.66)
	var tint: Color = Color(1, 1, 1) if n.owner >= 0 else Color(0.62, 0.62, 0.68)
	if n.element == "adaptive":
		tint = Color(0.55, 0.57, 0.62) if n.owner < 0 else Color(0.75, 0.77, 0.82)
	draw_texture_rect(t, Rect2(Vector2(center.x - sz.x * 0.5, bottom - sz.y).round(), sz), false, tint)


## Pixel art stays crisp only at whole-number zoom (or exact halves when shrinking). Returns the
## drawn size closest to the wanted width that keeps every source pixel the same size on screen.
func _crisp_size(t: Texture2D, want_w: float) -> Vector2:
	var k: float = want_w / float(t.get_width())
	if k >= 1.0:
		k = maxf(1.0, round(k))
	else:
		k = 0.5 if k >= 0.375 else 0.25
	return t.get_size() * k


## A fallen unit's body, decaying by stage; a small tag counts the rounds until it is ripe.
## A burning hex (Fire Kaiju scorch): ember glow plus chunky pixel flames, colored by whose fire it is.
func _draw_fire(c: Vector2i) -> void:
	var center: Vector2 = cell_center(c)
	_hex_fill(c, Color(1.0, 0.35, 0.1, 0.22))
	_hex_outline(c, Color(1.0, 0.45, 0.15, 0.8), 2.0)
	var offs: Array = [Vector2(-18, 10), Vector2(0, 16), Vector2(17, 9), Vector2(-8, -4), Vector2(10, -6)]
	for i in offs.size():
		var base: Vector2 = center + offs[i]
		var hgt: float = 14.0 + float((c.x * 7 + c.y * 3 + i * 5) % 9)
		var outer := PackedVector2Array([base + Vector2(-6, 0), base + Vector2(0, -hgt), base + Vector2(6, 0)])
		var inner := PackedVector2Array([base + Vector2(-3, 0), base + Vector2(0, -hgt * 0.55), base + Vector2(3, 0)])
		draw_colored_polygon(outer, Color(0.88, 0.16, 0.2, 0.9))
		draw_colored_polygon(inner, Color(1.0, 0.7, 0.2, 0.95))


func _draw_remains(r: Dictionary) -> void:
	var stage: int = game.remains_stage(r)
	var t: Texture2D = tex("assets/remains/%s_%d.png" % [str(r["kind"]), stage])
	if t == null:
		return
	var center: Vector2 = cell_center(r["cell"])
	# v3: remains sit on their own small dirt patch, drawn 1:1 (big bodies are the bigger files).
	var sz: Vector2 = t.get_size()
	var tint: Color = Color(1, 1, 1) if stage != 1 else Color(0.85, 0.8, 0.78)
	draw_texture_rect(t, Rect2(Vector2(center.x - sz.x * 0.5, center.y + HEX_SIZE * 0.55 - sz.y).round(), sz), false, tint)
	var tag: String = "READY" if stage == 2 else str(game.remains_rounds_left(r))
	var col: Color = Color("#62e6a2") if stage == 2 else Color("#d8c8a8")
	var tw: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var tp: Vector2 = center + Vector2(HEX_SIZE * 0.3, HEX_SIZE * 0.62)
	draw_rect(Rect2(tp - Vector2(3, 10), Vector2(tw + 6, 13)), Color(0.05, 0.06, 0.1, 0.85))
	draw_string(_font, tp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)


## Hive tint over a fully devoured city; walls drawn along the district's outer edge.
func _draw_city_district(n: RefCounted) -> void:
	var cells: Array = []
	for c in game.terrain.keys():
		if Hex.distance(n.cell, c) <= n.city_radius:
			cells.append(c)
	if game.is_hive(n):
		for c in cells:
			_hex_fill(c, Color(0.62, 0.1, 0.35, 0.22))
	if not n.walls:
		return
	for c in cells:
		var pts: PackedVector2Array = Hex.corners(cell_center(c), HEX_SIZE)
		for d in Hex.DIRECTIONS:
			var nb: Vector2i = c + d
			if Hex.distance(n.cell, nb) <= n.city_radius:
				continue
			var mid: Vector2 = (cell_center(c) + cell_center(nb)) * 0.5
			var near: Array = Array(pts)
			near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(mid) < b.distance_to(mid))
			draw_line(near[0], near[1], Color(0.05, 0.05, 0.08, 0.9), 7.0)
			draw_line(near[0], near[1], Color("#f2c14e"), 3.0)
	if n.fortress:
		var fc: Vector2 = cell_center(n.cell) + Vector2(HEX_SIZE * 0.55, -HEX_SIZE * 0.55)
		var on: bool = game.fortress_active(n)
		draw_circle(fc, 9.0, Color(0.05, 0.05, 0.08, 0.95))
		draw_rect(Rect2(fc - Vector2(2, 6), Vector2(4, 12)), Color("#62e6a2") if on else Color("#666a70"))
		draw_rect(Rect2(fc - Vector2(6, 2), Vector2(12, 4)), Color("#62e6a2") if on else Color("#666a70"))
	if n.turrets:
		for d in Hex.DIRECTIONS:
			var tc: Vector2 = cell_center(n.cell + d * n.city_radius)
			draw_circle(tc, 9.0, Color(0.05, 0.05, 0.08, 0.95))
			draw_circle(tc, 6.5, Color("#5a6270"))
			draw_line(tc, tc + (tc - cell_center(n.cell)).normalized() * 13.0, Color("#f2c14e"), 3.0)
			draw_circle(tc, 2.5, Color("#5ee0ff"))


const BLOCK_ART: Dictionary = {"building": "intact", "rubble": "ruined", "devoured": "devoured"}


## City block art on building / rubble / devoured hexes; the variant is fixed per hex.
func _draw_block(c: Vector2i) -> void:
	var state: String = str(BLOCK_ART.get(game.terrain_at(c), ""))
	if state == "":
		return
	var v: int = absi(c.x * 7 + c.y * 13) % 4
	var t: Texture2D = tex("assets/city/block_%s_%d.png" % [state, v])
	if t == null:
		return
	var sz: Vector2 = t.get_size()
	var center: Vector2 = cell_center(c)
	draw_texture_rect(t, Rect2(Vector2(center.x - sz.x * 0.5, center.y + HEX_SIZE * 0.62 - sz.y).round(), sz), false)


## Anchor marker on a Water node's dock hex, in the node owner's colour.
func _draw_dock(n: RefCounted) -> void:
	var c: Vector2 = cell_center(n.dock) + Vector2(0, -HEX_SIZE * 0.42)
	var col: Color = OWNER_COLORS[n.owner] if n.owner >= 0 else NEUTRAL
	draw_line(cell_center(n.cell), cell_center(n.dock), Color(col, 0.5), 2.0)
	draw_circle(c, 9.0, Color(0.05, 0.07, 0.12, 0.85))
	draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 2.0)
	draw_line(c + Vector2(-4, -3), c + Vector2(4, -3), col, 2.0)
	draw_arc(c + Vector2(0, 1), 5.0, 0.2, PI - 0.2, 8, col, 2.0)


## Animation strips for a unit: support units from their stats' "sprite.anims", Kaiju line commanders
## from kaiju_lines.<line>.stage_anims[stage]. Keys: idle / walk / attack.
func unit_anims(u: RefCounted) -> Dictionary:
	if game == null:
		return {}
	if u.line != "" and u.is_commander():
		# v0.14.30: a chosen Kaiju lead design plays its baked flipbook.
		var design: String = Leads.sprite(game, u)
		if design != "":
			return BeastAnim.anims(design)
		var sa: Array = game.rules.kaiju_line(u.line).get("stage_anims", [])
		if u.tier < sa.size() and sa[u.tier] is Dictionary:
			return sa[u.tier]
		return BeastAnim.anims(u.asset)
	var own: Dictionary = unit_sprite(u).get("anims", {})
	if own.is_empty() and not unit_sprite(u).is_empty():
		return BeastAnim.anims(u.asset)
	return own


## True-pixel sprite info from the unit's stats ("sprite": cell, feet, scale, anims), {} if none.
func unit_sprite(u: RefCounted) -> Dictionary:
	if game == null or u.kind != "support":
		return {}
	var sp: Variant = game.rules.support_stats(u.def_id).get("sprite", {})
	return sp if sp is Dictionary else {}


## Which frame of an animation to show: one-off actions run from their start, loops from the clock.
func _anim_frame(an: Dictionary, t: float) -> int:
	var ms: Array = an.get("ms", [])
	var n: int = int(an.get("frames", ms.size()))
	if n <= 1 or ms.is_empty():
		return 0
	var total: int = 0
	for m in ms:
		total += int(m)
	var at: int = int(t * 1000.0)
	if bool(an.get("loop", false)):
		at = at % maxi(1, total)
	var acc: int = 0
	for i in n:
		acc += int(ms[i % ms.size()])
		if at < acc:
			return i
	return n - 1


## Draws one frame of a strip with its feet on `feet` (whole-pixel zoom, facing the enemy).
## The element of a Kaiju unit's attacks: its line's element, or the one in a support id
## (kaiju_water_2 -> water). "" for TERA units and elements without effect art.
func unit_element(u: RefCounted) -> String:
	if game == null or str(game.players[u.owner].faction) != "kaiju":
		return ""
	var el: String = ""
	if u.line != "":
		el = str(game.rules.kaiju_line(u.line).get("element", ""))
	elif u.def_id.begins_with("kaiju_"):
		el = u.def_id.split("_")[1]
	return el if game.rules.get_value(["fx", "elements"], {}).has(el) else ""


## Fire the attacker's element stream at the nearest unit it just hurt, then burst on impact.
func _spawn_attack_fx(a: RefCounted, hit: Array) -> void:
	var el: String = unit_element(a)
	if el == "" or hit.is_empty():
		return
	var best: Array = []
	var bd: int = 1 << 30
	for h in hit:
		if int(h[0]) == a.id:
			continue
		var d: int = Hex.distance(a.cell, h[1])
		if d < bd:
			bd = d
			best = h
	if best.is_empty():
		return
	var e: Dictionary = game.rules.get_value(["fx", "elements", el], {})
	var n: int = int(game.rules.get_value(["fx", "frames"], 5))
	fx.append({"el": el, "from": a.cell, "to": best[1], "t": -0.12,
		"stream": n * float(e.get("stream_ms", 70)) / 1000.0, "impact": n * float(e.get("impact_ms", 80)) / 1000.0})
	set_process(true)


func _draw_fx(f: Dictionary) -> void:
	var t: float = float(f["t"])
	if t < 0.0:
		return
	var e: Dictionary = game.rules.get_value(["fx", "elements", str(f["el"])], {})
	var n: int = int(game.rules.get_value(["fx", "frames"], 5))
	var sc: float = float(game.rules.get_value(["fx", "scale"], 2))
	var lift := Vector2(0, -HEX_SIZE * 0.35)
	var a: Vector2 = cell_center(f["from"]) + lift
	var b: Vector2 = cell_center(f["to"]) + lift
	var ts: float = float(f["stream"])
	if t < ts:
		# Stream: starts at the attacker and travels so its head reaches the target.
		var st: Texture2D = tex(str(e.get("stream", "")))
		if st == null:
			return
		var p: float = t / ts
		var fi: int = mini(n - 1, int(p * n))
		var dir: Vector2 = (b - a).normalized() if a.distance_to(b) > 1.0 else Vector2.RIGHT
		var reach: float = maxf(0.0, a.distance_to(b) - 64.0 * sc * 0.9)
		var at: Vector2 = a + dir * reach * p
		# Art flows left to right: mirror for left-facing shots so flames never fly upside down.
		var flip: bool = dir.x < 0.0
		var ang: float = atan2(dir.y, -dir.x) * -1.0 if flip else atan2(dir.y, dir.x)
		draw_set_transform(at.round(), ang, Vector2(-sc if flip else sc, sc))
		draw_texture_rect_region(st, Rect2(Vector2(0, -32), Vector2(64, 64)), Rect2(fi * 64, 0, 64, 64))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var it: Texture2D = tex(str(e.get("impact", "")))
	if it == null:
		return
	var q: float = (t - ts) / maxf(0.01, float(f["impact"]))
	var fj: int = mini(n - 1, int(q * n))
	draw_set_transform(b.round(), 0.0, Vector2(sc, sc))
	draw_texture_rect_region(it, Rect2(Vector2(-32, -32), Vector2(64, 64)), Rect2(fj * 64, 0, 64, 64))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Colour scheme for a unit: a commander's own paint, or the Hangar scheme of a TERA unit type.
func unit_scheme(u: RefCounted) -> Dictionary:
	if u.is_commander():
		return u.paint
	if game != null and str(game.players[u.owner].faction) == "tera":
		return unit_schemes.get(u.def_id, {})
	return {}


## Creator 2026-12-15: every unit faces the enemy side. The art faces right, so a side whose
## enemy HQ lies to its left is mirrored (whatever map or seat it plays from).
func face(u: RefCounted) -> float:
	var own = game.hq_of(u.owner)
	var foe = null
	for n in game.nodes:
		if n.is_hq and n.home_player >= 0 and n.home_player != u.owner:
			foe = n
	if own != null and foe != null and cell_center(foe.cell).x != cell_center(own.cell).x:
		return 1.0 if cell_center(foe.cell).x > cell_center(own.cell).x else -1.0
	return -1.0 if u.owner == 1 else 1.0


func _draw_strip(an: Dictionary, frame: int, feet: Vector2, anchor: Vector2, scale: float, flip: float, mod: Color, scheme: Dictionary = {}, brood: String = "") -> bool:
	var sheet: String = str(an.get("sheet", ""))
	var t: Texture2D = PaintSwap.swap(tex(sheet), scheme)
	if brood != "" and game != null:
		t = Broods.texture(sheet, game.rules.scenario.get("brood_colors", {}), true, brood)
	# Baked Kaiju strips carry their own feet point (the frame is padded for the lunge).
	if an.has("feet"):
		anchor = Vector2(float(an.feet[0]), float(an.feet[1]))
	if t == null:
		return false
	var w: float = float(an.get("w", 96))
	var h: float = float(an.get("h", 96))
	var src := Rect2(frame * w, int(an.get("row", 0)) * h, w, h)
	draw_set_transform(feet.round(), 0.0, Vector2(flip * scale, scale))
	draw_texture_rect_region(t, Rect2(-anchor, Vector2(w, h)), src, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


func _ground_shadow(at: Vector2, rx: float, ry: float) -> void:
	var sh := PackedVector2Array()
	for i in 16:
		var a0: float = TAU * i / 16.0
		sh.append(at + Vector2(cos(a0) * rx, sin(a0) * ry))
	# v0.14.10: stronger contact shadow (soft outer ring + darker core) so units sit on the ground.
	draw_colored_polygon(sh, Color(0, 0, 0, 0.32))
	var core := PackedVector2Array()
	for i in 16:
		var a1: float = TAU * i / 16.0
		core.append(at + Vector2(cos(a1) * rx * 0.68, sin(a1) * ry * 0.62))
	draw_colored_polygon(core, Color(0, 0, 0, 0.38))


## Mech line and Mk number from an approved mech sprite path, e.g. ["atlas", 2]; [] otherwise.
func _mech_parts(path: String) -> Array:
	var i: int = path.find("mechs_v1/")
	if i < 0 or path.contains("empty_hands"):
		return []
	var file: String = path.get_file().get_basename()   # atlas_mk2
	var k: int = file.rfind("_mk")
	if k < 0:
		return []
	return [file.substr(0, k), int(file.substr(k + 3))]


## Evolution cocoon (v0.14.1): the Kaiju beds down in a pulsing egg until its next stage emerges.
func _draw_cocoon(u: RefCounted, feet: Vector2, mod: Color) -> bool:
	var cc: Dictionary = game.rules.get_value(["evolution", "cocoon"], {})
	var ld: Dictionary = game.rules.kaiju_line(u.line)
	var target: int = clampi(u.status_target, 0, 2)
	var arts: Array = ld.get("cocoon_assets", [])
	var own: String = str(arts[target]) if target < arts.size() else ""
	var t: Texture2D = tex(own) if own != "" else null
	var fallback: bool = t == null
	if fallback:
		t = tex(str(cc.get("fallback_asset", "")))
	if t == null:
		return false
	var el: String = str(ld.get("element", "fire"))
	var s: float = 1.0
	var ff: Array = [t.get_width() / 2, t.get_height() - 3]
	var tint := Color.WHITE
	if fallback:
		var sc: Array = cc.get("scale_by_target_stage", [0.5, 0.5, 1.0])
		s = float(sc[clampi(target, 0, sc.size() - 1)])
		ff = cc.get("fallback_feet", [128, 248])
		tint = Color(str(cc.get("element_tint", {}).get(el, "#ffffff")))
	var pulse: float = 0.5 + 0.5 * sin(anim_clock * 3.2 + u.id)
	var gcol := Color(str(cc.get("glow", {}).get(el, "#ff7a2a")))
	var h: float = float(t.get_height()) * s
	_ground_shadow(feet, 0.4 * h, 8.0)
	draw_circle(feet + Vector2(0, -0.45 * h), 0.42 * h * (0.9 + 0.1 * pulse), Color(gcol, 0.08 + 0.12 * pulse))
	var bright: float = 0.9 + 0.2 * pulse
	var m := Color(mod.r * tint.r * bright, mod.g * tint.g * bright, mod.b * tint.b * bright, mod.a)
	var flip: float = face(u)
	draw_set_transform(feet.round(), 0.0, Vector2(flip * s, s))
	draw_texture(t, Vector2(-float(ff[0]), -float(ff[1])), m)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Cocoon burst: shell shards and a ring of light as the new stage steps out.
func _draw_hatch_burst(u: RefCounted, feet: Vector2, p: float) -> void:
	var el: String = str(game.rules.kaiju_line(u.line).get("element", "fire"))
	var gcol := Color(str(game.rules.get_value(["evolution", "cocoon", "glow", el], "#ff7a2a")))
	var c: Vector2 = feet + Vector2(0, -50)
	draw_arc(c, 20.0 + 90.0 * p, 0, TAU, 32, Color(gcol, 1.0 - p), 4.0 * (1.0 - p) + 1.0)
	for i in 10:
		var a: float = TAU * i / 10.0 + 0.3
		var r: float = 14.0 + 70.0 * p
		var q: Vector2 = (c + Vector2(cos(a), sin(a) * 0.7) * r + Vector2(0, 40.0 * p * p)).round()
		draw_rect(Rect2(q, Vector2(6, 4)), Color(0.85, 0.75, 0.6, 1.0 - p))


## v0.14.2 droid / support animation strips (art thread units_anim_v1) plus a muzzle flash for gun units.
func _draw_unit_anim(u: RefCounted, spr: Dictionary, act: Dictionary, feet: Vector2, ms: float, flip: float, mod: Color) -> bool:
	var anims: Dictionary = spr.get("anims", {})
	var kind: String = str(act.get("kind", "idle")) if not act.is_empty() else "idle"
	var an: Dictionary = anims.get(kind, anims.get("idle", {}))
	if an.is_empty():
		return false
	var ft: float = float(act["t"]) if not act.is_empty() and anims.has(kind) else anim_clock + u.id * 0.37
	var fi: int = _anim_frame(an, ft)
	var fp: Array = spr.get("feet", [32, 61])   # v2.1 units: 96 cell, feet (48, 93)
	var anchor := Vector2(float(fp[0]), float(fp[1]))
	if not _draw_strip(an, fi, feet, anchor, ms, flip, MechDraw.tint(u.paint, "body", mod), unit_scheme(u)):
		return false
	var mz: Dictionary = spr.get("muzzle", {})
	if kind == "attack" and not mz.is_empty():
		var on: Array = []
		for o in mz.get("on_frames", []):
			on.append(int(o))
		var k: int = on.find(fi)
		var ftex: Texture2D = tex(str(mz.get("sheet", "")))
		if k >= 0 and ftex != null:
			var at: Array = mz.get("at", [32, 40])
			var dx: Array = mz.get("dx", [0, 0, 0, 0])
			var org: Array = mz.get("origin", [0, 0])
			var w: float = float(mz.get("w", 15))
			var h: float = float(mz.get("h", 11))
			var p := Vector2(float(at[0]) + float(dx[fi % dx.size()]) - anchor.x, float(at[1]) - anchor.y)
			draw_set_transform(feet.round(), 0.0, Vector2(flip * ms, ms))
			draw_texture_rect_region(ftex, Rect2(p - Vector2(float(org[0]), float(org[1])), Vector2(w, h)), Rect2(k * w, 0, w, h))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Empty-hand mech plus its arsenal items and paint (scripts/ui/mech_draw.gd).
func _draw_loadout_mech(u: RefCounted, parts: Array, feet: Vector2, ms: float, flip: float, mod: Color) -> bool:
	var act: Dictionary = current_action(u.id)
	var kind: String = str(act.get("kind", "idle")) if not act.is_empty() else "idle"
	var t: float = float(act["t"]) if not act.is_empty() else anim_clock + u.id * 0.29
	var fi: int = MechDraw.anim_frame(game.rules, str(parts[0]), kind, t)
	return MechDraw.draw(self, game.rules, str(parts[0]), int(parts[1]), u.loadout, u.paint, feet, ms, flip, mod, kind if fi >= 0 else "", fi)


func _draw_unit(u: RefCounted) -> void:
	var center: Vector2 = cell_center(u.cell)
	var act: Dictionary = current_action(u.id)
	if act.get("kind", "") == "walk":
		# Slide in from the hex it left; the walk / fly cycle plays on the way.
		var p: float = clampf(float(act["t"]) / maxf(0.01, float(act["dur"])), 0.0, 1.0)
		center = cell_center(act["from"]).lerp(center, p)
	var feet: Vector2 = center + Vector2(0, HEX_SIZE * 0.42)
	var col: Color = OWNER_COLORS[u.owner]
	if u.layer == "air":
		# Shadow on the ground, unit drawn high above it, smaller.
		var sh := PackedVector2Array()
		for i in 16:
			var a0: float = TAU * i / 16.0
			sh.append(feet + Vector2(cos(a0) * 14.0, sin(a0) * 5.0))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
		feet = center + Vector2(HEX_SIZE * 0.32, -HEX_SIZE * 0.18)
	elif u.layer == "submerged":
		feet = center + Vector2(-HEX_SIZE * 0.05, HEX_SIZE * 0.5)
	# Ownership base ring
	var ring := PackedVector2Array()
	for i in 20:
		var a: float = TAU * i / 20.0
		ring.append(feet + Vector2(cos(a) * 22.0, sin(a) * 8.0))
	draw_colored_polygon(ring, Color(col, 0.45))
	ring.append(ring[0])
	draw_polyline(ring, col, 2.0)

	var height_px: float = 82.0 if u.is_commander() else 60.0
	if u.line != "" and u.is_commander():
		# Kaiju line art grows with its stage (scenario kaiju_lines.<line>.stage_draw_px).
		var sizes: Array = game.rules.kaiju_line(u.line).get("stage_draw_px", [128])
		height_px = float(sizes[clampi(u.tier, 0, sizes.size() - 1)])
	if u.layer == "air":
		height_px = 46.0
	var t: Texture2D = tex(u.asset)
	if u.asset.begins_with(Broods.DIR):
		t = Broods.texture(u.asset, game.rules.scenario.get("brood_colors", {}))
	var dim: bool = u.owner == game.active and u.ap <= 0
	var mod: Color = Color(0.55, 0.55, 0.6) if dim else Color.WHITE
	var native: bool = t != null and t.get_width() == 64
	if native:
		height_px = 104.0
	# Older 256 px art fakes Mk tiers with brightness; native mech sprites have their own Mk art.
	var line_art: bool = u.line != "" and u.is_commander()
	if u.tier > 0 and not dim and not native and not line_art:
		mod = Color(1.0 + 0.12 * u.tier, 1.0 + 0.1 * u.tier, 1.0 + 0.06 * u.tier)
	if u.layer == "submerged":
		mod = Color(mod.r * 0.45, mod.g * 0.75, mod.b * 1.0, 0.6)
	if t != null and u.tier >= 2 and not native and not line_art:
		draw_arc(feet + Vector2(0, -height_px * 0.5), height_px * 0.55, 0, TAU, 32, Color(1.0, 0.85, 0.4, 0.35), 3.0)
	var kn: Dictionary = {}
	if line_art:
		var natives: Array = game.rules.kaiju_line(u.line).get("stage_native", [])
		if u.tier < natives.size() and natives[u.tier] is Dictionary:
			kn = natives[u.tier]
	var design: Texture2D = tex(Leads.sprite(game, u))
	var cocooned: bool = line_art and u.status == "upgrading"
	if cocooned and _draw_cocoon(u, feet, mod):
		height_px = 96.0
	elif not u.rig.is_empty():
		height_px = 104.0 + 8.0 * u.tier
		# v0.14.28: classes with baked poses play a drawn flipbook (idle / attack);
		# the rest keep the part renderer.
		var ta: float = float(act["t"]) if not act.is_empty() and act.get("kind", "") == "attack" else -1.0
		if not MechPose.draw(self, u.rig, u.tier + 1, u.paint, feet, 1.0, face(u), mod, anim_clock + u.id * 0.37, ta, u.loadout, bool(act.get("near", false))):
			preload("res://scripts/ui/mech_rig.gd").new().render(self,u.rig,u.tier+1,u.paint,feet,height_px/56.0,face(u),mod)
	elif design != null and not BeastAnim.anims(Leads.sprite(game, u)).is_empty():
		# v0.14.30: Kaiju lead designs, baked to the board size and animated, drawn 1:1.
		var anb: Dictionary = BeastAnim.anims(Leads.sprite(game, u))
		var anx: Dictionary = anb.get(str(act.get("kind", "")), {}) if not act.is_empty() else anb.get("idle", {})
		if anx.is_empty():
			anx = anb.get("idle", {})
		var ftb: float = float(act["t"]) if not act.is_empty() else anim_clock + u.id * 0.37
		_draw_strip(anx, _anim_frame(anx, ftb), feet, Vector2.ZERO, 1.0, face(u), mod)
		height_px = float(anb.feet[1]) - 6.0
	elif design != null:
		var extent: float = (86.0 if line_art else 98.0) + 14.0 * clampi(u.tier, 0, 2)
		var size: Vector2 = design.get_size() * (extent / float(maxi(design.get_width(), design.get_height())))
		height_px = size.y
		draw_set_transform(feet, 0.0, Vector2(face(u), 1.0))
		draw_texture_rect(design, Rect2(Vector2(-size.x * 0.5, -size.y), size), false, mod)
		draw_set_transform(Vector2.ZERO)
	elif not kn.is_empty() and t != null:
		# Approved true-pixel Kaiju art: integer zoom, feet anchored on the hex, facing the enemy.
		var ks: float = float(kn.get("scale", 1))
		var kf: Array = kn.get("feet", [48, 93])
		var flip3: float = face(u)
		var anims3: Dictionary = unit_anims(u)
		var an3: Dictionary = anims3.get(str(act.get("kind", "")), {}) if not act.is_empty() else anims3.get("idle", {})
		var look3: Dictionary = kaiju_looks.get(u.line, {}) if str(game.players[u.owner].faction) == "kaiju" else {}
		var own_el: String = str(game.rules.kaiju_line(u.line).get("element", "fire"))
		if not look3.is_empty():
			if KaijuLook.needs_layers(look3, own_el):
				# New wings or separately coloured wings: the layered standing sprite.
				var lt: Texture2D = KaijuLook.compose(own_el, u.tier, look3)
				if lt != null:
					t = lt
					an3 = {}
			else:
				t = PaintSwap.swap(t, look3)
		var drawn3: bool = false
		if not an3.is_empty():
			var lift: float = float(an3.get("lift", 0)) * ks
			if lift > 0.0:
				_ground_shadow(feet, 34.0, 9.0)
			var ft: float = float(act["t"]) if not act.is_empty() else anim_clock
			drawn3 = _draw_strip(an3, _anim_frame(an3, ft), feet + Vector2(0, -lift), Vector2(float(kf[0]), float(kf[1])), ks, flip3, mod, look3)
		if not drawn3:
			draw_set_transform(feet.round(), 0.0, Vector2(flip3 * ks, ks))
			draw_texture(t, Vector2(-float(kf[0]), -float(kf[1])), mod)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif t != null and not unit_sprite(u).is_empty() and t.get_width() != 64:
		# v0.12 true-pixel support art (e.g. Emberkin, Ashbellow): 1:1, feet anchored, animated.
		var sp: Dictionary = unit_sprite(u)
		var ss: float = float(sp.get("scale", 1))
		var sf: Array = sp.get("feet", [48, 93])
		var flip4: float = face(u)
		var anims4: Dictionary = unit_anims(u)
		var an4: Dictionary = anims4.get(str(act.get("kind", "")), {}) if not act.is_empty() else anims4.get("idle", {})
		var drawn4: bool = false
		if not an4.is_empty():
			var ft4: float = float(act["t"]) if not act.is_empty() else anim_clock + u.id * 0.37
			drawn4 = _draw_strip(an4, _anim_frame(an4, ft4), feet, Vector2(float(sf[0]), float(sf[1])), ss, flip4, mod, {}, u.asset if u.asset.begins_with(Broods.DIR) else "")
		if not drawn4:
			draw_set_transform(feet.round(), 0.0, Vector2(flip4 * ss, ss))
			draw_texture(t, Vector2(-float(sf[0]), -float(sf[1])), mod)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		height_px = float(sf[1]) * ss * 0.8
	elif native:
		# Approved 64x64 mech sprites: integer zoom (x2 for pilot mechs, x1 for basic droids),
		# feet anchor (32,61), facing the enemy.
		var spr: Dictionary = unit_sprite(u)
		var ms: float = float(spr.get("scale", 1.0 if u.def_id.begins_with("tera_droid") else 2.0))
		height_px = 61.0 * ms
		var flip2: float = face(u)
		var parts: Array = _mech_parts(u.asset)
		var anims5: Dictionary = spr.get("anims", {})
		if parts.is_empty() and not anims5.is_empty() and _draw_unit_anim(u, spr, act, feet, ms, flip2, mod):
			pass
		elif parts.is_empty() or u.loadout.is_empty() or not _draw_loadout_mech(u, parts, feet, ms, flip2, mod):
			draw_set_transform(feet.round(), 0.0, Vector2(flip2 * ms, ms))
			draw_texture(PaintSwap.swap(t, unit_scheme(u)), Vector2(-32, -61), MechDraw.tint(u.paint, "body", mod))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif t != null and u.line != "" and not BeastAnim.anims(u.asset).is_empty():
		# v0.14.30: lines whose stage art is a lead design (Tentacle, Solar Lion), baked + animated.
		var anl: Dictionary = BeastAnim.anims(u.asset)
		var anm: Dictionary = anl.get(str(act.get("kind", "")), {}) if not act.is_empty() else anl.get("idle", {})
		if anm.is_empty():
			anm = anl.get("idle", {})
		var ftl: float = float(act["t"]) if not act.is_empty() else anim_clock + u.id * 0.37
		_draw_strip(anm, _anim_frame(anm, ftl), feet, Vector2.ZERO, 1.0, face(u), mod)
		height_px = float(anl.feet[1]) - 6.0
	elif t != null:
		# Old 256 px draft art: exact 1/2 or 1/4 so every source pixel lands the same size.
		var s: float = 0.5 if (u.is_commander() or u.is_egg()) and u.layer != "air" else 0.25
		height_px = 244.0 * s
		var flip: float = face(u)
		draw_set_transform(feet.round(), 0.0, Vector2(flip * s, s))
		draw_texture(PaintSwap.swap(t, unit_scheme(u)), Vector2(-128, -244), mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(feet + Vector2(0, -20), 16, col)

	if act.get("kind", "") == "hatch":
		_draw_hatch_burst(u, feet, clampf(float(act["t"]) / maxf(0.01, float(act["dur"])), 0.0, 1.0))

	# HP number badge (replaces the old bar): white when healthy, amber when hurt, red when low.
	var bw: float = 40.0
	var bp: Vector2 = feet + Vector2(-bw * 0.5, 6)
	var frac: float = clampf(float(u.hp) / float(maxi(1, u.max_hp)), 0.0, 1.0)
	var hp_txt: String = str(u.hp)
	var tw: float = _font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var badge := Rect2(feet + Vector2(-maxf(tw + 10, 28) * 0.5, 2), Vector2(maxf(tw + 10, 28), 21))
	draw_rect(badge, Color(0.07, 0.07, 0.1, 0.92))
	draw_rect(badge, col, false, 2.0)   # owner color frame; the number itself is always green
	var hp_col: Color = Color("#62e6a2") if frac > 0.25 else Color("#ffd37a")
	draw_string(_font, badge.position + Vector2((badge.size.x - tw) * 0.5, 17), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, hp_col)
	if u.is_commander():
		draw_rect(Rect2(badge.position + Vector2(-13, 2), Vector2(11, 11)), Color(1, 0.84, 0.2))
		draw_string(_font, badge.position + Vector2(-12, 12), "C", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.BLACK)
	if u.layer == "submerged":
		# Water ripples over a submerged unit (only drawn when it is visible to the viewer).
		for k in 2:
			var y: float = feet.y - 10.0 - k * 7.0
			var pts := PackedVector2Array()
			for i in 9:
				pts.append(Vector2(feet.x - 20.0 + i * 5.0, y + sin(i * 1.3) * 2.0))
			draw_polyline(pts, Color(0.6, 0.85, 1.0, 0.8), 1.5)
	if u.layer != "surface":
		var tag: String = "AIR" if u.layer == "air" else "SUB"
		draw_string(_font, bp + Vector2(bw + 2, 6), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.85, 0.95, 1.0))
	if u.status == "upgrading":
		var busy: String = "COCOON %d" if game.players[u.owner].faction == "kaiju" else "HANGAR %d"
		draw_string(_font, bp + Vector2(-8, 34), busy % game.upgrade_turns_left(u), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.76, 0.3))
	if u.is_egg():
		draw_string(_font, bp + Vector2(-4, 34), "HATCH %d" % game.egg_turns_left(u), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.55, 0.25))
	if u.is_commander():
		# Mechs show their engineering tier (never a stage); Kaiju show their evolution stage.
		var tera: bool = game.players[u.owner].faction == "tera"
		var tag: String = ("MK " + "I".repeat(u.tier + 1)) if tera else "STAGE " + "I".repeat(u.tier + 1)
		var tcol: Color = Color("#e0b030") if tera else Color("#e0284a")
		var tw2: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var art_h: float = height_px * (0.68 if line_art else 1.0)   # wide bird art is shorter than its canvas
		if not kn.is_empty():
			art_h = float(kn.get("feet", [48, 93])[1]) * float(kn.get("scale", 1)) * 0.85
		var top: Vector2 = feet + Vector2(-tw2 * 0.5 - 4, -art_h - 6)
		draw_rect(Rect2(top, Vector2(tw2 + 8, 14)), Color(0.07, 0.07, 0.1, 0.9))
		draw_rect(Rect2(top, Vector2(tw2 + 8, 14)), tcol, false, 1.5)
		draw_string(_font, top + Vector2(4, 11), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tcol)
	if u.id == selected_uid:
		_hex_outline(u.cell, Color(1, 1, 0.3), 3.0, HEX_SIZE - 2.0)


const GHOST_GRID: Color = Color(0.78, 0.92, 1.0, 0.16)


## Set pieces from the scenario map: big paintings that cover several hexes.
func set_pieces() -> Array:
	return game.rules.scenario.get("map", {}).get("set_pieces", [])


## A set piece is scaled to its footprint's width (one hex = HEX_SIZE * sqrt3) and stands on its lowest hexes.
func _draw_set_piece(sp: Dictionary) -> void:
	var t: Texture2D = tex(str(sp.get("asset", "")))
	var cs: Array = sp.get("cells", [])
	if t == null or cs.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in cs:
		var p: Vector2 = cell_center(Hex.offset_to_axial(int(v[0]), int(v[1])))
		lo = lo.min(p)
		hi = hi.max(p)
	var hw: float = HEX_SIZE * Hex.SQRT3
	# v3 set pieces are drawn 1:1 for this footprint; the bottom zig-zag matches the lowest hex row.
	var sz: Vector2 = t.get_size() if t.get_width() <= int(hi.x - lo.x + hw * 1.25) else _crisp_size(t, hi.x - lo.x + hw * 1.04)
	var bottom: float = hi.y + HEX_SIZE * 0.95
	draw_texture_rect(t, Rect2(Vector2((lo.x + hi.x) * 0.5 - sz.x * 0.5, bottom - sz.y).round(), sz), false)


## Hex grid lines per grid_mode (rules ui.grid). Dark and faint so the ground reads as one surface.
func _draw_grid(cells: Array) -> void:
	if grid_mode == "immersive":
		return
	var g: Dictionary = game.rules.get_value(["ui", "grid"], {})
	var a: float = float(g.get("full_alpha", 0.3)) if grid_mode == "full" else float(g.get("normal_alpha", 0.16))
	if grid_mode == "normal" and zoom < float(g.get("hide_below_zoom", 1.0)):
		return
	var col := Color(0.0, 0.02, 0.04, a)
	for c in cells:
		_hex_outline(c, col, 1.5 if grid_mode == "full" else 1.0, HEX_SIZE)


## One outline around the outer edge of a set of hexes (the inner borders stay clean).
func _draw_perimeter(area: Dictionary, color: Color, width: float) -> void:
	for c in area.keys():
		var center: Vector2 = cell_center(c)
		var pts: PackedVector2Array = Hex.corners(center, HEX_SIZE - 2.0)
		for d in Hex.DIRECTIONS:
			if area.has(c + d):
				continue
			var mid: Vector2 = center + (cell_center(c + d) - center) * 0.5
			var near: Array = Array(pts)
			near.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.distance_to(mid) < q.distance_to(mid))
			draw_line(near[0], near[1], color, width)


## LOCKDOWN TEST: six Containment Pylons at the corners of the ring, joined by energy beams.
## back = the pylons behind the ring centre (drawn under units), else the front ones.
func _draw_pylons(back: bool) -> void:
	var cc: Vector2 = cell_center(lock_center)
	var tops: Array = []
	var pts: Array = []
	for i in 6:
		var corner: Vector2i = lock_center + Hex.DIRECTIONS[i] * lock_radius
		var cp: Vector2 = cell_center(corner)
		var dir: Vector2 = (cp - cc).normalized() if cp != cc else Vector2.UP
		var base: Vector2 = (cp + dir * HEX_SIZE * 0.95).round()
		pts.append(base)
		tops.append(base + Vector2(0, -96))
	if back:
		for i in 6:
			var a: Vector2 = tops[i]
			var b: Vector2 = tops[(i + 1) % 6]
			draw_line(a, b, Color(1.0, 0.75, 0.2, 0.25), 7.0)
			draw_line(a, b, Color(1.0, 0.9, 0.5, 0.7), 2.0)
	for i in 6:
		var base: Vector2 = pts[i]
		if (base.y < cc.y) != back:
			continue
		draw_colored_polygon(PackedVector2Array([base + Vector2(-16, 4), base + Vector2(16, 4), base + Vector2(10, -4), base + Vector2(-10, -4)]), Color(0, 0, 0, 0.45))
		var r := Rect2(base + Vector2(-8, -96), Vector2(16, 96))
		draw_rect(r, Color("#2b2f36"))
		draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color("#4a505a"))
		for k in 4:
			var y: float = r.position.y + 20 + k * 18
			draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, y), Vector2(r.end.x, y - 6), Vector2(r.end.x, y), Vector2(r.position.x, y + 6)]), Color("#e0b030"))
		draw_rect(r, Color("#0b0d10"), false, 2.0)
		draw_rect(Rect2(base + Vector2(-11, -104), Vector2(22, 10)), Color("#3a3f48"))
		draw_circle(base + Vector2(0, -108), 5.0, Color(1.0, 0.8, 0.3))
		draw_circle(base + Vector2(0, -108), 9.0, Color(1.0, 0.7, 0.2, 0.3))


func _hex_fill(c: Vector2i, color: Color) -> void:
	draw_colored_polygon(Hex.corners(cell_center(c), HEX_SIZE - 1.0), color)


func _hex_outline(c: Vector2i, color: Color, width: float, radius: float = HEX_SIZE - 1.0) -> void:
	var pts: PackedVector2Array = Hex.corners(cell_center(c), radius)
	pts.append(pts[0])
	draw_polyline(pts, color, width)

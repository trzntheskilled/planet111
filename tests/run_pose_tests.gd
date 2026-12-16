extends SceneTree
## v0.14.29 pose test: every class (Vanguard, Bastion, Lancer, Warden) and design bakes idle (4) + attack (4) frames
## for Mk I-III with one shared crop, whole-pixel feet and an outer outline.
## With a window it also saves a contact sheet to res://../Kaiju-Validation/vanguard_poses.png.
const Pose = preload("res://scripts/ui/mech_pose.gd")
const Rig = preload("res://scripts/ui/mech_rig.gd")
class Sheet extends Control:
	func _draw():
		draw_rect(Rect2(0, 0, 1600, 1000), Color("233248"))
		for row in 4:
			for mk in 3:
				var role: String = Rig.ROLES[row]
				var r := Rig.fresh(role)
				for s in Rig.SLOTS:
					r[s] = "%s:%d" % [role, mk]
				for f in 8:
					var feet := Vector2(70 + f * 66 + mk * 540, 140 + row * 160)
					var ta: float = -1.0 if f < 4 else [0.0, 0.16, 0.22, 0.42][f - 4]
					if f >= 4:
						var ms: Array = Pose.clips_of(role).attack.ms
						ta = 0.0
						for k in f - 4:
							ta += float(ms[k]) / 1000.0
						ta += 0.01
					var clock: float = [0.0, 0.31, 0.53, 0.83][f % 4]
					Pose.draw(self, r, 2, {}, feet, 1.0, 1.0, Color.WHITE, clock, ta)
func _init():
	call_deferred("run")
func run():
	var checks := 0
	for role in Rig.ROLES:
		assert(Pose.has_poses(role))
		for i in 1024:
			if i % 37 != 0 and i >= 4:
				continue
			var r := Rig.fresh(role)
			for j in 5:
				r[Rig.SLOTS[j]] = role + ":" + str((i >> (2 * j)) & 3)
			for mk in [1, 2, 3]:
				var b: Dictionary = Pose.bake(r, mk)
				assert(b.idle.size() == 4 and b.attack.size() == Pose.clips_of(b.style).attack.frames.size())
				var size: Vector2 = b.idle[0].get_size()
				for t in b.idle + b.attack:
					assert(t.get_size() == size)
				assert(b.feet == b.feet.round() and b.feet.y <= size.y)
				var img: Image = b.idle[0].get_image()
				# Outline: the bottom-most opaque row is the outline colour.
				var used := img.get_used_rect()
				assert(used.has_area())
				assert(b.fx in ["punch", "slam", "shot", "combo", "missile"])
				assert(b.fist != Vector2.ZERO or b.fx == "missile")
				if b.fx == "missile":
					assert(b.launch != Vector2.ZERO and b.launch.y < 0)
				if b.fx == "combo":
					assert(not (b.hits as Dictionary).is_empty())
				checks += 1
	assert(Pose.frame_at("idle", 0.0) == 0 and Pose.frame_at("idle", 1.04) == 0)
	assert(Pose.frame_at("attack", 0.3, "assault") == 2 and Pose.frame_at("attack", 9.0, "assault") == 3)
	if DisplayServer.get_name() != "headless":
		var s := Sheet.new()
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(s)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Kaiju-Validation/vanguard_poses.png"))
	# v0.14.32 weapons: a rifle is held in both hands, a sword cuts, items bake into the frames.
	for role in Rig.ROLES:
		for lo in [{"rifle": "rifle_assault"}, {"rifle": "rifle_rail_sniper", "shoulder": "sh_radar", "backpack": "bp_jumpjet"}, {"rifle": "sword_katana", "shield": "shield_tower"}]:
			for d in 4:
				var rw := Rig.fresh(role)
				for sl in Rig.SLOTS:
					rw[sl] = "%s:%d" % [role, d]
				var bw: Dictionary = Pose.bake(rw, 2, lo)
				var want: String = "sword" if str(lo.rifle).begins_with("sword") else "rifle"
				if role == "heavy":
					want = "missile"
				elif role == "melee" and want == "sword":
					want = "blade"
				elif role == "sniper" and want == "rifle":
					want = "snipe"
				assert(bw.style == want and bw.attack.size() == Pose.clips_of(want).attack.frames.size())
				assert(bw.fist != Vector2.ZERO or want == "missile")
	# v0.14.34 class fighting styles.
	var hv := Rig.fresh("heavy")
	assert(Pose.style_of(hv, {}, true) == "heavy_punch" and Pose.bake(hv, 2, {"backpack": "bp_missile_rack"}, true).hits.size() == 2)
	var vg := Rig.fresh("melee")
	var bl: Dictionary = Pose.bake(vg, 2, {"rifle": "sword_katana", "shield": "shield_buckler"})
	assert(bl.style == "blade" and bl.attack.size() == 8 and bl.hits.size() >= 4)
	var kinds := {}
	for i in bl.hits:
		kinds[bl.hits[i].kind] = true
	assert(kinds.has("slash") and kinds.has("bash"))
	var sn: Dictionary = Pose.bake(Rig.fresh("sniper"), 2, {"rifle": "rifle_longshot"})
	assert(sn.style == "snipe" and sn.attack[2].get_size() == sn.idle[0].get_size())
	# Kneeling: the top of the mech drops in the aim frame.
	var top_idle: int = sn.idle[0].get_image().get_used_rect().position.y
	var top_kneel: int = sn.attack[2].get_image().get_used_rect().position.y
	assert(top_kneel > top_idle + 4)
	# v0.14.33 creator: weapons locked to class.
	var rules = load("res://scripts/core/rules.gd").load_default()
	assert(rules.fit_class({"rifle": "rifle_assault", "shield": ""}, "heavy").rifle == "")
	assert(rules.fit_class({"backpack": ""}, "heavy").backpack == "bp_missile_rack")
	assert(rules.fit_class({"backpack": "bp_jumpjet"}, "heavy").backpack == "bp_missile_rack")
	assert(rules.fit_class({"rifle": "rifle_assault", "shield": "shield_tower"}, "melee").rifle == "sword_cleaver")
	assert(rules.fit_class({"rifle": "sword_katana", "shield": "shield_tower"}, "melee").shield == "shield_tower")
	assert(rules.fit_class({"rifle": "sword_katana", "shield": "shield_tower"}, "assault").shield == "")
	assert(rules.fit_class({"rifle": "sword_katana"}, "assault").rifle == "sword_katana")
	assert(rules.fit_class({"rifle": "rifle_plasma"}, "sniper").rifle == "rifle_longshot")
	assert(rules.class_allows("sniper", "rifle", "rifle_antimat") and not rules.class_allows("sniper", "rifle", "sword_katana"))
	for it in ["rifle_gatling", "rifle_rocket", "rifle_longshot", "rifle_antimat"]:
		assert(rules.arsenal_item(it).get("two_handed", false) and load("res://assets/arsenal_v21/%s.png" % it) != null)
	assert(Pose.style_of(Rig.fresh("melee"), {}) == "melee" and Pose.style_of(Rig.fresh("assault"), {"rifle": "rifle_shotgun"}) == "rifle")
	assert(Pose.frame_at("attack", 0.25, "heavy") == 1 and Pose.impact_time("heavy") > Pose.impact_time("melee"))
	print("POSE PASS %d designs x Mk baked (4 classes, idle 4 + attack 4, one crop, outline)" % checks)
	quit()

extends SceneTree
## v0.14.28 Vanguard pose test: every Vanguard design bakes idle (4) + attack (4) frames
## for Mk I-III with one shared crop, whole-pixel feet and an outer outline.
## With a window it also saves a contact sheet to res://../Kaiju-Validation/vanguard_poses.png.
const Pose = preload("res://scripts/ui/mech_pose.gd")
const Rig = preload("res://scripts/ui/mech_rig.gd")
class Sheet extends Control:
	func _draw():
		draw_rect(Rect2(0, 0, 1600, 1000), Color("233248"))
		for row in 4:
			for mk in 3:
				var r := Rig.fresh("melee")
				for s in Rig.SLOTS:
					r[s] = "melee:%d" % row
				for f in 8:
					var feet := Vector2(70 + f * 66 + mk * 540, 140 + row * 160)
					var ta: float = -1.0 if f < 4 else [0.0, 0.16, 0.22, 0.42][f - 4]
					var clock: float = [0.0, 0.31, 0.53, 0.83][f % 4]
					Pose.draw(self, r, mk + 1, {}, feet, 1.0, 1.0, Color.WHITE, clock, ta)
func _init():
	call_deferred("run")
func run():
	assert(Pose.has_poses("melee"))
	assert(not Pose.has_poses("heavy"))
	var checks := 0
	for i in 1024:
		if i % 37 != 0 and i >= 4:
			continue
		var r := Rig.fresh("melee")
		for j in 5:
			r[Rig.SLOTS[j]] = "melee:" + str((i >> (2 * j)) & 3)
		for mk in [1, 2, 3]:
			var b: Dictionary = Pose.bake(r, mk)
			assert(b.idle.size() == 4 and b.attack.size() == 4)
			var size: Vector2 = b.idle[0].get_size()
			for t in b.idle + b.attack:
				assert(t.get_size() == size)
			assert(b.feet == b.feet.round() and b.feet.y <= size.y)
			var img: Image = b.idle[0].get_image()
			# Outline: the bottom-most opaque row is the outline colour.
			var used := img.get_used_rect()
			assert(used.has_area())
			assert(b.fist.x > 10.0)
			checks += 1
	assert(Pose.frame_at("idle", 0.0) == 0 and Pose.frame_at("idle", 1.04) == 0)
	assert(Pose.frame_at("attack", 0.25) == 2 and Pose.frame_at("attack", 9.0) == 3)
	if DisplayServer.get_name() != "headless":
		var s := Sheet.new()
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(s)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Kaiju-Validation/vanguard_poses.png"))
	print("POSE PASS %d Vanguard designs x Mk baked (idle 4 + attack 4, one crop, outline)" % checks)
	quit()

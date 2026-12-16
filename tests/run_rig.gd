extends SceneTree
const Rig=preload("res://scripts/ui/mech_rig.gd")
const Oni=preload("res://scripts/core/oni.gd")
const Game=preload("res://scripts/core/game_engine.gd")
const Rules=preload("res://scripts/core/rules.gd")
func _init():
	call_deferred("run")
func run():
	preload("res://scripts/front_end/storage.gd").root="user://rig_test"
	preload("res://scripts/front_end/pilot_roster.gd").clear_saved()
	for role in Rig.ROLES:
		var r=Rig.fresh(role)
		for i in 1024:
			for j in 5: r[Rig.SLOTS[j]]=role+":"+str((i>>(2*j))&3)
			assert(Rig.valid(r,role))
		for s in Rig.SLOTS:
			for other in Rig.ROLES:
				if other == role: continue
				r[s]=other+":1"
				assert(not Rig.valid(r,role))
			r[s]=role+":0"
		# Creator 2026-12-16: no cross-training, a whole other-class frame is refused too.
		for other in Rig.ROLES:
			if other != role:
				assert(not Rig.valid(Rig.fresh(other),role))
	var scene=load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.menu_root.hangar_btn.pressed.emit()
	await process_frame
	var h=scene.hangar
	var p=h._pilot()
	var native=Rig.Kit.role(p.look)
	for other in Rig.ROLES:
		if other != native:
			h.select_rig(other)
			assert(p.get("rig",{}).get("role","")!=other)
	h.select_rig(native)
	assert(p.rig.role==native)
	h.cycle_part(1,"head")
	h.cycle_part(2,"left_arm")
	h.cycle_part(3,"right_arm")
	h.cycle_part(1,"legs")
	h.preview.moving=true
	h.preview.phase=1.5
	assert(h.save_hangar())
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Kaiju-Validation/rig.png"))
	h.buttons.back.pressed.emit()
	await process_frame
	scene.menu_root.show_new_battle()
	scene.menu_root._choose_pilot(p.id)
	scene._start("hotseat",false)
	await process_frame
	var found=false
	for u in scene.game.units_of(0):
		if not u.is_commander(): continue
		assert(u.rig==p.rig and u.oni.native==native)
		for i in 9: Oni.advance(u)
		assert(u.oni.level==4 and u.oni.powers.size()==4)
		var g=Game.new()
		assert(g.load_state(Rules.load_default(),scene.game.save_state(),[]).ok)
		for v in g.units_of(0):
			if v.is_commander():
				assert(v.rig==u.rig and v.oni.powers==u.oni.powers)
				found=true
	assert(found)
	print("RIG PASS 1024 own-class combinations per class (no cross-training), rejects, mixed frame save, 3 mutations")
	quit()

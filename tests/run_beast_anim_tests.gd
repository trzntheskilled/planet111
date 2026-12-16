extends SceneTree
## v0.14.30: every baked Kaiju / monster flipbook (broods, water / wind / earth birds, Kaiju
## lead designs) loads, has 4 idle + 4 attack frames in one strip, and feet inside the frame.
const BeastAnim = preload("res://scripts/ui/beast_anim.gd")
const Leads = preload("res://scripts/front_end/lead_designs.gd")
func _init():
	call_deferred("run")
func run():
	var n := 0
	var paths: Array[String] = []
	for el in ["fire", "water", "earth", "wind", "energy", "void"]:
		for i in 6:
			paths.append("assets/units/broods/%s_%d.png" % [el, i])
	for el in ["water", "wind", "earth"]:
		for s in [1, 2, 3]:
			paths.append("assets/units/kaiju_v2/ashwing_s%d_%s.png" % [s, el])
	for b in Leads.BEASTS:
		if b == "":
			continue
		for s in 3:
			paths.append("assets/units/leads/%s_%d.png" % [b, s])
	for p in paths:
		var a: Dictionary = BeastAnim.anims(p)
		assert(not a.is_empty(), p)
		for k in ["idle", "walk", "attack"]:
			var st: Dictionary = a[k]
			var t: Texture2D = load("res://" + str(st.sheet))
			assert(t != null and t.get_width() == int(st.w) * 6 and t.get_height() >= int(st.h) * 2, p)
			assert(int(st.frames) == st.ms.size() and int(st.frames) >= 4)
			assert(t.get_height() >= int(st.h) * (int(st.row) + 1))
			assert(float(st.feet[1]) <= float(st.h) and float(st.feet[0]) < float(st.w))
		assert(a.attack.row == 1 and a.idle.row == 0 and a.idle.loop and not a.attack.loop)
		n += 1
	assert(BeastAnim.anims("assets/units/leads/jackrabbit_0.png").is_empty())
	# Birds really fly: their walk row is a 6-frame flap with a lift.
	var bird: Dictionary = BeastAnim.anims("assets/units/kaiju_v2/ashwing_s2_wind.png")
	assert(int(bird.walk.row) == 2 and int(bird.walk.frames) == 6 and int(bird.walk.get("lift", 0)) > 0)
	assert(int(bird.idle.frames) == 6)
	print("BEAST ANIM PASS %d Kaiju flipbooks (idle 6 + attack 4, birds flap 6)" % n)
	quit()

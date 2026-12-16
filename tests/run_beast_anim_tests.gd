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
			assert(t != null and t.get_width() == int(st.w) * 4 and t.get_height() == int(st.h) * 2, p)
			assert(int(st.frames) == 4 and st.ms.size() == 4)
			assert(float(st.feet[1]) <= float(st.h) and float(st.feet[0]) < float(st.w))
		assert(a.attack.row == 1 and a.idle.row == 0 and a.idle.loop and not a.attack.loop)
		n += 1
	assert(BeastAnim.anims("assets/units/leads/jackrabbit_0.png").is_empty())
	print("BEAST ANIM PASS %d Kaiju flipbooks (idle 4 + attack 4)" % n)
	quit()

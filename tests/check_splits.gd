extends SceneTree
func _init():
	for role in ["heavy","melee","sniper","assault"]:
		var out:=Image.create(1440,760,false,Image.FORMAT_RGBA8)
		out.fill(Color("51677c"))
		for i in 12:
			var f=load("res://assets/units/rig/%s_%d_%d.res"%[role,i/3,i%3+1])
			var j:=0
			for slot in ["head","chest","right_arm","left_arm","legs"]:
				var t:Image=f.get_meta(slot).get_image()
				t.resize(roundi(t.get_width()*0.63),roundi(t.get_height()*0.63),Image.INTERPOLATE_NEAREST)
				out.blend_rect(t,Rect2i(Vector2i.ZERO,t.get_size()),Vector2i(120*i+60,152*j+76)-t.get_size()/2)
				j+=1
		out.save_png(ProjectSettings.globalize_path("res://../Kaiju-Validation/"+role+"-split.png"))
	quit()

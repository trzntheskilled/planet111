extends SceneTree
const Rig=preload("res://scripts/ui/mech_rig.gd")
class Gallery extends Control:
	var mode:=0
	func _draw():
		draw_rect(Rect2(0,0,1280,800),Color("233248"))
		for i in 4:
			var role:String=["melee","heavy","sniper","assault"][i]
			for j in 4:
				var r:=Rig.fresh(role)
				for k in 5:
					r[Rig.SLOTS[k]]=role+":"+str((j+(k if mode>=3 else 0))%4)
				var angle:=0.3 if mode==4 else 0.0
				Rig.new().render(self,r,1+mode%3,{},Vector2(160+320*i,196+j*200),3.24,1,Color.WHITE,{"left_arm":-angle,"right_arm":angle})
func _init():
	call_deferred("run")
func run():
	var g:=Gallery.new()
	root.add_child(g)
	g.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 6:
		g.mode=i
		g.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Kaiju-Validation/parts%d.png"%i))
	print("GALLERY PASS")
	quit()


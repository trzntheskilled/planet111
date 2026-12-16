extends SceneTree
# Offline Godot sprite atlas import. Source pixels remain in sheet coordinates
# until cropping so matched parts reconstruct the original pose losslessly.
const OUT="res://assets/units/rig/"
const XS=[0,365,707,1086]
const YS=[0,351,690,1035,1448]
func points(s:String)->PackedVector2Array:
	var nums=s.split_floats(" ",false)
	var result:=PackedVector2Array()
	for k in range(0,nums.size(),2): result.append(Vector2(nums[k],nums[k+1]))
	return result

func seam(path:PackedVector2Array,y:int,fallback:int)->int:
	if y>path[-1].y: return fallback
	for i in range(1,path.size()):
		if y<=path[i].y:
			var a:=path[i-1]
			var b:=path[i]
			return roundi(lerpf(a.x,b.x,clampf(inverse_lerp(a.y,b.y,y),0,1)))
	return fallback

# Capture thin black contours on both sides of a cut. Stay near the
# hand-marked path so an internal highlight cannot move a joint.
func edge(img:Image,x:int,y:int)->int:
	if x<0 or x>=1086: return x
	var best:=x
	var cost:=999.0
	for i in range(x-10,x+11):
		var c:=img.get_pixel(i,y)
		var bg:=c.r8>=57 and c.r8<=110 and c.g8-c.r8>=2 and c.g8-c.r8<=16 and c.b8-c.g8>=7 and c.b8-c.g8<=24
		var score:=absf(i-x)*3.0 + (0.0 if bg else c.v*135.0)
		if score<cost:
			cost=score
			best=i
	return best

# If a sliver across a gap was included in a moving limb, reunite it
# with the adjacent component on the other side of the seam.
func islands(layers:Dictionary,slot:String,belt:int):
	var layer:Image=layers[slot]
	var rect:=layer.get_used_rect()
	var w:=layer.get_width()
	var data:=layer.get_data()
	var regions:Array[PackedInt32Array]=[]
	var largest:=0
	var steps:=[1,-1,w,-w,w+1,w-1,-w+1,-w-1]
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var first:int=y*w+x
			if data[first*4+3]==0: continue
			var queue:=PackedInt32Array([first])
			data[first*4+3]=0
			var idx:=0
			while idx<queue.size():
				var k:=queue[idx]
				idx+=1
				for step in steps:
					var next:int=k+step
					if next>=0 and next*4+3<data.size() and data[next*4+3]!=0:
						queue.append(next)
						data[next*4+3]=0
			regions.append(queue)
			if queue.size()>regions[largest].size(): largest=regions.size()-1
	for j in regions.size():
		if j==largest: continue
		for k in regions[j]:
			var x:int=k%w
			var y:int=k/w
			var target:="chest"
			if slot=="legs": target="right_arm" if x<w/2 else "left_arm"
			elif y>=belt: target="legs"
			layers[target].set_pixel(x,y,layer.get_pixel(x,y))
			layer.set_pixel(x,y,Color.TRANSPARENT)

func _init():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var img:Image
	var role:String
	var index:=0
	var total:=0
	for s in FileAccess.get_file_as_string("res://tools/rig_sockets.txt").split("\n",false):
		var line:=s.strip_edges()
		if line=="" or line.begins_with("#"): continue
		if not "|" in line:
			var info:=line.split(" ")
			role=info[1]
			img=Image.load_from_file(ProjectSettings.globalize_path("res://../Kaiju-Mech-Review/"+info[0]+"-2.png"))
			assert(img.get_size()==Vector2i(1086,1448))
			index=0
			continue
		var paths:=line.split("|")
		var skull:=points(paths[0])
		var waist:=skull[0]
		var neck:=skull[1]
		skull=skull.slice(2)
		var near:=points(paths[1])
		var far:=points(paths[2])
		var row:=floori(index/3.0)
		var col:=index%3
		var cuts:Array=[0,351,697,1067,1448] if role=="assault" else YS
		var start:=Vector2i(XS[col],cuts[row])
		var size:=Vector2i(XS[col+1],cuts[row+1])-start
		var cap:int=start.y
		if role=="heavy": cap=[58,54,47,418,415,411,772,760,749,1110,1103,1097][index]
		skull.append(Vector2(skull[-1].x,cap))
		skull.append(Vector2(skull[0].x,cap))
		var layers:={}
		for slot in ["head","chest","right_arm","left_arm","legs"]:
			layers[slot]=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
		for y in range(start.y,start.y+size.y):
			var lo:=edge(img,seam(near,y,-1),y)
			var hi:=edge(img,seam(far,y,2000),y)
			if role=="heavy" and row in [0,2]:
				var cutoff:int=([77,70,57] if row==0 else [765,757,749])[col]
				if y<cutoff:
					lo=-1
					hi=2000
			for x in range(start.x,start.x+size.x):
				var c:=img.get_pixel(x,y)
				var a:=c.g8-c.r8
				var b:=c.b8-c.g8
				if c.r8>=57 and c.r8<=110 and a>=2 and a<=16 and b>=7 and b<=24: continue
				var key:="chest"
				if y<=neck.y+12 and Geometry2D.is_point_in_polygon(Vector2(x,y),skull): key="head"
				elif x<lo: key="right_arm"
				elif x>hi: key="left_arm"
				elif y>=waist.y: key="legs"
				layers[key].set_pixel(x-start.x,y-start.y,c)
		for slot in ["right_arm","left_arm","legs","head"]:
			islands(layers,slot,int(waist.y)-start.y)
		var frame:=Resource.new()
		var sockets:={"chest":waist,"head":neck,"right_arm":near[0],"left_arm":far[0],"legs":waist}
		var origins:={}
		for key in layers:
			var layer:Image=layers[key]
			var box:=layer.get_used_rect()
			assert(box.has_area())
			frame.set_meta(key,ImageTexture.create_from_image(layer.get_region(box)))
			origins[key]=Vector2(box.position+start)-sockets[key]
			if key=="legs": frame.set_meta("rise",box.end.y+start.y-waist.y)
			sockets[key]-=waist
			total+=1
		frame.set_meta("sockets",sockets)
		frame.set_meta("origins",origins)
		var err:=ResourceSaver.save(frame,OUT+"%s_%d_%d.res"%[role,row,col+1],ResourceSaver.FLAG_COMPRESS)
		assert(err==OK)
		index+=1
	print("Baked ",total," rig parts")
	quit()


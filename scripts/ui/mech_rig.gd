extends RefCounted
## Five sockets in a 64px local coordinate system. Individual part IDs are class-qualified.
const Kit = preload("res://scripts/ui/pilot_kit.gd")
const OTHER = {"melee":"assault","assault":"heavy","heavy":"sniper","sniper":"melee"}
const SLOTS = ["head","chest","left_arm","right_arm","legs"]
const SERIES = ["Core","Crest","Relay","Forge"]
const BONUS = {"melee":{"attack":2},"assault":{"move":1},"heavy":{"armor":2},"sniper":{"range":1}}
const CROSS = {"melee":{"attack":1},"assault":{"hp":4},"heavy":{"armor":1},"sniper":{"move":1}}

static func fresh(role:String) -> Dictionary:
	var r := {"role":role}
	for slot in SLOTS:
		r[slot] = role + ":0"
	return r

static func valid(r:Dictionary, native:String) -> bool:
	var role:String = r.get("role","")
	if not OTHER.has(native) or role not in [native,OTHER[native]]:
		return false
	for slot in SLOTS:
		if r.get(slot,"") not in [role+":0",role+":1",role+":2",role+":3"]:
			return false
	return true

static func stats(role:String,native:String) -> Dictionary:
	var b:Dictionary = BONUS[role].duplicate()
	if native != role:
		b.merge(CROSS[native])
	return b

const Swap = preload("res://scripts/ui/paint_swap.gd")
const MechDraw = preload("res://scripts/ui/mech_draw.gd")
const ORDER = ["left_arm","legs","chest","head","right_arm"]
static var frames: Dictionary = {}

static func frame(id: String, mk: int) -> Resource:
	var key := id.replace(":","_")+"_"+str(clampi(mk,1,3))
	if not frames.has(key):
		frames[key] = load("res://assets/units/rig/%s.res" % key)
	return frames[key]

static func fit(r: Dictionary, mk: int) -> Dictionary:
	var chest := frame(r.chest,mk)
	var sockets: Dictionary = chest.get_meta("sockets")
	var rise: float = frame(r.legs,mk).get_meta("rise")
	var parts := {}
	for slot in ORDER:
		var source := frame(r[slot],mk)
		parts[slot] = {
			"texture":source.get_meta(slot),
			"position":sockets[slot]-Vector2(0,rise),
			"offset":source.get_meta("origins")[slot]
		}
	return parts

func render(ci:CanvasItem,r:Dictionary,mk:int,paint:Dictionary,feet:Vector2,z:float,flip:float,mod:Color=Color.WHITE,pose:Dictionary={}) -> void:
	if not valid(r,r.get("role","")): return
	var parts := fit(r,mk)
	var scale := Vector2(flip,1.0)*z/5.6
	var tint := MechDraw.tint(paint,"body",mod)
	# Join the concealed edges at the receiver's sockets. Matching rows retain
	# the exact source silhouette. Both arms rotate about independent pivots.
	ci.draw_set_transform(feet,0,scale)
	for slot in ["head","right_arm","left_arm","legs"]:
		if r[slot]==r.chest and is_zero_approx(pose.get(slot,0.0)): continue
		var anchor:Vector2 = parts[slot].position
		var radius:float = 13 if r.role=="heavy" else 10
		if slot=="legs":
			ci.draw_rect(Rect2(anchor-Vector2(radius*1.65,7),Vector2(radius*3.3,14)),Color("211f2b")*tint)
		else:
			ci.draw_circle(anchor,radius,Color("0b0910")*tint)
			ci.draw_circle(anchor,radius*0.72,Color("393745")*tint)
	for slot in ORDER:
		var part:Dictionary = parts[slot]
		ci.draw_set_transform(feet+part.position*scale,float(pose.get(slot,0.0))*flip,scale)
		ci.draw_texture(Swap.swap(part.texture,paint),part.offset,tint)
	ci.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

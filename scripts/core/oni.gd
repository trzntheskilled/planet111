extends RefCounted
const Rig = preload("res://scripts/ui/mech_rig.gd")
const POWERS = ["Mend","Pulse","Aegis","Slipstream"]

static func roll(p:Dictionary) -> Dictionary:
	return {"native":Rig.Kit.role(p.get("look",{})), "mark":p.get("oni_class","young_soul"), "ward":p.get("attribute","earth"), "seed":randi(), "hits":0, "level":1, "powers":[POWERS.pick_random()]}

static func deploy(u:RefCounted,slot:Dictionary) -> void:
	u.oni=slot.get("oni",{}).duplicate(true)
	if u.oni.is_empty(): return
	var r:Dictionary=slot.get("rig",{})
	if Rig.valid(r,u.oni.native) and slot.get("lead_design","")=="":
		u.rig=r.duplicate(true)
		var b:=Rig.stats(r.role,u.oni.native)
		u.attack+=int(b.get("attack",0))
		u.armor+=int(b.get("armor",0))
		u.move+=int(b.get("move",0))
		u.attack_range+=int(b.get("range",0))
		u.max_hp+=int(b.get("hp",0))
		u.hp=u.max_hp
	if u.oni.mark=="young_soul":
		u.max_hp+=2
		u.hp+=2
	if "Slipstream" in u.oni.powers: u.move+=1

static func bonus(att:RefCounted,def:RefCounted,element:String) -> int:
	var a:Dictionary=att.oni
	var d:Dictionary=def.oni
	var n:=0
	if not a.is_empty():
		if "Pulse" in a.powers: n+=1
		match a.mark:
			"full_oni": n+=4 if int(a.hits)%3==0 else 0
			"archer": n+=1
			"broken_m": n+=mini(3,int(a.level)-1)
			"xp": n+=3 if att.hp*2<=att.max_hp else 0
	if not d.is_empty():
		if "Aegis" in d.powers: n-=1
		if element!="" and d.ward==element: n-=2
	return n

static func advance(u:RefCounted) -> String:
	var a:Dictionary=u.oni
	if a.is_empty(): return ""
	a.hits=int(a.hits)+1
	if "Mend" in a.powers: u.hp=mini(u.max_hp,u.hp+2)
	if int(a.hits)%3!=0 or int(a.level)>=4: return ""
	a.level=int(a.level)+1
	var pool:=POWERS.duplicate()
	for p in a.powers: pool.erase(p)
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(a.seed)+int(a.level)
	var power:String=pool[rng.randi_range(0,pool.size()-1)]
	a.powers.append(power)
	if power=="Slipstream": u.move+=1
	return "%s mutated at level %d • %s" % [u.display_name,a.level,power]

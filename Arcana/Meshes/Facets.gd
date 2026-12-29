extends RefCounted

var st=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
var marker=Color.WHITE
var axis_base=Vector3.ZERO
var level=2
func tri(a,b,c):
	var normal=(b-a).cross(c-a).normalized()
	for pos in [a,b,c]:
		st.set_normal(normal)
		st.set_color(marker)
		st.set_uv2(Vector2(axis_base.x,axis_base.z))
		st.set_uv(Vector2(pos.x+.22*pos.z,pos.y))
		st.add_vertex(pos)
func stone(base,axis,radius,sides,rough=false):
	marker=Color(rng.randf(),rng.randf(),rng.randf(),1)
	axis_base=base
	var dir=axis.normalized()
	sides=maxi(4,sides+[-1,0,1,2][level])
	var u=dir.cross(Vector3.BACK).normalized()
	if u.length()<.1: u=Vector3.RIGHT
	var v=u.cross(dir)
	var low=[]
	var high=[]
	var bevel=[]
	for i in sides:
		var angle=i*TAU/sides
		var d=radius*(cos(angle)*u+sin(angle)*v)
		low.append(base+axis*.17+d*(rng.randf_range(.6,1.3) if rough else .65))
		var tip=base+axis*rng.randf_range(.59,.77)+d
		high.append(tip)
		bevel.append(tip.lerp(base+axis,.16)+d*.069)
	for i in sides:
		var j=(i+1)%sides
		tri(base,low[i],low[j])
		tri(low[i],high[i],low[j])
		tri(high[i],high[j],low[j])
		if level>=2 and not rough:
			tri(high[i],bevel[i],high[j])
			tri(bevel[i],bevel[j],high[j])
			tri(bevel[i],base+axis,bevel[j])
		else: tri(high[i],base+axis,high[j])
func make(style,seed_id,quality=2):
	level=quality
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed=seed_id
	var up=Vector3.UP
	var right=Vector3.RIGHT
	var o=Vector3.ZERO
	match style:
		"jewel":
			stone(-up*.65,up*1.3,.32,6)
			if level>0:
				for i in 6:
					var v=right.rotated(up,TAU*i/6.)
					stone(v*.37-up*.12,up*.24,.043,4)
		"lance": stone(-right,right*2.,.145,6)
		"thorn": stone(o,up*1.64,.21,5)
		"shards","rubble","stones","crown","spire","meteors","wall","icefan","garden":
			var count={"shards":21,"rubble":25,"stones":13,"crown":7,"spire":6,"meteors":8,"wall":17,"icefan":11,"garden":18}[style]
			for i in count:
				var a=i*TAU/count
				var h=Vector3(cos(a),0,sin(a))
				var p=h*rng.randf_range(.59,.98)
				var f=rng.randf_range(.57,1.18)
				match style:
					"wall":
						var base=Vector3((i-8)*.119,0,.153*sin(i*2.))
						stone(base,up*(.46+.68*f)+right*.147*sin(i),.145,5)
						if level>0: stone(base+Vector3.BACK*.125,up*(.36+.19*f)+Vector3.BACK*.15,.079,4)
					"icefan":
						stone(p*.51,(up*.96+h*.65)*f,.17,5)
						if level>0: stone(p*.66,(up*.31+h*.48)*f,.103,5)
					"garden":
						stone(p*.76,(up*.36+h*.32)*f,.046,4)
						for k in level: stone(p*.76,(up*.29+h.rotated(up,k*2.+1.4)*.26)*f,.033,4)
					"spire":
						stone(h*.85,up*1.51,.096,6)
						stone(h*.85,up*.25,.178,6)
					"crown": stone(p*.94-up*.23,up*.55,.116,6)
					"rubble": stone(p*.83,(up*.24+h*.14)*f,.19,5,true)
					"stones": stone(p+up*sin(2.*a)*.54,(up+h)*.16*f,.107,5,true)
					"shards": stone(p*.84+up*rng.randf_range(-.37,.64),(up*.36+h*.38)*f,.069,4)
					"meteors": stone(p*.96+up*rng.randf_range(.08,1.13),(-right-up)*.36*f,.085,5)
		"rock": stone(-up*.45,up*.87,.46,7,true)
	return st.commit()

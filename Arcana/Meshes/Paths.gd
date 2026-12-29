extends RefCounted
# Build all strips for one component into a single indexed surface.
var verts=PackedVector3Array()
var uv=PackedVector2Array()
var centers=PackedVector2Array()
var idx=PackedInt32Array()
var colors=PackedColorArray()
var rng=RandomNumberGenerator.new()
var lod=2
var current_style=""
func ribbon(points:Array,width:float,up:Vector3,taper=false,intensity=1.0,twist=0.):
	var base=verts.size()
	var n=points.size()
	var tone=rng.randf()
	var prev=Vector3.ZERO
	for i in n:
		var s=float(i)/(n-1)
		var chord=(points[mini(i+1,n-1)]-points[maxi(i-1,0)]).normalized()
		var side=chord.cross(up).normalized()
		if side.length()<0.1: side=chord.cross(Vector3.RIGHT if abs(chord.x)<.9 else Vector3.UP).normalized()
		if prev.dot(side)<0.: side=-side
		prev=side
		if twist!=0.: side=side.rotated(chord,sin(PI*s)*twist)
		side*=width*(pow(maxf(0.,sin(PI*s)),.61)*.965+.035 if taper else 1.)
		for j in 2:
			verts.append(points[i]+side*(2*j-1))
			uv.append(Vector2(s,j))
			centers.append(Vector2(points[i].x,points[i].y))
			colors.append(Color(intensity,tone,clampf(width*13.,0.,1.),.5+.25*points[i].z))
		if i>0:
			var b=base+i*2
			idx.append_array([b-2,b,b+1,b-2,b+1,b-1])
func stroke(a,b,width=.016):
	ribbon([a,b],width,Vector3.BACK)
func jag(a,b,amp,w,branches,up):
	var pts=[]
	var ground=current_style in ["roots","fissure"]
	var n=(11+lod*6) if branches else (5+lod*3)
	var lateral=(b-a).normalized().cross(up).normalized()
	var h=rng.randf()*6.
	for i in n+1:
		var f=float(i)/n
		var m=(rng.randf_range(-.71,.71)+.84*sin(f*12.+h)+.43*sin(f*21.+h))
		var envelope=amp*pow(maxf(sin(f*PI),0.),.51)
		var v=a.lerp(b,f)+lateral*m*envelope
		if not ground: v+=up*(sin(16.*f+h)+rng.randf_range(-.55,.55))*envelope*.88
		pts.append(v)
		if branches and i>1 and i<n-2 and i%5==0:
			var s=rng.randf_range(.17,.48)*(-1 if i%10==0 else 1)
			var tip=v+(b-a)*.22+lateral*s
			if not ground: tip+=up*rng.randf_range(-.29,.29)
			jag(v,tip,amp*.39,w*.43,false,up)
			if lod>1 and i%10==0: jag(tip,tip+(tip-v)*.43-lateral*s*.33,amp*.31,w*.25,false,up)
	ribbon(pts,w*1.12,up,true,1. if branches else .79)
	if not ground and (branches or lod>1): ribbon(pts,w*.78,lateral,true,.59)
func closed(center,axis1,axis2,w):
	var pts=[]
	var n=(12+lod*5) if axis1.length()<.15 else (28+lod*20)
	for i in n+1:
		var a=TAU*i/n
		pts.append(center+cos(a)*axis1+sin(a)*axis2)
	ribbon(pts,w*1.36,axis1.cross(axis2).normalized())
	if lod>0 and axis1.length()>.16:
		# Offset the second winding out of the ring plane to avoid a collapsed cross-section.
		ribbon(pts,w*.88,(axis1.cross(axis2).normalized()+axis1.normalized()*.58).normalized(),false,.43)

# The body is a set of tapered contours plus cross sections through the chest and cowl.
func spirit():
	var up=Vector3.UP
	var back=Vector3.BACK
	for i in 3+lod:
		var a=i*PI/(3+lod)
		var side=Vector3(cos(a),0,sin(a))
		closed(up*.709,side*.112,up*.155,.017 if i==0 else .009)
	for i in 8+lod*3:
		var a=TAU*i/(8+lod*3)
		var axis=Vector3(cos(a),0,.68*sin(a))
		var points=[]
		for j in 22:
			var t=j/21.
			var width=.091+.121*exp(-pow((t-.18)*9.,2.))+.065*sin(t*PI)+.17*pow(t,4.)
			var sweep=axis.rotated(up,t*t*1.24)
			points.append(up*(.615-1.51*t)+sweep*width+back*(.06-.18*t*t))
		ribbon(points,.033 if i%3==0 else .014,axis.cross(up),true,.8,.67)
	for sign_x in [-1,1]:
		for i in 4+lod:
			var a=i*TAU/(4.+lod)
			var offset=Vector3(cos(a)*.045,0,sin(a)*.056)
			ribbon([up*.48,Vector3(.206*sign_x,.449,0)+offset,Vector3(.327*sign_x,.16,-.036)+offset,Vector3(.477*sign_x,.063,.078)+offset,Vector3(.531*sign_x,.041,.108)],.019,back,true,.78)
		stroke(Vector3(0,.35,.13),Vector3(.17*sign_x,.48,.054),.015)
		stroke(Vector3(0,.35,.13),Vector3(0,.16,.13),.012)
	for i in 3: closed(up*(.152-.088*i),Vector3.RIGHT*(.166-.012*i),back*.111,.012)

func pinions(bird:bool):
	for s in [-1,1]:
		var num=10+lod*3
		for i in num:
			var q=float(i)/(num-1)
			var root=Vector3(s*(.055+.42*(1.-q)),.057+.33*(1.-q),-.12*q)
			var tip=Vector3(s*(1.105-.64*pow(q,1.39)),.82-q*1.41-.19*sin(PI*q),-.42+.46*q)
			if bird: tip.y+=.21*cos(q*3.4)
			var points=[]
			var fine=[]
			var n=13+lod*5
			for j in n+1:
				var f=float(j)/n
				var p=root.lerp(tip,f)+sin(PI*f)*Vector3(.111*s,.061-.218*q,.18)
				points.append(p)
				fine.append(p+Vector3(.007*s,-.023,.024)*sin(f*PI))
			ribbon(points,.075-.026*q,Vector3.BACK,true,.87,.79*s)
			if lod>0: ribbon(fine,.011,Vector3.BACK,true,.95)
			ribbon([Vector3(0,-.038,0),root*.59+Vector3(0,.12,.17*q),root],.036,Vector3.BACK,true,.67)
			if lod>1 and i%2==0:
				for j in range(4,n-3,3):
					var off=Vector3(.04*s,-.04,.025)
					ribbon([points[j],points[j+2]+off,points[j+3]+off*1.48],.008,Vector3.BACK,true,.64)
	if bird:
		for i in 9:
			var side=(i-4)*.068
			ribbon([Vector3(0,.27,.12),Vector3(side*.27,-.28,.2),Vector3(side*1.28,-.73,.11),Vector3(side,-1.05+absf(side),-.31)],.044,Vector3.BACK,true,.85)
		closed(Vector3(0,.21,.23),Vector3.RIGHT*.095,Vector3.UP*.135,.031)
		stroke(Vector3(0,.2,.24),Vector3(0,.12,.46),.044)

func make(style:String,seed_id:int,level:int):
	lod=level
	current_style=style
	rng.seed=seed_id
	var back=Vector3.BACK
	var up=Vector3.UP
	var right=Vector3.RIGHT
	var o=Vector3.ZERO
	var pts=[]
	match style:
		"bolt": jag(-right,right,.113,.063,true,back)
		"strike":
			jag(up*1.25,Vector3.DOWN,.139,.087,true,back)
			jag(up*1.25,Vector3.DOWN,.08,.037,false,back)
		"chain":
			var anchors=[Vector3(-1,.35,0),Vector3(-.44,-.26,.37),Vector3(.32,.43,-.29),Vector3(1,-.12,0)]
			for i in 3: jag(anchors[i],anchors[i+1],.074,.039,true,back)
		"fork","fissure","corona","roots":
			var planar=style in ["fissure","roots"]
			var count=12 if style=="corona" else 8
			for i in count:
				var a=TAU*i/count
				var side=Vector3(cos(a),0,sin(a)) if planar else Vector3(cos(a),sin(a),0)
				if not planar: side.z=.39*sin(3.*a+seed_id)+rng.randf_range(-.24,.24)
				var factor=.63 if style=="corona" else .1
				var end=rng.randf_range(.73,1.08)
				jag(side*factor,side*end,.062 if style!="roots" else .03,.032 if style!="fork" else .052,style!="corona" or (lod>1 and i%3==0),up if planar else back)
		"orbit","gyre","halo","atom","ripples","cage":
			for i in (8 if style=="cage" else 3):
				var a=TAU*i/8
				var h=Vector3(cos(a),0,sin(a))
				match style:
					"orbit": closed(o,right.rotated(back,.41*i-.52),back.rotated(up,.0)+up*.14,.009+i*.004)
					"gyre": closed(o,Vector3(cos(a),0,sin(a)),up,.018)
					"halo": closed(o,right*(1.-i*.074),up*(1.-i*.074),.011 if i!=1 else .018)
					"atom": closed(o,right.rotated(back,PI*i/3),back*.94+up.rotated(back,PI*i/3)*.33,.017)
					"ripples": closed(up*i*.014,right*(.48+i*.25),back*(.48+i*.25),.014)
					"cage":
						pts=[]
						for k in 21:
							var f=k/20.
							pts.append(h.rotated(up,.15*sin(f*PI*2.))*(.74+.24*sin(f*PI))+up*(f-.5)*1.6)
						ribbon(pts,.051,h.cross(up).normalized(),false,.9,.52)
						if lod>0: jag(pts[0],pts[20],.053,.018,false,h.cross(up).normalized())
		"accretion","streamers","sprout","fountain","starburst","aurora":
			var count=(5+lod*4) if style!="fountain" else (5+lod*3)
			for i in count:
				var a=i*TAU/count
				var n=20+lod*13
				var h=Vector3(cos(a),0,sin(a))
				var v=rng.randf_range(.41,1.04)
				pts=[]
				for j in n+1:
					var f=float(j)/n
					var t=f*TAU
					var p=Vector3.ZERO
					match style:
						"accretion":
							var disc=h.rotated(up,t*(.54+.34*v))
							p=disc*(.27+.54*v-.126*f)+up*(.029*sin(a*7.+t)+.127*(v-.5))
							p=p.rotated(right,.31).rotated(back,-.19)
						"streamers":
							var axis=h.rotated(up,t*.37)
							p=axis*(.96-.83*f)*v+up*(.21+f*1.03+.16*sin(a+t))
						"sprout":
							var radius=.28+v*.63
							p=h*radius+up*f*v*.73+h.cross(up)*(.12*sin(t*.71+a)*f)+h*(f*f*.21)
						"fountain":
							p=h*(f*v+.06)+up*(sin(PI*f)*v*.59+.029)
						"starburst":
							var ray=Vector3(h.x,h.z,sin(3.*a)*.68)
							p=ray*(.14+f*v*.91)+h.cross(up)*.043*sin(f*PI)
						"aurora":
							p=Vector3(2.*f-1.,sin(f*6.+a*.22)*.16+v*.32,.56*cos(4.*f+a))
					pts.append(p)
				var w=.186 if style=="aurora" else (.082 if style in ["sprout","accretion"] else .026)
				ribbon(pts,w*(.48+v*.52),up if style=="accretion" else back,true,.61+.37*v,.58*sin(a))
		"helix","tornado","spiral","coil","wave","torrent":
			var count=(5+lod) if style in ["tornado","torrent"] else 3+lod
			for i in count:
				pts=[]
				var n=36+lod*23
				for j in n+1:
					var f=float(j)/n
					var turns=1.4 if style=="spiral" else 2.3
					if style in ["helix","tornado"]: turns=.83+.87*(.5+.5*sin(i*7.33))
					var a=f*TAU*turns+TAU*i/count
					var axis=Vector3(cos(a),0,sin(a))
					var v=Vector3.ZERO
					match style:
						"helix": v=axis*(.64+.052*sin(a*3.))*(1.-f*.38)+up*(f*1.81-.86)
						"tornado": v=axis*(.12+f*.74+.056*sin(f*36.+i)+.077*sin(i*34.))+up*(f*1.98-.97)
						"spiral": v=axis*f
						"coil": v=Vector3(f*2.-1.,.112*cos(a),.112*sin(a))
						"wave": v=Vector3(f*2.-1.,.17*sin(a),.08*cos(a))
						"torrent": v=Vector3(.1*sin(a)+i*.109-.3,1.-2.*f,f*f*.5)
					var braid=sin(f*PI)*.056
					v+=Vector3(cos(a*1.74),sin(a*1.54),sin(a*1.74))*braid
					pts.append(v)
				var w=.039 if i>0 else .091
				if style in ["helix","tornado"]: w*=2.38
				ribbon(pts,w,up if style=="spiral" else back,true,.84,.86)
				if lod>0: ribbon(pts,.017,right,true,.74)
		"slash","sweep","dash","wake","comet","crescent":
			var count=6+lod*4
			for i in count:
				pts=[]
				var offset=rng.randf_range(-.15,.15)
				var n=18+lod*10
				for j in n+1:
					var f=float(j)/n
					var x=f*2.-1.
					var a=4.5*f-2.25
					var v=Vector3(x,.48*x*x+offset*sin(PI*f+i*.23)+.22*x,offset)
					if style=="slash": v=Vector3(x,x*.51-.31*x*x+offset*(.74-x*.44),offset)
					if style=="dash": v=Vector3(x,offset+.046*sin(f*9.+i),offset*.8)
					if style=="wake": v=Vector3(x,.19*sin(f*3.14)+.04*sin(8.*f+i),(.1+.42*(1.-f))*(1 if i%2 else -1)+offset*.41)
					if style=="comet": v=Vector3(x,offset*(1.-f)+.065*sin(f*8.+i)*(1.-f),offset*(1.-f))
					if style=="crescent": v=Vector3((cos(a)-.31)*(1.+offset),sin(a)*.81,offset)
					v.z+=sin(PI*f)*(.31+.115*sin(f*7.+i))-.12
					v.y+=.072*sin(4.*f+i*1.38)*sin(f*PI)
					pts.append(v)
				ribbon(pts,.141 if i==0 else rng.randf_range(.009,.039),back,true,1. if i<2 else .57,.71)
				if i<2: ribbon(pts,.077,up,true,.71)
		"wings","phoenix": pinions(style=="phoenix")
		"stars","network":
			var anchors=[Vector3(-.94,.37,-.12),Vector3(-.55,.47,.02),Vector3(-.21,.04,.14),Vector3(.03,.16,0),Vector3(.49,-.41,.03),Vector3(.89,-.31,-.13),Vector3(.64,.36,.1)]
			if style=="network":
				anchors=[]
				for i in 8: anchors.append(Vector3(cos(i*PI*.25),sin(i*PI*.25),.14*cos(3.*i)))
			for i in anchors.size():
				var p=anchors[i]
				if i>0: stroke(anchors[i-1],p,.012)
				if style=="network": stroke(p,anchors[(i+3)%8],.011)
				if lod>0:
					closed(p,right*.074,up*.074,.008)
					closed(p,back*.061,up*.061,.012)
				for j in 2:
					var dir=(up if j%2==0 else right)*(.10 if j%2==0 else .067)
					stroke(p-dir,p+dir,.009)
				closed(p,right*.024,up*.024,.017)
			stroke(anchors[6],anchors[3],.012)
		"links","script","crosses","petals":
			for i in 12:
				var a=TAU*i/12
				var h=Vector3(cos(a),0,sin(a))
				var side=h.cross(up)
				var p=h*.86+up*sin(3.*a)*.135
				if style=="links":
					closed(Vector3((i-5.5)*.16,-sin(PI*i/11)*.19,0),right*.11,(up if i%2==0 else back+up*.44)*.057,.017)
				if style=="script":
					stroke(p-.118*up,p+.118*up,.016)
					stroke(p+.1*up,p+side*.086,.014)
					stroke(p-side*.08,p+.09*up,.015)
					stroke(p-side*.067,p+.055*up*(i%3-1),.012)
					stroke(p+side*.073,p-up*.088,.015)
					if i%2==0: stroke(p-up*.05-side*.053,p-up*.05+side*.053,.012)
					if lod>0: closed(p+up*.151,side*.018,up*.018,.008)
				if style=="crosses":
					stroke(p-.118*up,p+.118*up,.024)
					stroke(p-.088*side,p+.088*side,.027)
					stroke(p-.08*h,p+.08*h,.02)
					if lod>0: closed(p,side*.117,up*.133,.009)
				if style=="petals":
					pts=[]
					for j in 33:
						var f=TAU*j/32
						pts.append((.5+.45*cos(f))*h+.2*sin(f)*side+up*(.44*pow(.5+.5*cos(f),3.)))
					ribbon(pts,.041,up,false,.95,.46)
					ribbon([o,h*.43+up*.055,h*.75+up*.177,h*.95+up*.434],.109,side,true,.78)
		"figure": spirit()
		_: push_error("Unknown strip: "+style)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=idx
	arrays[Mesh.ARRAY_TEX_UV2]=centers
	arrays[Mesh.ARRAY_COLOR]=colors
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

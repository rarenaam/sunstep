extends RefCounted
## Analytic thresholds. UV2 tags let filaments, discharges and sparks share one draw.
## The reusable meshes are independent of palette, timeline position and random seed.
const Registry=preload("res://Arcana/Registry.gd")
const LENS=preload("res://Arcana/Shaders/breach.gdshader")
const FLUX=preload("res://Arcana/Shaders/breach_flux.gdshader")
const STYLES=["rift","starwell","fracture","opening","closing","implosion","gateway","passage","arrival","departure"]
const CORE=["rift","starport","tear","gate","gate","hole","gate","diadem","figure","figure"]
const HEIGHT=[.665,.64,.674,.66,.63,.437,.67,.77,1.,1.]
const WIDTH=[.506,.618,.228,.53,.49,.437,.55,.77,1.,1.]
# Give the dark center room to read through the supporting effects.
const MIX=[
	{"corona":.185,"mist":.137,"cinders":.64},
	{"sigil":.84,"stars":1.02,"dust":.71},
	{"fork":.4},
	{"helix":.68,"flare":.31},
	{"gyre":.81,"glint":.4,"suck":.64},
	{"surf":.74,"pulse":.73},
	{"halo":.35,"disk":.81,"spire":.57},
	{"sigil":.71,"glint":.59,"tail":.11},
	{"column":.39,"shock":.48,"seal":.78},
	{"star":.52,"helix":.57}
]
var style:int
var materials:Array[ShaderMaterial]=[]
var flux:ShaderMaterial
var lamp:OmniLight3D
var illumination:float
var extent:float
var pivot_scale:float
var pivot:Node3D
var anchored:Array[Dictionary]=[]

func attach(player):
	style=STYLES.find(player.asset_id.get_slice(".",1))
	if style<0: return
	if style in [3,4,5,7]: pivot=player.motion
	var target:Dictionary
	for part in player.parts:
		if part.style==CORE[style]: target=part
		if pivot and part.origin.y>.3: anchored.append(part)
		part.gain*=MIX[style].get(part.style,1.)
		if part.style=="helix": part.node.mesh=spiral(player.quality)
		match style:
			1,7:
				if part.style=="sigil": part.radius*=1.115
				if part.style=="tail": part.ang.y=-PI*.5
			3:
				if part.style=="helix":
					part.radius*=Vector3(1.19,1.38,1.14)
					part.spin=0.
					part.origin.y=1.26
			5:
				if part.style=="surf":
					part.ang.x=-PI*.43
					part.ang.z=.23
					part.radius*=1.17
			6:
				# The eclipse occludes the inner engravings of the brass dial.
				if part.style=="disk": part.mat.render_priority=-1
				if part.style=="spire": part.radius.y*=.67
	if target.is_empty(): return
	var tier:int=player._geometry_tier
	var traveller=style>=8
	var scale_y=target.radius.y
	extent=scale_y*HEIGHT[style]
	target.radius=scale_y*Vector3(WIDTH[style],HEIGHT[style],HEIGHT[style])
	var anchor:MeshInstance3D=target.node
	flux=ShaderMaterial.new()
	flux.shader=FLUX
	flux.render_priority=3
	materials.append(flux)
	var threads=anchor
	if traveller:
		target.mat=flux
	else:
		anchor.mesh=mesh(tier,false,false)
		target.mat.shader=LENS
		target.mat.render_priority=0
		materials.append(target.mat)
		threads=MeshInstance3D.new()
		threads.name="ThresholdCurrents"
		anchor.add_child(threads)
	threads.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	threads.custom_aabb=AABB(Vector3(-3,-3,-3),Vector3.ONE*6.)
	threads.mesh=mesh(tier,true,traveller)
	threads.material_override=flux
	if not traveller: player.particles+=Geometry.SPARKS[tier]
	for mat in materials:
		mat.set_shader_parameter("gateway",style)
		mat.set_shader_parameter("detail",tier)
		mat.set_shader_parameter("flow_map",Registry.texture("res://Arcana/Textures/flow.png"))
	# Ground pools remain active at every tier. Only cinematic casts light nearby geometry.
	if tier==3 and player.budget>=.75:
		lamp=OmniLight3D.new()
		lamp.name="ThresholdRadiance"
		lamp.shadow_enabled=false
		anchor.add_child(lamp)
		lamp.position=Vector3(0,-.17,.16)

func apply_values(params:Dictionary):
	pivot_scale=params.scale
	for mat in materials:
		for pair in [["main_tint","primary"],["edge_tint","secondary"],["hot_tint","accent"]]:
			var color=Color(params[pair[1]])
			mat.set_shader_parameter(pair[0],Vector3(color.r,color.g,color.b))
		for pair in [["halo","bloom"],["warp","distortion"],["swirl","turbulence"],["key","seed"],["gate_spin","rotation"],["mote_size","size"],["gravity_bias","gravity"]]:
			mat.set_shader_parameter(pair[0],float(params[pair[1]]))
		mat.set_shader_parameter("gate_cycles",float(params.duration*params.velocity/params.lifetime))
	if lamp:
		lamp.light_color=Color(params.primary).lerp(Color(params.secondary),.23)
		lamp.omni_range=extent*3.1*params.scale
		illumination=params.light*1.12

func seek(f:float,amp:float):
	if materials.is_empty(): return
	for mat in materials: mat.set_shader_parameter("beat",TAU*f)
	flux.set_shader_parameter("power",amp)
	if lamp: lamp.light_energy=illumination*amp*(.92+.08*cos(f*TAU*3.))
	if pivot:
		# Preserve the aperture's centre during opening, closure and traversal.
		# The discharge detaches and continues expanding as the horizon collapses.
		var inverse=pivot_scale/maxf(pivot.scale.y,.0001)
		for part in anchored:
			var node:Node3D=part.node
			node.position.y+=part.origin.y*(inverse-1.)
			if style==3 and part.style=="helix":
				node.rotation.z+=f*2.7
				node.scale.x*=.18+.82*smoothstep(.03,.46,f)
			if style==5 and part.style in ["pulse","spray"]:
				node.scale*=inverse*(.27+.85*smoothstep(.48,.88,f))
			if style==7:
				node.position.z+=inverse*1.72*smoothstep(.24,.91,f)

func spiral(tier:int)->ArrayMesh:
	var id="threshold_spiral_%s_%s"%[tier,style]
	if not Registry.cache.has(id):
		var builder=Geometry.new()
		builder.lod=tier
		builder.helix(style==3)
		Registry.cache[id]=builder.finish()
	return Registry.cache[id]

func mesh(tier:int,is_flux:bool,traveller:bool)->ArrayMesh:
	var id="threshold_%s_%s_%s"%[tier,is_flux,traveller]
	if not Registry.cache.has(id):
		var builder=Geometry.new()
		builder.rng.seed=5027
		builder.lod=tier
		if traveller: builder.silhouette()
		elif is_flux: builder.current()
		else: builder.lens()
		Registry.cache[id]=builder.finish()
	return Registry.cache[id]

class Geometry:
	const SPARKS=[16,36,72,126]
	var lod:int
	var rng=RandomNumberGenerator.new()
	var verts=PackedVector3Array()
	var coords=PackedVector2Array()
	var tags=PackedVector2Array()
	var indices=PackedInt32Array()

	func finish()->ArrayMesh:
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=verts
		data[Mesh.ARRAY_TEX_UV]=coords
		data[Mesh.ARRAY_TEX_UV2]=tags
		data[Mesh.ARRAY_INDEX]=indices
		var result=ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return result

	func add(p:Vector3,uv:Vector2,mode:int,offset:float):
		verts.append(p)
		coords.append(uv)
		tags.append(Vector2(mode,offset))

	func bridge(step:int):
		var n=verts.size()-1
		indices.append_array([n-step-1,n-1,n,n-step-1,n,n-step])

	func polar(angle:float,radius:float,z:float)->Vector3:
		return Vector3(radius*cos(angle),radius*sin(angle),z)

	func lens():
		var segments=[44,64,96,144][lod]
		var rings=[5,7,10,14][lod]
		for i in rings+1:
			var r=1.48*float(i)/rings
			for j in segments+1:
				var p=polar(TAU*j/segments,r,0.)
				add(p,Vector2(p.x,p.y),0,0.)
				if i and j: bridge(segments+1)

	func strip(points:Array,half_width:float,kind:int,offset:float):
		for j in points.size():
			var u=float(j)/(points.size()-1)
			var tangent=points[mini(points.size()-1,j+1)]-points[maxi(j-1,0)]
			var side=tangent.cross(Vector3.BACK).normalized()*half_width
			if kind in [0,8]:
				var tilt=(.54 if kind==0 else .96)*sin(u*7.+offset*TAU)
				side=side.rotated(tangent.normalized(),tilt)
			side*=.07+.93*sqrt(maxf(sin(PI*u),0.))
			for sign_x in [-1,1]:
				add(points[j]+side*sign_x,Vector2(u,sign_x),kind,offset)
			if j: bridge(2)

	func fork(a:Vector3,b:Vector3,level:int,offset:float):
		var points=[]
		var count=(7+2*lod) if level else 5
		var side=(b-a).cross(Vector3.BACK).normalized()
		for j in count+1:
			var u=float(j)/count
			var p=a.lerp(b,u)+side*rng.randf_range(-.12,.12)*a.distance_to(b)*sin(PI*u)
			points.append(p)
			if level and j in [3,count-3]:
				var end=p+(b-a)*.31+side*rng.randf_range(-.19,.19)
				fork(p,end,0,offset)
		strip(points,.022 if level else .011,1,offset)

	func helix(opening:bool):
		var steps=35+lod*14
		for i in 3+lod*2:
			var points=[]
			var branch=i%3
			var offset=floorf(i/3.)*.07
			for j in steps+1:
				var u=float(j)/steps
				var a=u*TAU*(.86+.13*branch)+TAU*branch/3.+offset
				var r=.94+.13*sin(PI*u)+.05*cos(a*3.+branch)
				if opening:
					var z=(u-.51)*1.46+.14*cos(a*3.+i)
					points.append(polar(a,r+offset*sin(a*2.),z))
				else:
					r=(.67-.32*u+.13*sin(a*1.6)+offset)*(.74+.26*sin(PI*u))
					var h=(u-.53)*1.86+.081*sin(a*2.+branch)+offset
					points.append(Vector3(r*cos(a),h,r*sin(a)))
			strip(points,.055 if i<3 else .018,0,branch*.31)
		# This mesh uses the shared filament shader, which expects UV.y in [0,1].
		for i in coords.size():
			coords[i]=Vector2(coords[i].x,coords[i].y*.5+.5)

	func current():
		# A flared inner lip has thickness even directly above or to either side.
		var segments=48+lod*24
		for j in segments+1:
			var u=float(j)/segments
			for side in [-1,1]:
				add(polar(TAU*u,1.,.181*side),Vector2(u,side),9,0.)
			if j: bridge(2)
		var steps=22+lod*12
		for i in [6,10,16,24][lod]:
			var points=[]
			var angle=rng.randf_range(0.,TAU)
			var sweep=rng.randf_range(1.05,3.8)
			var offset=rng.randf()
			for j in steps+1:
				var u=float(j)/steps
				var a=angle+u*sweep
				var r=1.+(.05+.18*offset)*sin(PI*u)+.033*sin(6.*a+i)
				points.append(polar(a,r,sin(PI*u)*(.16+.27*offset)*cos(i+a*2.)))
			strip(points,.013+.016*offset,0,offset)
		# Wide, curved sheets wrap both sides of the rim and fray into the upper air.
		for i in [3,5,8,13][lod]:
			var points=[]
			var angle=rng.randf_range(0.,TAU)
			var offset=rng.randf()
			var sign_z=1. if i%2 else -1.
			for j in steps+1:
				var u=float(j)/steps
				var a=angle+u*(1.34+.42*offset)
				var p=polar(a,.944+.165*sin(PI*u)+.147*u,sign_z*(.1+.185*sin(u*PI)+.37*u*u))
				points.append(p)
			strip(points,.116+.092*offset,8,offset)
		for i in [3,5,8,13][lod]:
			var a=i*2.4
			fork(polar(a,.95,.05),polar(a+rng.randf_range(-.5,.5),rng.randf_range(1.34,1.67),rng.randf_range(-.52,.52)),1,rng.randf())
		for i in SPARKS[lod]:
			var origin=Vector3(rng.randf(),rng.randf(),rng.randf())
			for corner in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
				add(origin,corner,2,float(i)/SPARKS[lod])
			bridge(2)

	# Rings describe the hood, coat, limbs and boots of the traveller.
	# Each entry stores centre x/y, cross-section half-width and depth.
	func tube(rings:Array,side:int,mode:int):
		var count=8+lod*4
		for i in rings.size():
			var r=rings[i]
			for j in count+1:
				var u=float(j)/count
				var a=u*TAU
				var p=Vector3((r.x+cos(a)*r.z)*side,r.y,sin(a)*r.w)
				add(p,Vector2(u,float(i)/(rings.size()-1)),mode,float(side))
				if i and j: bridge(count+1)

	func silhouette():
		tube([Vector4(0,.96,.001,.01),Vector4(0,.945,.077,.081),Vector4(0,.884,.12,.128),Vector4(0,.805,.14,.146),Vector4(0,.706,.116,.135),Vector4(0,.665,.088,.1),Vector4(0,.625,.067,.09)],1,3)
		tube([Vector4(0,.69,.107,.116),Vector4(0,.666,.186,.155),Vector4(0,.61,.255,.16),Vector4(0,.5,.246,.15),Vector4(0,.13,.149,.106),Vector4(0,-.02,.21,.14),Vector4(0,-.44,.32,.195),Vector4(0,-.48,.346,.21)],1,4)
		for s in [-1,1]:
			tube([Vector4(.19,.62,.066,.082),Vector4(.26,.55,.101,.1),Vector4(.353,.29,.069,.069),Vector4(.425,.17,.074,.07),Vector4(.52,.01,.038,.045),Vector4(.556,-.05,.05,.056),Vector4(.62,-.13,.006,.02)],s,5)
			tube([Vector4(.105,-.05,.09,.11),Vector4(.129,-.43,.079,.087),Vector4(.151,-.57,.087,.089),Vector4(.18,-.865,.049,.067),Vector4(.184,-.928,.069,.134),Vector4(.184,-.945,.005,.014)],s,6)
		for i in 12+lod*6:
			var points=[]
			var a=i*2.4
			for j in 17:
				var u=float(j)/16
				var y=2.*u-1.
				var r=.26+.56*(1.-u)+.13*cos(4.*u+i)
				points.append(Vector3(cos(a+u*1.9)*r,y,sin(a+u*1.9)*r))
			strip(points,.025,7,rng.randf())

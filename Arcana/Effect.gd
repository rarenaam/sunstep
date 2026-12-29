extends Node3D
## Standalone deterministic visual player. All coordinates are local, +Y up, +X travel.
signal finished
const Registry=preload("res://Arcana/Registry.gd")
const Paths=preload("res://Arcana/Meshes/Paths.gd")
const Facets=preload("res://Arcana/Meshes/Facets.gd")
const Breach=preload("res://Arcana/Meshes/Breach.gd")
const Volumes=preload("res://Arcana/Meshes/Volumes.gd")
const VOLUME=preload("res://Arcana/Shaders/volume.gdshader")
const HORIZON=preload("res://Arcana/Shaders/horizon.gdshader")
const ENERGY=preload("res://Arcana/Shaders/energy.gdshader")
const WINDOW=preload("res://Arcana/Shaders/window.gdshader")
const FILAMENT=preload("res://Arcana/Shaders/filament.gdshader")
const FACET=preload("res://Arcana/Shaders/facet.gdshader")
const SWARM=preload("res://Arcana/Shaders/swarm.gdshader")
const MAP="res://Arcana/Textures/flow.png"
const INK="res://Arcana/Textures/inscription.png"
const VEILS=["gate","rift","orb","tear","hole","starport","seal","band","shock","ring","flame","mist","column","star","blast","crust","whirl","pool","arc","plus"]
const MOTES=["embers","sparks","spray","dust","suck","twist","rain","reverse","bugs","tail","cinders","flux","snow","float","splash","gold","drops"]
const SOLIDS=["jewel","lance","thorn","shards","rubble","stones","crown","spire","meteors","wall","icefan","garden","rock","shell","dome"]
const PLANES=["seal","band","shock","ring","crust","whirl","pool","diagram"]
const SPECIAL={"disk":"seal","sigil":"band","pulse":"shock","cloud":"mist","surf":"whirl","beam":"column","diadem":"ring","smoke":"mist","glint":"star","flare":"arc"}
const RAY=["bolt","strike","chain","fissure","corona","roots","fork"]
const SLASH=["slash","sweep","dash","wake","comet","crescent"]
const TURNING=["streamers","accretion","fountain","orbit","atom","gyre","stones","crown","cage","helix","tornado","script","petals","crosses","spiral","coil","shards"]
@export var asset_id:String=""
@export_range(0,3) var quality:int=2
@export var autoplay:bool=true
@export var auto_free:bool=false
var params={}
var data={}
var parts=[]
var elapsed=0.0
var particles=0
var motion:Node3D
var playing=false
var budget=1.0
var breach
var _geometry_tier=2
var _peak=.18
var _impulse=false
const IMPULSES=["burst","shatter","jump","slam","flash","grow","impact"]
const STEADY=["breathe","still","drift","pulse"]
const PALETTE={"main_tint":"primary","edge_tint":"secondary","hot_tint":"accent"}
const UNIFORMS={"halo":"bloom","warp":"distortion","swirl":"turbulence","key":"seed","light_gain":"light","rate":"velocity","span":"lifetime","gravity":"gravity","size_gain":"size","streak":"trail"}

func _ready():
	if motion==null and not asset_id.is_empty(): configure(asset_id,{},quality)
	playing=autoplay
func _process(delta):
	if not playing or not motion: return
	elapsed+=delta
	var end=duration()
	if elapsed>=end:
		if params.loop:
			elapsed=fmod(elapsed,end)
		else:
			playing=false
			seek(end)
			finished.emit()
			if auto_free: queue_free()
			return
	seek(elapsed)

func duration()->float:
	return params.duration/params.speed

## Optional spawn-time policy for gameplay. Distances are in local metres.
## Call again on an LOD boundary, not on every frame.
func configure_for_distance(id:String,overrides:Dictionary,level:int,metres:float):
	var density=clampf(12./maxf(12.,metres),.15,1.)
	configure(id,overrides,level,density)

func configure(id:String,overrides:Dictionary={},level:int=2,density:float=1.):
	Registry.init()
	assert(Registry.library.has(id),"Unknown Arcana effect "+id)
	asset_id=id
	data=Registry.library[id]
	quality=clampi(level,0,3)
	budget=clampf(density,.1,1.)
	_geometry_tier=mini(quality,0 if budget<.31 else (1 if budget<.63 else 3))
	_impulse=data.motion in IMPULSES
	_peak=data.get("timing",{}).get("peak",.135 if _impulse else (.33 if data.motion=="charge" else .18))
	params=Registry.layer(id,overrides).params
	particles=0
	parts.clear()
	if motion: motion.free()
	motion=Node3D.new()
	add_child(motion)
	for spec in data.components:
		_build(spec)
	breach=null
	if data.category=="Rifts":
		breach=Breach.new()
		breach.attach(self)
	apply_values()
	seek(0.)

func _quad():
	if not Registry.cache.has("quad"):
		var q=QuadMesh.new()
		q.size=Vector2(2,2)
		Registry.cache.quad=q
	return Registry.cache.quad

func _surface(style:String,index:int):
	var tier:int=_geometry_tier
	if data.motion=="steps": tier=maxi(0,tier-1)
	var seed_id=int(params.seed)+index*17
	var cache_key=style+"_"+str(tier)+"_"+str(seed_id if style in RAY+SOLIDS+SLASH+["sprout","aurora","starburst","streamers","accretion","fountain"] else 0)
	if Registry.cache.has(cache_key): return Registry.cache[cache_key]
	var mesh
	if style in Volumes.STYLES: mesh=Volumes.new().make(style,tier)
	elif style in ["shell","dome"]:
		mesh=SphereMesh.new()
		mesh.radius=1.
		mesh.height=1. if style=="dome" else 2.
		mesh.is_hemisphere=style=="dome"
		mesh.radial_segments=24+tier*16
		mesh.rings=12+tier*8
	elif style in SOLIDS: mesh=Facets.new().make(style,seed_id,tier)
	else: mesh=Paths.new().make(style,seed_id,tier)
	return Registry.cache_resource(cache_key,mesh)

func _multimesh(count:int,index:int):
	var cache_key="swarm_%s_%s_%s"%[int(params.seed),index,count]
	if Registry.cache.has(cache_key): return Registry.cache[cache_key]
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=_quad()
	mm.instance_count=count
	var random=RandomNumberGenerator.new()
	random.seed=int(params.seed)+index*89
	for i in count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
	mm.custom_aabb=AABB(Vector3(-7,-5,-5),Vector3(14,11,10))
	return Registry.cache_resource(cache_key,mm)

func _build(spec):
	var index=parts.size()
	var style=spec.type
	var base=SPECIAL.get(style,style)
	var node
	var mat=ShaderMaterial.new()
	var kind=0
	var radius=float(spec.size)
	var ang=Vector3(deg_to_rad(spec.get("pitch",0.)),deg_to_rad(spec.get("yaw",0.)),deg_to_rad(spec.roll))
	var spin=0.
	if style in MOTES:
		node=MultiMeshInstance3D.new()
		var count=maxi(4,roundi(params.count*[.27,.55,1.,1.62][quality]*budget))
		node.multimesh=_multimesh(count,index)
		particles+=count
		mat.shader=SWARM
		kind=MOTES.find(style)
		mat.set_shader_parameter("radius",radius)
		radius=1.
	else:
		node=MeshInstance3D.new()
		if base in VEILS:
			kind=VEILS.find(base)
			if style in Volumes.STYLES:
				node.mesh=_surface(style,index)
				mat.shader=HORIZON if style in ["hole","tear"] else VOLUME
			else:
				node.mesh=_quad()
				mat.shader=WINDOW if kind in [0,1,3,4,5] else ENERGY
				mat.set_shader_parameter("sigils",Registry.texture(INK))
				mat.set_shader_parameter("facing",style in ["star","glint","plus"])
			if style in PLANES: ang.x=-PI*.5
			if style=="beam": ang.z+=PI*.5
		else:
			node.mesh=_surface(style,index)
			if style in SOLIDS:
				mat.shader=FACET
				kind=1 if style=="shell" else (2 if style=="dome" else (3 if style in ["rubble","rock"] else 0))
				if style in ["wall","icefan","garden","spire","thorn"]: kind=4
				if style=="stones": kind=5
				if style in ["shards","meteors"]: kind=6
			else:
				mat.shader=FILAMENT
				kind=1 if style in RAY else (2 if style in SLASH else (3 if style in ["wings","phoenix"] else 0))
				if style in ["helix","tornado","wave","coil","streamers","aurora","torrent","accretion","fountain"]: kind=4
				if style in ["script","crosses","petals","stars","network","cage"]: kind=5
				if style=="figure": kind=6 if asset_id=="astral.dissolve" else 5
				if style in ["fissure","roots"]: kind=7
				if style=="sprout": kind=8
				if style=="aurora": kind=9
				if style=="accretion": kind=10
				if style in ["tornado","helix"]: kind=11
			if style in TURNING: spin=1.58 if style in ["helix","tornado","spiral"] else .57
			if style=="coil": spin=0.
		node.custom_aabb=AABB(Vector3(-2,-2,-2),Vector3.ONE*4.)
	spin=spec.get("spin",spin)
	mat.set_shader_parameter("family",Registry.TYPES.find(data.category))
	mat.set_shader_parameter("layer_seed",float(index)*.733)
	mat.set_shader_parameter("kind",kind)
	mat.set_shader_parameter("detail",_geometry_tier)
	mat.set_shader_parameter("flow_map",Registry.texture(MAP))
	mat.render_priority=0 if mat.shader in [WINDOW,HORIZON] else (1 if mat.shader==FACET else 2)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=mat
	node.name=style+str(index)
	motion.add_child(node)
	var xyz=Vector3(spec.x,spec.y,spec.z)
	node.position=xyz
	node.rotation=ang
	var stretch=Vector3.ONE
	if style in ["gate","rift","tear","starport"]: stretch.x=.82
	if style=="column": stretch.x=.37
	if style=="beam": stretch.x=.22
	if style=="cloud": stretch.y=.29
	if style=="aurora" and data.category=="Environment": stretch.y=.71
	if style=="smoke": stretch.y=.62
	if style=="glint": stretch.y=.39
	parts.append({"node":node,"mat":mat,"style":style,"ang":ang,"origin":xyz,"radius":radius*stretch,"spin":spin,"gain":spec.gain,
		"delay":float(spec.get("lag",0.)),"tail":float(spec.get("fade",0.)),
		"radial":style in ["shock","pulse","ripples","ring","fissure","roots","crust","splash","fountain"],
		"trail":style in SLASH,"ground":style in PLANES+["fissure","roots","ripples","spiral"],
		"spread":style in ["ripples","fissure","roots","crust"] and _impulse,
		"rise":style in ["icefan","wall","garden","thorn","spire","column","tornado","sprout"] and data.motion in ["grow","burst","slam","open","lift"],
		"scatter":style in ["stones","shards","rubble"] and data.motion in ["shatter","burst","impact","slam"],
		"flash":style in ["star","glint","blast"] and _impulse,
		"arc":style in ["strike","bolt","fork","corona","chain"],
		"float":style in ["script","crown","jewel","stones","crosses","flame"],
		"respond":(mat.shader==FACET and kind in [0,4,6]) or (mat.shader==FILAMENT and kind in [1,7]) or style in ["orb","blast"]})

func apply_values():
	motion.rotation.y=deg_to_rad(params.direction)
	for part in parts:
		var mat=part.mat
		mat.set_shader_parameter("period",float(params.duration) if _sustained() else 0.)
		mat.set_shader_parameter("spin_rate",float(params.rotation))
		for k in PALETTE:
			var field=PALETTE[k]
			var color=Color(params[field])
			mat.set_shader_parameter(k,Vector3(color.r,color.g,color.b))
		for uniform_name in UNIFORMS:
			mat.set_shader_parameter(uniform_name,float(params[UNIFORMS[uniform_name]]))

	if breach: breach.apply_values(params)

func _sustained()->bool:
	return params.loop and data.motion in STEADY

func seek(seconds:float):
	elapsed=seconds
	if not motion: return
	var t:float=seconds*params.speed
	var f=clampf(t/params.duration,0.,1.)
	motion.visible=seconds>=0 and f<1.
	if not motion.visible: return
	var mode=data.motion
	var steady=_sustained()
	var charge:float=_peak
	var attack=smoothstep(.0,charge,f)
	var release=1.-smoothstep(1.-params.decay,1.,f)
	var p=clampf((f-charge*.7)/(1.-charge*.7),0.,1.)
	var e=1.-pow(1.-p,3.)
	var flash=exp(-absf(f-charge)*25.)
	var echo=exp(-absf(f-charge-.164)*17.)
	var amp=(.065+attack*.865+.31*flash+.119*echo)*release
	var sz=(.4+.6*attack+.036*flash)*(1.-.14*(1.-release))
	var offset=Vector3.ZERO
	var beat=f*TAU
	if steady:
		p=f
		flash=.4+.36*sin(beat*2.)+.2*cos(beat*5.)
		amp=.91+.105*flash
		sz=1.
		if mode=="pulse": sz+=.041*sin(beat*2.)
	elif mode in ["close","collapse"]:
		amp=(.85+.22*exp(-absf(f-.71)*19.))*release
		sz=1.
	match mode:
		"shot","dash","jump":
			var travel=smoothstep(.07,.88,f)
			offset.x=lerpf(-1.83,1.83,travel)
			if mode=="shot": offset.y=sin(travel*PI)*.21
			if mode=="jump": offset.y=sin(travel*PI)*1.12
			if asset_id=="movement.wall": offset.y=.84*travel
		"meteor": offset=Vector3(lerpf(-1.57,1.1,f),2.6*(1.-f*f),0.)
		"lift": offset.y=1.18*p
		"drift": offset.y=.092*sin(beat*2.)
		"open": sz*=.09+.91*smoothstep(0.,.56,f)
		"close","collapse": sz*=1.-.955*smoothstep(.34,.98,f)
		"charge": sz*=.46+.64*smoothstep(.0,.82,f)
		"burst","flash","impact": sz*=.53+.47*e
		"breathe": sz*=.973+.041*sin(beat*2.)
		"cross": sz*=.35+2.6*p*p
		"swing": offset.x=.67*(p-.5)
	amp*=params.opacity*params.emission
	motion.position=offset.rotated(Vector3.UP,deg_to_rad(params.direction))*params.scale
	motion.scale=Vector3.ONE*maxf(sz*params.scale,.0001)
	for i in parts.size():
		var part:Dictionary=parts[i]
		var node:Node3D=part.node
		var m:ShaderMaterial=part.mat
		var name_id:String=part.style
		var s:Vector3=part.radius
		var pos:Vector3=part.origin
		var gain:float=part.gain
		var angles:Vector3=part.ang
		var phase=p
		if not steady:
			var start:float=part.delay
			gain*=smoothstep(start,start+minf(.126,charge*.81),f) if start>0. else 1.
			if part.tail>0.: gain*=1.-smoothstep(part.tail,1.,f)
			if start>0.: phase=clampf((p-start)/(1.-start),0.,1.)
		if part.spin!=0.:
			var spin:float=part.spin*params.rotation
			if steady and spin!=0.:
				var turns=spin*params.duration/TAU
				angles.y+=beat*roundf(turns)+(turns-roundf(turns))*sin(beat)
			else: angles.y+=spin*t
		if part.radial: s*=params.radius
		if part.spread: s*=.34+.66*e
		if part.rise:
			s.y*=.06+.94*e
			if name_id in ["column","tornado"]: pos.y*=.06+.94*e
		if part.scatter:
			s*=.18+.86*e
			pos.y+=sin(p*PI)*.49
		if part.flash: gain*=.1+flash*1.12+.6*(1.-p)+echo*.22
		if part.arc:
			gain*=.71+.29*absf(sin((beat*8. if steady else t*12.3)+i))
			if not steady and data.category=="Lightning":
				gain*=.65+.65*flash+.41*echo
				if name_id=="strike": s.y*=.2+.8*smoothstep(.0,charge,f)
		if part.float and steady:
			pos.y+=.074*sin(beat*2.+i)
		if part.trail:
			s.x*=params.trail
			if mode=="swing": angles.z+=(p-.46)*.92
			if mode in ["dash","shot","jump"]: s.x*=.46+.64*sin(PI*f)
		if part.ground: pos.y=maxf(.016,pos.y)
		if mode=="steps":
			var q=clampf((f-.133*(i%5))*2.18,0.,1.)
			gain*=sin(q*PI)*1.47
			phase=q
			s*=.59+.51*smoothstep(.0,.39,q)
		if mode=="collapse" and name_id in ["pulse","shock","spray"]: gain*=smoothstep(.48,.71,f)
		if mode=="blink":
			gain*=1.-.85*exp(-absf(f-.5)*16.)
			if name_id=="pulse": gain*=smoothstep(.26,.64,f) if i else 1.-smoothstep(.34,.68,f)
		if name_id=="pool": pos.y=.019
		if mode=="steps":
			node.visible=gain>.001
		node.position=pos
		node.rotation=angles
		node.scale=s
		m.set_shader_parameter(&"clock",t)
		m.set_shader_parameter(&"phase",float(phase))
		m.set_shader_parameter(&"power",amp*gain)
		if part.respond: m.set_shader_parameter(&"accent_pulse",flash)
	if breach: breach.seek(f,amp)

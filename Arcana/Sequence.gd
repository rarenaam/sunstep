extends Node3D
## Deterministic timeline player shared by the workbench, baker and ZIP scenes.
const Effect=preload("res://Arcana/Effect.gd")
const Registry=preload("res://Arcana/Registry.gd")
var layers=[]
var players=[]
var time=0.
var total=1.
var running=true
var loop=false
signal completed

func build(source:Array,quality:int=2):
	if not Registry.validate(source): return false
	for child in players: child.free()
	players.clear()
	layers=source.duplicate(true)
	total=Registry.length_all(layers)
	for l in layers:
		var player=Effect.new()
		player.autoplay=false
		add_child(player)
		player.position=Vector3(l.pos[0],l.pos[1],l.pos[2])
		player.rotation_degrees=Vector3(l.angles[0],l.angles[1],l.angles[2])
		player.configure(l.id,l.params,quality)
		players.append(player)
	seek(0.)
	return true

static func sample(track:Array,phase:float,fallback:float)->float:
	if track.is_empty(): return fallback
	if phase<=track[0][0]: return track[0][1]
	if phase>=track[-1][0]: return track[-1][1]
	# Find the surrounding keys without retaining a playback cursor. Direct
	# seeking, reverse scrubbing and offline rendering evaluate identically.
	var lo=0
	var hi=track.size()-1
	while hi-lo>1:
		var mid=(lo+hi)>>1
		if track[mid][0]<=phase: lo=mid
		else: hi=mid
	var a=track[lo]
	var b=track[hi]
	var weight=inverse_lerp(a[0],b[0],phase)
	match a[2]:
		"Hold": return a[1]
		"Ease in": weight*=weight
		"Ease out": weight=weight*(2.-weight)
		"Smooth": weight=weight*weight*(3.-2.*weight)
	return lerpf(a[1],b[1],weight)

static func channel_value(l:Dictionary,key:String):
	if key.begins_with("pos_") or key.begins_with("angles_"):
		return l[key.get_slice("_",0)]["xyz".find(key.right(1))]
	return l.params[key]

static func is_enabled(l:Dictionary)->bool:
	return l.get("visible",true) and not l.get("group_muted",false)

func _animate(fx,l,phase):
	var pos=Vector3(l.pos[0],l.pos[1],l.pos[2])
	var angles=Vector3(l.angles[0],l.angles[1],l.angles[2])
	var refresh=false
	for key in l.tracks:
		var value=sample(l.tracks[key],phase,channel_value(l,key))
		if key.begins_with("pos_"):
			pos["xyz".find(key.right(1))]=value
		elif key.begins_with("angles_"):
			angles["xyz".find(key.right(1))]=value
		elif fx.params[key]!=value:
			fx.params[key]=value
			if key in ["direction","bloom","turbulence"]: refresh=true
	fx.position=pos
	fx.rotation_degrees=angles
	if refresh: fx.apply_values()

func seek(value):
	time=value
	for i in layers.size():
		var l=layers[i]
		var fx=players[i]
		var local_time=time-l.delay
		if not is_enabled(l):
			if fx.visible:
				fx.visible=false
				fx.seek(-1.)
			continue
		fx.visible=true
		var span=Registry.length_of(l)
		if l.get("repeat",false) and local_time>=span and time<total:
			local_time=fmod(local_time,span)
		if l.has("tracks"): _animate(fx,l,clampf(local_time/span,0.,1.))
		fx.seek(local_time)

func _process(delta):
	if not running or players.is_empty(): return
	var next=time+delta
	var end=next>=total
	if end:
		if loop: next=fmod(next,total)
		else:
			running=false
			next=total
	seek(next)
	if end and not loop: completed.emit()

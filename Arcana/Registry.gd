extends RefCounted

const ROOT="res://Arcana/"
const TYPES=["Fire","Ice","Lightning","Arcane","Void","Astral","Rifts","Rituals","Combat","Movement","Environment","Healing"]
const QUALITIES=["Low","Medium","High","Ultra"]
static var library:Dictionary={}
static var schema:Dictionary={}
static var extras:Dictionary={}
static var cache:Dictionary={}

static func read(path:String):
	var file=FileAccess.open(path,FileAccess.READ)
	if not file: return {}
	return JSON.parse_string(file.get_as_text())

static func init():
	if not library.is_empty(): return
	var manifest=read(ROOT+"manifest.json")
	schema=manifest["controls"]
	extras=manifest["collections"]
	for path in manifest["assets"]:
		var item=read(ROOT+path)
		assert(not library.has(item.id),"Duplicate ID")
		library[item.id]=item

static func texture(path:String)->Texture2D:
	if not cache.has(path):
		if not OS.has_feature("editor") and ResourceLoader.exists(path):
			cache[path]=load(path)
		if not cache.get(path):
			var im=Image.new()
			var status=im.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
			if status!=OK:
				push_error("Missing or unreadable Arcana texture "+path)
				return null
			im.generate_mipmaps()
			cache[path]=ImageTexture.create_from_image(im)
	return cache[path]

static func layer(id:String,overrides:Dictionary={})->Dictionary:
	init()
	var l={"id":id,"pos":[0.,0.,0.],"angles":[0.,0.,0.],"delay":0.0,"params":library[id].defaults.duplicate(true)}
	for k in overrides: l.params[k]=overrides[k]
	return l

static func length_of(l:Dictionary)->float:
	return l.params.duration/l.params.speed
static func length_all(layers:Array)->float:
	var limit=.01
	for l in layers: limit=maxf(limit,l.delay+length_of(l))
	return limit

static func validate(layers)->bool:
	init()
	if not layers is Array or layers.is_empty() or layers.size()>32: return false
	for l in layers:
		if not l is Dictionary or not library.has(l.get("id","")) or not l.get("params") is Dictionary: return false
		if not _valid_tracks(l): return false
		for field in ["pos","angles"]:
			if not l.get(field) is Array or l[field].size()!=3: return false
			for v in l[field]:
				if not (v is float or v is int) or not is_finite(v) or abs(v)>360: return false
		if not (l.get("delay") is float or l.get("delay") is int) or not is_finite(l.delay) or l.delay<0 or l.delay>60: return false
		for k in library[l.id].defaults:
			var val=l.params.get(k)
			if k in ["primary","secondary","accent"]:
				if not val is String or not val.is_valid_html_color(): return false
			elif k=="loop":
				if not val is bool: return false
			else:
				if not (val is float or val is int) or not is_finite(val) or val<schema[k][1]-.0001 or val>schema[k][2]+.0001: return false
	return true


# Only transient mesh/instance data belongs in the FIFO. Permanent texture
# handles and the shared quad remain in cache independently of this limit.
const RESOURCE_LIMIT=384
static var _resource_keys=[]
static func cache_resource(key,resource):
	if not cache.has(key):
		if _resource_keys.size()>=RESOURCE_LIMIT:
			cache.erase(_resource_keys.pop_front())
		_resource_keys.append(key)
	cache[key]=resource
	return resource

# Optional v2 fields keep the original layer schema usable for factory clips,
# player-created presets and native ZIPs. A key stores normalized layer time,
# the channel value and the interpolation to the following key.
const CHANNELS=["emission","opacity","scale","pos_x","pos_y","pos_z","angles_x","angles_y","angles_z","direction","turbulence","bloom"]
const CURVES=["Smooth","Linear","Ease in","Ease out","Hold"]

static func channel_range(channel:String):
	if channel.begins_with("pos_"):
		return ["Position "+channel.right(1).to_upper(),-12.,12.,.01]
	if channel.begins_with("angles_"):
		return ["Rotation "+channel.right(1).to_upper(),-180.,180.,.1]
	return schema[channel]

static func _valid_tracks(l:Dictionary)->bool:
	for flag in ["visible","repeat","group_muted","linked"]:
		if l.has(flag) and not l[flag] is bool: return false
	var group=l.get("group","")
	if not group is String or group.length()>32 or group.contains("\n"): return false
	var tracks=l.get("tracks",{})
	if not tracks is Dictionary or tracks.size()>CHANNELS.size(): return false
	for channel in tracks:
		if not channel in CHANNELS: return false
		var bounds=channel_range(channel)
		var track=tracks[channel]
		if not track is Array or track.size()>128: return false
		var previous=-1.
		for point in track:
			if not point is Array or point.size()!=3: return false
			if not (point[0] is float or point[0] is int) or not is_finite(point[0]): return false
			if not (point[1] is float or point[1] is int) or not is_finite(point[1]): return false
			if point[0]<=previous or point[0]<0 or point[0]>1: return false
			if point[1]<bounds[1]-.0001 or point[1]>bounds[2]+.0001: return false
			if not point[2] in CURVES: return false
			previous=point[0]
	return true

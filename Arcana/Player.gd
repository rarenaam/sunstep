extends "res://Arcana/Sequence.gd"
@export var clip:String=""
@export_range(0,3) var fidelity:int=2
@export var repeat:bool=true
func _ready():
	if clip.is_empty(): return
	var saved=Registry.read(clip)
	if not saved.has("layers") or not build(saved.layers,fidelity):
		push_error("Cannot load Arcana clip "+clip)
		return
	loop=repeat

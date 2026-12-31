class_name WillowRun
extends Node3D

const STATION_SCENE := preload("res://scenes/trail_npc.tscn")
const NPCS := [
	preload("res://resources/trainer.tres"),
	preload("res://resources/keeper.tres"),
	preload("res://resources/guide.tres")
]

@onready var spawn_point: Marker3D = $Spawn
var residents: Array[TrailNPC] = []
## The rest of the village, and everybody's walks. SunskipGame sets it up.
var life := VillageLife.new()
var old_route := OldRoute.new()
var wellspring := Wellspring.new()
var mood := SkyMood.new()
var meadow := Meadow.new()
var vegetation := ValleyVegetation.new()
var night := NightLights.new()
var clouds := Cloudscape.new()
var shafts := SunShafts.new()
var beyond := TheBeyond.new()
var center := TheCenter.new()
## The bedroom of the opening.
var room := HomeRoom.new()
## The pieces of the broken world that came back.
var homecoming := Homecoming.new()
## What stays when somebody leaves this world for The Beyond.
var _shared: Array[Node] = []
var _shown := {}
var _world := ""

func _ready() -> void:
	var terrain := ValleyGround.new()
	terrain.name = "Valley terrain"
	add_child(terrain)
	terrain.build(wellspring.land)

	var brook := ValleyBrook.new()
	brook.name = "Willow Brook"
	add_child(brook)
	brook.build(wellspring.land)

	var structures := Trailworks.new()
	structures.name = "Trails and landmarks"
	add_child(structures)
	structures.build()

	var course := ParkourCourse.new()
	course.name = "Trail School"
	add_child(course)
	course.build()
	WorldKit.bake_blocks(structures)

	var village := VillageBuildings.new()
	village.name = "Willow Village"
	add_child(village)
	village.build()

	var routes := TraversalRoutes.new()
	routes.name = "Forest and Brook Routes"
	add_child(routes)
	routes.build()

	old_route.name = "Old route"
	add_child(old_route)
	old_route.build()

	wellspring.name = "Wellspring"
	add_child(wellspring)
	wellspring.build()

	vegetation.name = "Vegetation"
	add_child(vegetation)
	vegetation.build(wellspring.land)

	beyond.name = "The Beyond"
	add_child(beyond)
	beyond.build(mood, ($WorldEnvironment as WorldEnvironment).environment)

	add_child(center)
	center.build()

	add_child(room)
	room.build()
	add_child(homecoming)

	meadow.name = "Meadow"
	add_child(meadow)
	meadow.build(wellspring.land)

	clouds.name = "Clouds"
	add_child(clouds)
	clouds.build(brook.landings)
	add_child(shafts)
	mood.name = "Mood"
	add_child(mood)
	mood.setup(($WorldEnvironment as WorldEnvironment).environment, $Sun as DirectionalLight3D)
	night.name = "Night lights"
	night.mood = mood
	add_child(night)

	spawn_point.position.y = ValleyGround.height(spawn_point.position.x, spawn_point.position.z) + 0.14
	_place_npcs()
	life.name = "VillageLife"
	add_child(life)
	_shared = [beyond, center, room, meadow, clouds, shafts, mood, spawn_point, $WorldEnvironment, $Sun]
	meadow.show_world("")

## Only one world is drawn: this valley, The Beyond, The Center, the Drift, your room or the
## last evening.
## `middle` is the heart of a world that is not this one.
func show_world(place: String, middle := BeyondLayout.CENTER) -> void:
	var world := place if place in [BeyondLayout.ID, CenterLayout.ID, Drift.ID, HomeLayout.ID, NightLayout.ID] else ""
	if world == _world and world != Drift.ID:
		return
	var away := world != ""
	for child in get_children():
		if child in _shared or child is DriftWorld or not child is Node3D or away == (_world != ""):
			continue
		if away:
			_shown[child] = (child as Node3D).visible
			(child as Node3D).visible = false
		else:
			(child as Node3D).visible = _shown.get(child, true)
	_world = world
	meadow.show_world(world)
	clouds.surround(middle, away)
	clouds.visible = not world in [HomeLayout.ID, CenterLayout.ID]
	if room.visible != (world == HomeLayout.ID):
		room.show_place(world == HomeLayout.ID)
	if beyond.visible != (world == BeyondLayout.ID):
		beyond.show_place(world == BeyondLayout.ID)
	if center.visible != (world == CenterLayout.ID):
		center.show_place(world == CenterLayout.ID)

func resident(speaker: String) -> TrailNPC:
	for npc: TrailNPC in residents + life.folk:
		if npc.profile.speaker == speaker:
			return npc
	return null

func _place_npcs() -> void:
	var places := ExpansionLayout.stations()
	var turns := [0.55, 0.38, -0.37]
	for i in NPCS.size():
		var npc := STATION_SCENE.instantiate() as TrailNPC
		npc.name = NPCS[i].speaker
		npc.profile = NPCS[i]
		npc.position = places[i]
		npc.rotation.y = PI + turns[i]
		add_child(npc)
		residents.append(npc)

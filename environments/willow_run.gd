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
var old_route := OldRoute.new()
var wellspring := Wellspring.new()
var mood := SkyMood.new()
var meadow := Meadow.new()
var night := NightLights.new()
var clouds := Cloudscape.new()
var shafts := SunShafts.new()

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

	var vegetation := ValleyVegetation.new()
	vegetation.name = "Vegetation"
	add_child(vegetation)
	vegetation.build(wellspring.land)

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

func resident(speaker: String) -> TrailNPC:
	for npc in residents:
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

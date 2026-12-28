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

	var clouds := Cloudscape.new()
	clouds.name = "Clouds"
	add_child(clouds)
	clouds.build(brook.landings)
	mood.name = "Mood"
	add_child(mood)
	mood.setup(($WorldEnvironment as WorldEnvironment).environment, $AfternoonSun as DirectionalLight3D, clouds)

	spawn_point.position.y = ValleyGround.height(spawn_point.position.x, spawn_point.position.z) + 0.14
	_place_npcs()

func resident(speaker: String) -> TrailNPC:
	for npc in residents:
		if npc.profile.speaker == speaker:
			return npc
	return null

func _place_npcs() -> void:
	# Marcus teaches at Trail School on Dawn Isle. The others stay in the village.
	var places := [ExpansionLayout.school(Vector2(-7.1, 2.6)), ExpansionLayout.ground(Vector2(0.38, 6.59)),
		ExpansionLayout.ground(Vector2(3.44, 1.3))]
	var turns := [0.55, 0.38, -0.37]
	for i in NPCS.size():
		var npc := STATION_SCENE.instantiate() as TrailNPC
		npc.name = NPCS[i].speaker
		npc.profile = NPCS[i]
		npc.position = places[i]
		npc.rotation.y = PI + turns[i]
		add_child(npc)
		residents.append(npc)

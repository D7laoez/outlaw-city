extends Node
## Verifies the Poly Haven PBR textures are imported and bound to the city
## materials, and reports the Kenney model paths used by the game.

func _ready() -> void:
	var road := CityGenerator.road_material()
	var walk := CityGenerator.walk_material()
	var building := CityGenerator.building_material()
	print("ROAD_TEX: ", road.albedo_texture.resource_path if road.albedo_texture else "NONE")
	print("ROAD_NORMAL: ", road.normal_texture.resource_path if road.normal_texture else "NONE")
	print("WALK_TEX: ", walk.albedo_texture.resource_path if walk.albedo_texture else "NONE")
	print("BUILDING_NORMAL: ", building.normal_texture.resource_path if building.normal_texture else "NONE")
	print("MODELS: char=", ResourceLoader.exists("res://assets/characters/kenney/character-medium.glb"),
		" car=", ResourceLoader.exists("res://assets/vehicles/kenney/sedan.glb"))
	var ok := road.albedo_texture != null and walk.albedo_texture != null and building.normal_texture != null
	print("MATERIAL_RESULT: ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)

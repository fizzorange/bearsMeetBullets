extends GMObject
## obj_campfire: burns anything standing in it. Bears wear it down.

var durability := 50.0


func _create() -> void:
	add_to_group("campfire")
	collision_layer = LAYER_CAMPFIRE

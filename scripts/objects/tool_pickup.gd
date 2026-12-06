extends GMObject
## obj_axe / obj_pickaxe / obj_pickaxe_wood: walk over it to pick up the tool.

@export var tool_name := "axe"


func _create() -> void:
	collision_layer = LAYER_ITEM


func on_player(p: GMObject) -> void:
	p.set(tool_name, 1)
	destroy()

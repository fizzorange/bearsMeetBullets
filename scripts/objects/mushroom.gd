extends GMObject
## obj_mushroom (+300 hunger, +20 hp) and obj_mushroom_poison (makes you trip:
## scrambled controls and a psychedelic overlay for 500 steps).

@export var poison := false


func _create() -> void:
	collision_layer = LAYER_ITEM


func on_player(p: GMObject) -> void:
	if poison:
		p.trip = 1
	else:
		p.hunger += 300
		p.hp += 20
	destroy()

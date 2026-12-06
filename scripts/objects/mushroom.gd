class_name Mushroom
extends GameObject
## Eaten on touch: +300 hunger and +20 hp, or for the poison variant, a trip
## (scrambled controls and a psychedelic overlay for 500 ticks).

const HUNGER_GAIN := 300
const HP_GAIN := 20

@export var poison := false


func _create() -> void:
	collision_layer = Collision.ITEM


func _is_static() -> bool:
	return true


func touched_by_player(p: Player) -> void:
	if poison:
		p.tripping = true
	else:
		p.hunger += HUNGER_GAIN
		p.hp += HP_GAIN
	destroy()

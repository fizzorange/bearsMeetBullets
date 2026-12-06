class_name BerryBush
extends GameObject
## Walk into it to eat the berries; they regrow after 5000 ticks.
## The poison variant (objects/berry_bush_poison.tscn) has negative gains.

const REGROW_TIME := 5000
const SPR_EMPTY := "spr_bush"

@export var full_sprite := "spr_Berry_bush"
@export var hunger_gain := 1000
@export var hp_gain := 50

var has_berries := true


func _create() -> void:
	collision_layer = Collision.ITEM


func _alarm(_index: int) -> void:
	has_berries = true


func _step() -> void:
	if has_berries:
		sprite_index = full_sprite
	else:
		sprite_index = SPR_EMPTY
		if alarms[0] < 0:
			alarms[0] = REGROW_TIME


func touched_by_player(p: Player) -> void:
	if has_berries:
		p.hunger += hunger_gain
		p.hp += hp_gain
	has_berries = false

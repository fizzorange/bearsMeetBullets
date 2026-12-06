extends GMObject
## obj_berry_bush / obj_berry_bush_poison: eat the berries, they regrow
## after 5000 steps. Poison bushes hurt instead of help.

@export var full_sprite := "spr_Berry_bush"
@export var hunger_gain := 1000
@export var hp_gain := 50

var berries := 1


func _create() -> void:
	collision_layer = LAYER_ITEM


func _alarm(index: int) -> void:
	if index == 0:
		berries = 1


func _step() -> void:
	if berries == 0:
		sprite_index = "spr_bush"
		if alarm[0] < 0:
			alarm[0] = 5000
	if berries == 1:
		sprite_index = full_sprite


func on_player(p: GMObject) -> void:
	if berries == 1:
		p.hunger += hunger_gain
		p.hp += hp_gain
	berries = 0

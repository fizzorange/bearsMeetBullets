class_name Furnace
extends GameObject
## Stand in it and hold E to smelt 3 rock into 1 metal (takes 300 ticks).
## The metal goes straight to whoever put the rock in.

const ROCK_PER_METAL := 3
const SMELT_TIME := 300
const SPR_IDLE := "spr_furnace"
const SPR_BURNING := "spr_furnace_fire"

var smelting := false
var _smelter: Player


func _create() -> void:
	collision_layer = Collision.ITEM


func _alarm(_index: int) -> void:
	sprite_index = SPR_IDLE
	smelting = false
	if is_instance_valid(_smelter) and not _smelter.destroyed:
		_smelter.metal += 1
	_smelter = null


func touched_by_player(p: Player) -> void:
	if p.input.use and not smelting and p.rock >= ROCK_PER_METAL:
		smelting = true
		_smelter = p
		p.rock -= ROCK_PER_METAL
		sprite_index = SPR_BURNING
		if alarms[0] < 0:
			alarms[0] = SMELT_TIME

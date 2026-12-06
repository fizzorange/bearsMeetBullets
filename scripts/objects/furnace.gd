class_name Furnace
extends GameObject
## Stand in it and hold E to smelt 3 rock into 1 metal (takes 300 ticks).
## The finished bar drops in front of the furnace for anyone to pick up.

const ROCK_PER_METAL := 3
const SMELT_TIME := 300
const SPR_IDLE := "spr_furnace"
const SPR_BURNING := "spr_furnace_fire"
const BAR_SCENE := preload("res://objects/metal_bar.tscn")
## Where bars land: just below the furnace's footprint, so they're not
## grabbed the instant they appear by someone standing in the furnace.
const BAR_DROP_Y := 104.0
const BAR_SPREAD_X := 28.0

var smelting := false


func _create() -> void:
	collision_layer = Collision.ITEM


func _alarm(_index: int) -> void:
	sprite_index = SPR_IDLE
	smelting = false
	var at := position + Vector2(randf_range(-BAR_SPREAD_X, BAR_SPREAD_X), BAR_DROP_Y)
	Game.spawn(BAR_SCENE, at, Game.LAYER_BUILDING)


func touched_by_player(p: Player) -> void:
	if p.input.use and not smelting and p.rock >= ROCK_PER_METAL:
		smelting = true
		p.rock -= ROCK_PER_METAL
		sprite_index = SPR_BURNING
		if alarms[0] < 0:
			alarms[0] = SMELT_TIME

class_name Turret
extends GameObject
## Its huge collision mask is its range. Every 10th tick it fires one bullet
## for each bear in range (each bullet aims at the bear nearest the turret).

const FIRE_INTERVAL := 10
const BULLET_SCENE := preload("res://objects/bullet.tscn")

var tick := 0


func _create() -> void:
	collision_mask = Collision.BEAR
	monitoring = true


func _step() -> void:
	tick += 1


func _collide() -> void:
	if tick % FIRE_INTERVAL != 0:
		return
	for other in live_overlaps():
		if other is Bear:
			Game.spawn(BULLET_SCENE, position, Game.LAYER_BULLET)

class_name Turret
extends GameObject
## Its huge collision mask is its range. Every 10th tick it fires at the
## nearest bear in range (Swarm does the aiming and shooting), turning to
## face left or right toward its target.

var tick := 0


func _create() -> void:
	add_to_group(&"turret")
	# Spread turrets' shots over the 10-tick cycle so they don't all aim at once.
	tick = randi() % Swarm.FIRE_INTERVAL


func _step() -> void:
	tick += 1


## Faces the way it's shooting (the sprite points right).
func face(dir_x: float) -> void:
	if dir_x != 0.0:
		sprite.scale.x = -1.0 if dir_x < 0.0 else 1.0

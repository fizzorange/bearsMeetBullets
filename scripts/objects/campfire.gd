class_name Campfire
extends GameObject
## Burns anything standing in it (the player too). Bears wear it down.

var durability := 50.0


func _create() -> void:
	collision_layer = Collision.CAMPFIRE
	add_to_group(&"campfire")


func wear(amount: float) -> void:
	durability -= amount
	if durability <= 0:
		destroy()

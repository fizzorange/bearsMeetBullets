class_name PlayerInput
extends RefCounted
## What a player is pressing this tick. Filled from the keyboard for the local
## player, or from network messages for remote players.

var left := false
var right := false
var down := false
var up := false
## E held (smelting in a furnace).
var use := false
## Space pressed: consumed by the player's next step.
var wake := false


static func local_bits() -> int:
	var bits := 0
	if Input.is_action_pressed(&"move_left"):
		bits |= 1
	if Input.is_action_pressed(&"move_right"):
		bits |= 2
	if Input.is_action_pressed(&"move_down"):
		bits |= 4
	if Input.is_action_pressed(&"move_up"):
		bits |= 8
	if Input.is_action_pressed(&"build_place"):
		bits |= 16
	return bits


func set_bits(bits: int) -> void:
	left = bits & 1 != 0
	right = bits & 2 != 0
	down = bits & 4 != 0
	up = bits & 8 != 0
	use = bits & 16 != 0

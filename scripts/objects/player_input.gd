class_name PlayerInput
extends RefCounted
## What a player is pressing, packed as bits for sending over the network.

const LEFT := 1
const RIGHT := 2
const DOWN := 4
const UP := 8
const USE := 16
const MOVE_KEYS := LEFT | RIGHT | DOWN | UP

var bits := 0
## E held (smelting in a furnace).
var use: bool:
	get:
		return bits & USE != 0
## Space pressed: consumed by the player's next step.
var wake := false


static func local_bits() -> int:
	var b := 0
	if Input.is_action_pressed(&"move_left"):
		b |= LEFT
	if Input.is_action_pressed(&"move_right"):
		b |= RIGHT
	if Input.is_action_pressed(&"move_down"):
		b |= DOWN
	if Input.is_action_pressed(&"move_up"):
		b |= UP
	if Input.is_action_pressed(&"build_place"):
		b |= USE
	return b


func set_bits(value: int) -> void:
	bits = value

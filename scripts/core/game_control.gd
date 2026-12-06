class_name GameControl
extends Node2D
## Keeps the kill count and handles the global keys: R restarts after dying,
## and the original game's debug keys T (instant death) and G (god mode, a
## one-shot boost).
##
## Sits on the Instances_2 layer so it runs after the player each tick.

const GOD_MODE_SPEED := 8.0
const GOD_MODE_HP := 100000.0
const GOD_MODE_HUNGER_BONUS := 1000.0
const GOD_MODE_RESOURCES := 999

var kills := 0


func _ready() -> void:
	Game.control = self


func _physics_process(_delta: float) -> void:
	var player := Game.player
	if not is_instance_valid(player):
		return
	if Input.is_action_just_pressed(&"restart") and player.is_dead:
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed(&"debug_suicide"):
		player.hp = 0
	if Input.is_action_just_pressed(&"debug_godmode"):
		_god_mode(player)


func _god_mode(player: Player) -> void:
	player.walk_speed = GOD_MODE_SPEED
	player.max_hp = GOD_MODE_HP
	player.hp = GOD_MODE_HP
	player.hunger += GOD_MODE_HUNGER_BONUS
	player.rock = GOD_MODE_RESOURCES
	player.wood = GOD_MODE_RESOURCES
	player.metal = GOD_MODE_RESOURCES

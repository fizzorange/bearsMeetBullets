class_name GameControl
extends Node2D
## Reads this machine's keyboard each tick and turns it into player input and
## actions (sent to the server when we're a client), applies actions on the
## server, and keeps the kill count.
##
## Keys: R restarts after dying (respawns you when other players are around),
## and the original game's debug keys T (instant death) and G (god mode, a
## one-shot boost).

const BUILDER_SCENE := preload("res://objects/builder.tscn")
const GOD_MODE_SPEED := 8.0
const GOD_MODE_HP := 100000.0
const GOD_MODE_HUNGER_BONUS := 1000.0
const GOD_MODE_RESOURCES := 999

var kills := 0


func _ready() -> void:
	Game.control = self
	# Read input before any player moves this tick.
	process_physics_priority = -100
	if not Net.dedicated:
		get_parent().get_parent().get_node(^"Instances_1").add_child.call_deferred(BUILDER_SCENE.instantiate())


func _physics_process(_delta: float) -> void:
	if Net.dedicated:
		return
	var bits := PlayerInput.local_bits()
	if Game.authority:
		if is_instance_valid(Game.local_player):
			Game.local_player.input.set_bits(bits)
	elif Game.sync:
		Game.sync.send_input(bits)
	if Input.is_action_just_pressed(&"wake"):
		request_action(&"wake")
	if Input.is_action_just_pressed(&"restart"):
		request_action(&"restart")
	if Input.is_action_just_pressed(&"debug_suicide"):
		request_action(&"suicide")
	if Input.is_action_just_pressed(&"debug_godmode"):
		request_action(&"godmode")


## Performs an action for the local player, via the server if we're a client.
func request_action(action: StringName, args: Array = []) -> void:
	if Game.authority:
		if is_instance_valid(Game.local_player):
			handle_action(Game.local_player, action, args)
	elif Game.sync:
		Game.sync.send_action(action, args)


## Server side.
func handle_action(player: Player, action: StringName, args: Array) -> void:
	match action:
		&"wake":
			player.input.wake = true
		&"restart":
			if player.is_dead:
				if multiplayer.get_peers().is_empty() and player == Game.local_player:
					# Playing alone: restart the whole world, like the original.
					get_tree().reload_current_scene()
				else:
					player.respawn()
		&"suicide":
			player.hp = 0
		&"godmode":
			_god_mode(player)
		&"build":
			if args.size() == 2 and args[0] is int and args[1] is Vector2:
				Builder.try_build(player, args[0], args[1])


func _god_mode(player: Player) -> void:
	player.walk_speed = GOD_MODE_SPEED
	player.max_hp = GOD_MODE_HP
	player.hp = GOD_MODE_HP
	player.hunger += GOD_MODE_HUNGER_BONUS
	player.rock = GOD_MODE_RESOURCES
	player.wood = GOD_MODE_RESOURCES
	player.metal = GOD_MODE_RESOURCES

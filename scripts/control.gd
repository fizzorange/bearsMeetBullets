extends Node2D
## obj_control: kill counter plus the R / T / G keys.
## T (instant death) and G (one-shot god mode) were debug keys in the original.

var godhood := 0
var kills := 0


func _ready() -> void:
	GM.control = self


func _physics_process(_delta: float) -> void:
	var player := GM.player
	if player == null:
		return
	if Input.is_action_just_pressed("restart") and player.dead == 1:
		get_tree().reload_current_scene()
		return
	if Input.is_action_just_pressed("debug_suicide"):
		player.hp = 0
	if Input.is_action_just_pressed("debug_godmode"):
		if godhood == 1:
			godhood = 0
		godhood = 1

	if godhood == 1:
		player.spd = 8
		player.maxhp = 100000
		player.hp = 100000
		player.hunger += 1000
		player.rock = 999
		player.wood = 999
		player.metal = 999
		godhood = 0

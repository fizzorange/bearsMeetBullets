extends GMObject
## obj_player. Ported from its Create, Alarm 0/1, Keyboard W/A/S/D,
## Key Press Space, Step, and Collision (campfire, shelter) events.

var spd := 3.0
var hunger := 3000.0
var maxhunger := 3000.0
var dead := 0
var trip := 0
var sleep := 0
var nomove := 0
var tired := 1
var hp := 1000.0
var maxhp := 1000.0
var axe := 0
var wood := 0
var pickaxe := 0
var pickaxe_wood := 0
var rock := 0
var metal := 0


func _create() -> void:
	GM.player = self
	collision_layer = LAYER_PLAYER
	collision_mask = LAYER_CAMPFIRE | LAYER_ITEM
	monitoring = true


func _alarm(index: int) -> void:
	if index == 0:
		trip = 0
	elif index == 1:
		tired = 1


func _step() -> void:
	# Keyboard events (GameMaker runs them in key-code order: A, D, S, W).
	var key_a := Input.is_action_pressed("move_left")
	var key_d := Input.is_action_pressed("move_right")
	var key_s := Input.is_action_pressed("move_down")
	var key_w := Input.is_action_pressed("move_up")
	if key_a:
		if not nomove:
			if trip == 0:
				position.x -= spd
			if trip == 1:
				position.y += spd
		if not nomove:
			sprite_index = "spr_player_run_left"
	if key_d:
		if not nomove:
			if trip == 0:
				position.x += spd
			if trip == 1:
				position.y -= spd
		if not nomove:
			sprite_index = "spr_player_run_right"
	if key_s:
		if not nomove:
			if trip == 0:
				position.y += spd
			if trip == 1:
				position.x -= spd
		if not key_a and not nomove:
			sprite_index = "spr_player_run_right"
	if key_w:
		if not nomove:
			if trip == 0:
				position.y -= spd
			if trip == 1:
				position.x += spd
		if not key_d and not nomove:
			sprite_index = "spr_player_run_left"

	# Key Press Space: wake up.
	if Input.is_action_just_pressed("wake"):
		sleep = 0
		nomove = 0

	# Step.
	hunger = clampf(hunger, 0, maxhunger)
	hp = clampf(hp, 0, maxhp)
	if hunger == 0:
		hp -= 1
	if hp > 0:
		hunger -= 0.3
	if not (key_a or key_d or key_s or key_w):
		sprite_index = "spr_player"
	if hp <= 0:
		dead = 1
		sprite_index = "spr_player_dead"
	if trip == 1 and alarm[0] < 0:
		alarm[0] = 500
	if sleep == 1:
		nomove = 1
		hp += 0.5
		hunger -= 1
	if dead == 1:
		nomove = 1
		sleep = 0
	if tired == 0 and alarm[1] < 0:
		alarm[1] = 100
	if pickaxe == 1:
		pickaxe_wood = 0


func _collide() -> void:
	for other in live_overlaps():
		if other.is_in_group("campfire"):
			hp -= 2
		if other.is_in_group("shelter") and tired == 1:
			sleep = 1
			tired = 0
		if other.has_method("on_player"):
			other.on_player(self)

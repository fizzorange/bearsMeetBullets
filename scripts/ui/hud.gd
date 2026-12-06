extends Control
## The on-screen HUD, drawn on a 1366x768 GUI layer using the original
## coordinates, fonts and draw order.

const FONT_HUD := preload("res://assets/fonts/font_hud.fnt")
const FONT_DIE := preload("res://assets/fonts/font_die.fnt")
const HUNGER_COLOR := Color8(255, 160, 64)
const BAR_X := 565.0
const BAR_LENGTH := 150.0
const BAR_HEIGHT := 25.0

## Build hotbar: [icon sprite, icon x, icon y, key label x]. Key labels sit at y = 700.
const HOTBAR := [
	["spr_campfire", 70, 700, 70],
	["spr_shelter_small", 120, 740, 120],
	["spr_furnace_small", 170, 730, 170],
	["spr_pickaxe_wood_big", 220, 730, 220],
	["spr_pickaxe_big", 270, 730, 270],
	["spr_axe_big", 320, 730, 320],
	["spr_turret_small", 390, 730, 370],
]

var _font: FontFile = FONT_HUD
var _color := Color.BLACK


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var player := Game.local_player
	var control := Game.control
	if not is_instance_valid(player) or not is_instance_valid(control):
		return
	_font = FONT_HUD
	_color = Color.BLACK

	# Hunger and health bars.
	_text(BAR_X, 15, str(roundi(player.hunger / 100.0)))
	_sprite("spr_hunger", BAR_X - 20, 20)
	_sprite("spr_health", BAR_X - 20, 63)
	_bar(BAR_X, 10, player.hunger / player.max_hunger, HUNGER_COLOR)
	_bar(BAR_X, 50, player.hp / player.max_hp, Color.RED)

	# Resources.
	_text(740, 54, str(player.wood))
	_sprite("spr_wood", 730, 64)
	_text(790, 54, str(player.rock))
	_sprite("spr_rock", 780, 64)
	_text(840, 54, str(player.metal))
	_sprite("spr_metal", 830, 64)

	# Tools held.
	if player.has_axe:
		_sprite("spr_axe", 20, 705)
	if player.has_pickaxe:
		_sprite("spr_pickaxe", 20, 740)
	if player.has_wood_pickaxe:
		_sprite("spr_pickaxe_wood", 20, 740)
	if player.tripping:
		_sprite("spr_trip", -300, -200)

	# Build hotbar.
	for i in HOTBAR.size():
		var slot: Array = HOTBAR[i]
		_sprite(slot[0], slot[1], slot[2])
		_text(slot[3], 700, str(i + 1))
	if is_instance_valid(Game.builder) and Game.builder.selected >= 0:
		_text(110, 680, "E to Build, Tab to cancel")

	_text(10, 10, "Kills: %d" % control.kills)
	if Game.swarm:
		_text(10, 10 + _font.fixed_size + 4, "Bears: %d" % Game.swarm.bear_count())
		_text(10, 10 + (_font.fixed_size + 4) * 2, "BPS: " + (("%.2f" % Game.swarm.bps) if Game.swarm.bps < 1e6 else String.num_scientific(snappedf(Game.swarm.bps, pow(10.0, floorf(log(Game.swarm.bps) / log(10.0)) - 2)))))
	_draw_server_info()

	if player.is_dead:
		_color = Color.RED
		_font = FONT_DIE
		_text(490, 300, "YOU DIED")
		_color = Color.BLACK
		_font = FONT_HUD
		_text(360, 580, "Press R to Restart")


## Top right: how others can join, or why they can't.
func _draw_server_info() -> void:
	var lines := PackedStringArray()
	if Net.game_notice != "":
		lines.append(Net.game_notice)
	elif Net.hosting and Net.using_steam:
		lines.append("Steam game open: friends can join from Join > Steam games")
	elif Net.hosting:
		var addrs := Net.local_addresses()
		var where := ", ".join(addrs) if not addrs.is_empty() else "your IP"
		lines.append("Hosting: join at %s  port %d" % [where, Net.port])
	if Game.players.size() > 1:
		lines.append("Players: %d" % Game.players.size())
	lines.append("Seed: %d" % Game.world_seed)
	var size := _font.fixed_size
	var y := 10.0
	for line in lines:
		var w := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_text(get_size().x - w - 10, y, line)
		y += size + 4


## Draws text with its top-left corner at (x, y).
func _text(x: float, y: float, s: String) -> void:
	var size := _font.fixed_size
	draw_string(_font, Vector2(x, y + _font.get_ascent(size)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _color)


## Draws a sprite with its origin at (x, y). Like the original it draws
## frame 1, which is frame 0 for single-frame sprites (the 2-frame campfire
## icon shows its second frame).
func _sprite(sprite_name: String, x: float, y: float) -> void:
	var info := GameSprite.info(sprite_name)
	var size := Vector2(info.w, info.h)
	var frame := posmod(1, info.frames)
	var dest := Rect2(Vector2(x, y) - info.origin, size)
	draw_texture_rect_region(GameSprite.texture_for(sprite_name), dest, Rect2(Vector2(frame * size.x, 0), size))


## A filled bar (fraction 0..1) on a black background with a black border.
func _bar(x: float, y: float, fraction: float, fill: Color) -> void:
	var box := Rect2(x, y, BAR_LENGTH, BAR_HEIGHT)
	draw_rect(box, Color.BLACK)
	var amount := clampf(fraction * 100.0, 0, 100)
	if amount > 0:
		draw_rect(Rect2(x, y, BAR_LENGTH * amount / 100.0, BAR_HEIGHT), fill)
	draw_rect(box, Color.BLACK, false, 1.0)

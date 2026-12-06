extends Control
## obj_control's Draw GUI event, drawn on a 1366x768 GUI layer with the
## original coordinates, fonts, and draw order.

const FONT_HUD := preload("res://assets/fonts/font_hud.fnt")
const FONT_DIE := preload("res://assets/fonts/font_die.fnt")
const HUNGER_COLOR := Color8(255, 160, 64)
const BUILD_HINT_SPRITES := ["spr_campfire", "spr_shelter", "spr_furnace", "spr_pickaxe_wood", "spr_pickaxe", "spr_axe", "spr_turret"]

var _font: Font = FONT_HUD
var _color := Color.BLACK


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var player := GM.player
	var control := GM.control
	if player == null or control == null:
		return
	_font = FONT_HUD
	_color = Color.BLACK

	_text(565, 15, str(roundi(player.hunger / 100.0)))
	_sprite("spr_hunger", 1, 545, 20)
	_sprite("spr_health", 1, 545, 63)
	var topx := 565.0
	var topy := 10.0
	var barlength := 150.0
	var barheight := 25.0
	_healthbar(topx, topy, topx + barlength, topy + barheight, player.hunger / player.maxhunger * 100.0, HUNGER_COLOR)
	_healthbar(565, 50, 565 + barlength, 50 + barheight, player.hp / player.maxhp * 100.0, Color.RED)

	_text(740, 54, str(player.wood))
	_sprite("spr_wood", 1, 730, 64)
	_text(790, 54, str(player.rock))
	_sprite("spr_rock", 1, 780, 64)
	_text(840, 54, str(player.metal))
	_sprite("spr_metal", 1, 830, 64)

	if player.axe == 1:
		_sprite("spr_axe", 1, 20, 705)
	if player.pickaxe == 1:
		_sprite("spr_pickaxe", 1, 20, 740)
	if player.pickaxe_wood == 1:
		_sprite("spr_pickaxe_wood", 1, 20, 740)
	if player.trip == 1:
		_sprite("spr_trip", 1, -300, -200)

	# Build hotbar.
	_sprite("spr_campfire", 1, 70, 700)
	_text(70, 700, "1")
	_sprite("spr_shelter_small", 1, 120, 740)
	_text(120, 700, "2")
	_sprite("spr_furnace_small", 1, 170, 730)
	_text(170, 700, "3")
	_sprite("spr_pickaxe_wood_big", 1, 220, 730)
	_text(220, 700, "4")
	_sprite("spr_pickaxe_big", 1, 270, 730)
	_text(270, 700, "5")
	_sprite("spr_axe_big", 1, 320, 730)
	_text(320, 700, "6")
	_sprite("spr_turret_small", 1, 390, 730)
	_text(370, 700, "7")

	if GM.builder and GM.builder.sprite_index in BUILD_HINT_SPRITES:
		_text(110, 680, "E to Build, Tab to cancel")

	_text(10, 10, str(control.kills))

	if player.dead == 1:
		_color = Color.RED
		_font = FONT_DIE
		_text(490, 300, "YOU DIED")
		_color = Color.BLACK
		_font = FONT_HUD
		_text(360, 580, "Press R to Restart")


## draw_text: (x, y) is the top-left of the text.
func _text(x: float, y: float, s: String) -> void:
	var size := (_font as FontFile).fixed_size
	draw_string(_font, Vector2(x, y + _font.get_ascent(size)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _color)


## draw_sprite: (x, y) is where the sprite's origin goes.
func _sprite(sprite_name: String, subimg: int, x: float, y: float) -> void:
	var info := GMSprite.info(sprite_name)
	var w: float = info.w
	var h: float = info.h
	var frame := posmod(subimg, info.frames)
	var dest := Rect2(Vector2(x, y) - info.origin, Vector2(w, h))
	draw_texture_rect_region(GMSprite.texture_for(sprite_name), dest, Rect2(frame * w, 0, w, h))


## draw_healthbar with a black background and border.
func _healthbar(x1: float, y1: float, x2: float, y2: float, amount: float, fill: Color) -> void:
	amount = clampf(amount, 0, 100)
	var box := Rect2(x1, y1, x2 - x1, y2 - y1)
	draw_rect(box, Color.BLACK)
	if amount > 0:
		draw_rect(Rect2(x1, y1, (x2 - x1) * amount / 100.0, y2 - y1), fill)
	draw_rect(box, Color.BLACK, false, 1.0)

class_name GameSprite
extends Sprite2D
## A sprite strip (all frames side by side in one PNG) with an origin point
## and a fractional `image_index` that advances by `image_speed` frames at the
## sprite's own fps, like a GameMaker sprite.
##
## Note: image_index is intentionally NOT reset when the sprite changes, so an
## animation picks up partway through, exactly like the original.

const SpriteData := preload("res://scripts/core/sprite_data.gd")
const TICKS_PER_SECOND := 60.0

static var _textures := {}

var sprite_index := "": set = set_sprite_index
var image_index := 0.0
var image_speed := 1.0
var image_count := 1
var _frames_per_tick := 0.5


static func info(sprite_name: String) -> Dictionary:
	return SpriteData.SPRITES[sprite_name]


static func texture_for(sprite_name: String) -> Texture2D:
	var tex: Texture2D = _textures.get(sprite_name)
	if tex == null:
		tex = load("res://assets/sprites/%s.png" % sprite_name)
		_textures[sprite_name] = tex
	return tex


func _init() -> void:
	centered = false


func set_sprite_index(value: String) -> void:
	if value == sprite_index:
		return
	sprite_index = value
	if value == "":
		texture = null
		image_count = 1
		return
	var data := info(value)
	texture = texture_for(value)
	hframes = data.frames
	image_count = data.frames
	_frames_per_tick = data.fps / TICKS_PER_SECOND
	offset = -data.origin
	_sync_frame()


## Called once per tick, after the object's step logic.
func advance() -> void:
	if image_speed == 0.0 or image_count <= 0:
		return
	var next := image_index + image_speed * _frames_per_tick
	if next >= image_count:
		next = fmod(next, image_count)
	elif next < 0.0:
		next = fmod(next, image_count) + image_count
	image_index = next
	if image_count > 1:
		_sync_frame()


func _sync_frame() -> void:
	var f := posmod(int(floor(image_index)), image_count)
	if f != frame:
		frame = f

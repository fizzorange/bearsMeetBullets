class_name GMSprite
extends Sprite2D
## A Sprite2D that behaves like a GameMaker sprite: strip textures, an origin,
## and a fractional image_index advanced by image_speed at the sprite's fps.

const SpriteData := preload("res://scripts/sprite_data.gd")
const ROOM_SPEED := 60.0

static var _textures := {}

var sprite_index := "": set = set_sprite_index
var image_index := 0.0: set = set_image_index
var image_speed := 1.0
var image_count := 1
var _fps := 30.0


static func info(sprite_name: String) -> Dictionary:
	return SpriteData.SPRITES[sprite_name]


static func texture_for(sprite_name: String) -> Texture2D:
	if not _textures.has(sprite_name):
		_textures[sprite_name] = load("res://assets/sprites/%s.png" % sprite_name)
	return _textures[sprite_name]


func _init() -> void:
	centered = false


func set_sprite_index(value: String) -> void:
	if value == sprite_index:
		return
	sprite_index = value
	frame = 0
	if value == "":
		texture = null
		image_count = 1
		return
	var data := info(value)
	texture = texture_for(value)
	hframes = data.frames
	image_count = data.frames
	_fps = data.fps
	offset = -data.origin
	_refresh_frame()


func set_image_index(value: float) -> void:
	image_index = value
	_refresh_frame()


## Called once per step, after the object's step logic (like GameMaker does).
func advance() -> void:
	if image_speed == 0.0 or image_count <= 0:
		return
	var next := image_index + image_speed * _fps / ROOM_SPEED
	if next >= image_count:
		next = fmod(next, image_count)
	elif next < 0.0:
		next = fmod(next, image_count) + image_count
	image_index = next


func _refresh_frame() -> void:
	if texture == null:
		return
	frame = posmod(int(floor(image_index)), image_count)

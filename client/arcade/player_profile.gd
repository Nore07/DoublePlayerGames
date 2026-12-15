extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const ATLAS := preload("res://art/pixel/avatars.png")
const NAMES := {
	"tabby": "橘子猫", "bunny": "奶糖兔", "fox": "小红狐", "panda": "竹叶熊猫",
	"penguin": "蓝莓企鹅", "frog": "青柠蛙", "puppy": "布丁犬", "owl": "芋泥猫头鹰",
}
const REGIONS := [
	Rect2(0, 4, 444, 443), Rect2(444, 4, 443, 443), Rect2(887, 4, 444, 443), Rect2(1331, 4, 443, 443),
	Rect2(0, 444, 444, 443), Rect2(444, 444, 430, 443), Rect2(874, 444, 465, 443), Rect2(1339, 444, 435, 443),
]
static var portraits := {}

var avatar := "tabby"
var recent: Array[String] = []
var section := ""
var storage_path := ""


static func texture(id: String) -> Texture2D:
	if not id in NAMES:
		id = "tabby"
	if not portraits.has(id):
		var face := AtlasTexture.new()
		face.atlas = ATLAS
		face.region = REGIONS[NAMES.keys().find(id)]
		face.filter_clip = true
		portraits[id] = face
	return portraits[id]


static func seat_texture(state: Dictionary, seat: int) -> Texture2D:
	var faces: Array = state.get("avatars", [])
	if seat >= 0 and seat < faces.size() and faces[seat] in NAMES:
		return texture(faces[seat])
	return Catalog.piece(8 + seat)


func bind(storage_key: String) -> void:
	section = storage_key
	storage_path = "user://player-%s.cfg" % storage_key.left(24)
	recent.clear()
	var config := ConfigFile.new()
	config.load(storage_path)
	var saved: Variant = config.get_value(section, "avatar", "tabby")
	avatar = saved if saved in NAMES else "tabby"
	var history: Variant = config.get_value(section, "recent", [])
	if history is Array:
		for key in history:
			if key is String and key in Catalog.GAMES and key not in recent:
				recent.append(key)


func choose(id: String) -> Error:
	if id not in NAMES:
		return ERR_INVALID_PARAMETER
	var result := _store("avatar", id)
	if result != OK:
		return result
	avatar = id
	return OK


func remember(key: String) -> void:
	if section.is_empty() or key not in Catalog.GAMES or (not recent.is_empty() and recent[0] == key):
		return
	recent.erase(key)
	recent.push_front(key)
	_store("recent", recent)


func _store(key: String, value: Variant) -> Error:
	var config := ConfigFile.new()
	var result := config.load(storage_path)
	if result not in [OK, ERR_FILE_NOT_FOUND]:
		return result
	config.set_value(section, key, value)
	return config.save(storage_path)

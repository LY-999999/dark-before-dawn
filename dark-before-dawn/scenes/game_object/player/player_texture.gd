extends Sprite2D
class_name PlayerTexture

func set_player_skin(texture_path: String):
	texture = load_png(texture_path)

func load_png(file: String) -> Texture2D:
	# res:// 里的图片在导出后是 .ctex 资源，必须走 ResourceLoader，
	# 否则会出现 "Loaded resource as image file, this will not work on export"
	if file.begins_with("res://"):
		return ResourceLoader.load(file) as Texture2D
	if not FileAccess.file_exists(file):
		return null
	var img := Image.new()
	if img.load(file) != OK:
		print("Image load error")
		return null
	return ImageTexture.create_from_image(img)

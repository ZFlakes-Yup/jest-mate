extends Sprite2D

@export var sign_name: String = ""
@export var map_node: Node
@export var file_extension: String = ".png" # seria raro ocupar jpeg en todo caso xd

func _ready() -> void:
	if map_node == null:
		map_node = _find_map_node()

	if map_node != null and map_node.has_signal("input_device_changed"):
		if not map_node.input_device_changed.is_connected(_on_input_device_changed):
			map_node.input_device_changed.connect(_on_input_device_changed)

		if "current_input_device" in map_node:
			_on_input_device_changed(str(map_node.current_input_device))
		else:
			_on_input_device_changed("keyboard")
	else:
		_on_input_device_changed("keyboard")

func _find_map_node() -> Node:
	var current: Node = get_parent()
	while current != null:
		if current.has_signal("input_device_changed"):
			return current
		current = current.get_parent()
	return null

func _on_input_device_changed(device: String) -> void:
	var clean_name: String = sign_name.strip_edges()
	if clean_name.is_empty():
		return

# load gamepad or keyboard texture for signs yknow

	var suffix: String = "-gamepad" if device == "gamepad" else "-keyboard" 
	var ext: String = file_extension if file_extension.begins_with(".") else "." + file_extension
	var path: String = "res://sprites/tutorial-signs/%s%s%s" % [clean_name, suffix, ext]

	if not ResourceLoader.exists(path):
		push_warning("Tutorial sign texture not found: " + path)
		return

	var loaded_tex: Resource = ResourceLoader.load(path)
	if loaded_tex is Texture2D:
		texture = loaded_tex as Texture2D

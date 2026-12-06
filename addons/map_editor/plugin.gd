@tool
extends EditorPlugin

const Record = preload("res://addons/map_editor/record.gd")
var sprites: Dictionary = {}
var previews: Dictionary = {}
var root: Node
var records: Node2D
var manifest: Dictionary = {}
var manifest_path := ""
var toolbar: HBoxContainer
var helpers: CheckButton
var timer: Timer
var copy_dialog: EditorFileDialog
var object_list: ItemList
var object_nodes: Array[Node] = []

func _enter_tree() -> void:
	sprites = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gm/sprites.json"))
	toolbar = HBoxContainer.new()
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, toolbar)
	helpers = CheckButton.new()
	helpers.text = "Map helpers"
	helpers.button_pressed = true
	toolbar.add_child(helpers)
	for item in [["Save map JSON", _save_manifest], ["Duplicate object", _duplicate_record], ["Delete object", _delete_record], ["Copy map...", _copy_map]]:
		var button := Button.new()
		button.text = item[0]
		button.pressed.connect(item[1])
		toolbar.add_child(button)
	copy_dialog = EditorFileDialog.new()
	copy_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	copy_dialog.add_filter("*.tscn", "Map scene")
	copy_dialog.file_selected.connect(_copy_to)
	add_child(copy_dialog)
	object_list = ItemList.new()
	object_list.name = "Map Objects"
	object_list.custom_minimum_size = Vector2(220, 160)
	object_list.item_selected.connect(_select_record)
	add_control_to_dock(DOCK_SLOT_LEFT_BR, object_list)
	timer = Timer.new()
	timer.wait_time = 0.35
	timer.timeout.connect(_refresh)
	add_child(timer)
	timer.start()

func _exit_tree() -> void:
	_clear()
	remove_control_from_docks(object_list)
	object_list.queue_free()
	remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, toolbar)
	toolbar.queue_free()
	copy_dialog.queue_free()
	timer.queue_free()

func _clear() -> void:
	for preview in previews.values():
		if is_instance_valid(preview):
			preview.free()
	previews.clear()
	if is_instance_valid(records):
		records.free()
	records = null
	manifest = {}
	manifest_path = ""
	object_nodes.clear()
	if is_instance_valid(object_list):
		object_list.clear()

func _refresh() -> void:
	var edited := EditorInterface.get_edited_scene_root()
	if edited != root:
		_clear()
		root = edited
		if root != null and root.get("manifest_path") != null:
			manifest_path = root.get("manifest_path")
			manifest = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
			_load_records()
	if root == null:
		return
	for key in previews.keys():
		if not is_instance_valid(instance_from_id(key)):
			previews.erase(key)
	_visit(root)

func _load_records() -> void:
	records = Node2D.new()
	records.name = "MapEditorObjects"
	root.add_child(records)
	for section in ["instances", "assets", "backgrounds"]:
		for data in manifest.get(section, []):
			_add_record(data, section)
	for tile in manifest.get("tiles", []):
		var meta: Dictionary = sprites.get(tile[0], {})
		for frame in meta.get("frames", []).size():
			var data := {"name": "Tile_%s_%d" % [tile[0], frame], "sprite": tile[0], "position": [frame * meta.w, tile[2]], "depth": tile[1], "frame": frame}
			_add_record(data, "tiles")

func _add_record(data: Dictionary, section: String) -> Node2D:
	var node = Record.new()
	node.name = str(data.get("name", "Object"))
	node.source = data.duplicate(true)
	node.section = section
	node.sprite_name = data.get("sprite", "")
	node.gm_name = data.get("object", "")
	node.image_index = data.get("image_index", data.get("frame", 0))
	node.position = Vector2(data.position[0], data.position[1])
	var scales: Array = data.get("scale", [1, 1])
	node.image_xscale = scales[0]
	node.image_yscale = scales[1]
	node.sprite_rotation = -data.get("rotation", 0)
	node.depth = data.get("depth", 0)
	node.gm_visible = data.get("visible", true) and data.get("layer_visible", true)
	node.properties = data.get("properties", {}).duplicate(true)
	records.add_child(node)
	if section != "tiles":
		object_nodes.append(node)
		object_list.add_item("%s: %s" % [section, node.name])
	return node

func _select_record(index: int) -> void:
	var node := object_nodes[index]
	if is_instance_valid(node):
		EditorInterface.get_selection().clear()
		EditorInterface.get_selection().add_node(node)
		EditorInterface.edit_node(node)

func _save_external_data() -> void:
	if is_instance_valid(records):
		_save_manifest()

func _visit(node: Node) -> void:
	if node is Node2D and node.get("sprite_name") != null:
		_preview(node)
	for child in node.get_children():
		if not child.has_meta("map_editor_preview"):
			_visit(child)

func _preview(node: Node2D) -> void:
	var meta: Dictionary = sprites.get(str(node.get("sprite_name")), {})
	if meta.is_empty() or meta.get("frames", []).is_empty():
		return
	var id := node.get_instance_id()
	var preview: Sprite2D = previews.get(id)
	if not is_instance_valid(preview):
		preview = Sprite2D.new()
		preview.set_meta("map_editor_preview", true)
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.centered = false
		node.add_child(preview, false, Node.INTERNAL_MODE_BACK)
		previews[id] = preview
	var frame: String = meta.frames[posmod(int(node.get("image_index")), meta.frames.size())]
	var sprite: String = node.get("sprite_name")
	var path := "res://assets/sprites/" + (frame if frame.contains("/") else sprite + "/" + frame)
	if preview.get_meta("texture_path", "") != path:
		preview.texture = load(path)
		preview.set_meta("texture_path", path)
	preview.offset = -Vector2(meta.xorigin, meta.yorigin)
	preview.scale = Vector2(node.get("image_xscale"), node.get("image_yscale"))
	preview.rotation = deg_to_rad(float(node.get("sprite_rotation")))
	preview.z_as_relative = false
	preview.z_index = clampi(-int(node.get("depth")), -4096, 4096)
	var helper: bool = node.get("gm_visible") == false or str(node.get("gm_name")).begins_with("obj_solid")
	preview.visible = not helper or helpers.button_pressed
	preview.modulate = Color(0.3, 1, 0.6, 0.3) if helper else Color.WHITE
	if node.get("chunk_x") != null:
		preview.region_enabled = true
		preview.offset = Vector2.ZERO
		preview.region_rect = Rect2(node.get("chunk_x"), node.get("chunk_y"), minf(1024, meta.w - node.get("chunk_x")), minf(1024, meta.h - node.get("chunk_y")))

func _save_manifest() -> void:
	if not is_instance_valid(records):
		EditorInterface.save_scene()
		return
	for section in ["instances", "assets", "backgrounds"]:
		manifest[section] = []
	for node in records.get_children():
		if node.section == "tiles":
			continue
		var data: Dictionary = node.source.duplicate(true)
		data.name = str(node.name)
		data.sprite = node.sprite_name
		data.position = [node.position.x, node.position.y]
		data.depth = node.depth
		if node.section != "backgrounds":
			data.scale = [node.image_xscale, node.image_yscale]
			data.rotation = -node.sprite_rotation
			data["image_index" if node.section == "instances" else "frame"] = node.image_index
			if node.section == "instances":
				data.visible = node.gm_visible
			else:
				data.layer_visible = node.gm_visible
		else:
			data.visible = node.gm_visible
		if node.section == "instances":
			data.object = node.gm_name
			data.properties = node.properties
		manifest[node.section].append(data)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(manifest_path), ProjectSettings.globalize_path(manifest_path) + ".bak")
	FileAccess.open(manifest_path, FileAccess.WRITE).store_string(JSON.stringify(manifest, "  ") + "\n")
	EditorInterface.get_resource_filesystem().scan()
	print("Saved map: ", manifest_path)

func _duplicate_record() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node.get_script() == Record and node.section != "tiles":
			var copy = _add_record(node.source, node.section)
			for property in ["sprite_name", "image_index", "image_xscale", "image_yscale", "sprite_rotation", "depth", "gm_visible", "gm_name", "properties"]:
				copy.set(property, node.get(property))
			copy.position = node.position + Vector2(32, 0)
			EditorInterface.get_selection().clear()
			EditorInterface.get_selection().add_node(copy)
			return

func _delete_record() -> void:
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node.get_script() == Record and node.section != "tiles":
			var index := object_nodes.find(node)
			EditorInterface.get_selection().remove_node(node)
			if index >= 0:
				object_nodes.remove_at(index)
				object_list.remove_item(index)
			node.queue_free()

func _copy_map() -> void:
	if root != null:
		copy_dialog.current_path = "res://scenes/map_custom.tscn"
		copy_dialog.popup_centered_ratio()

func _copy_to(path: String) -> void:
	if root == null or path == root.scene_file_path:
		return
	_save_manifest()
	EditorInterface.save_scene()
	var text := FileAccess.get_file_as_string(root.scene_file_path)
	if not manifest_path.is_empty():
		var target := path.get_basename() + ".json"
		FileAccess.open(target, FileAccess.WRITE).store_string(JSON.stringify(manifest, "  ") + "\n")
		text = text.replace(manifest_path, target)
	FileAccess.open(path, FileAccess.WRITE).store_string(text)
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.open_scene_from_path.call_deferred(path)

extends PanelContainer
class_name InventorySlotV2
## InventorySlot - Реалистичные 3D-рендеры моделей предметов + поддержка PNG-иконок из res://assets/icons/

signal item_dropped_outside(item_data: Dictionary, count: int)
signal slot_clicked(slot_index: int)

@onready var item_label: Label = $ItemLabel
@onready var count_label: Label = $CountLabel

var slot_index: int = 0
var slot_data: Dictionary = {}
var is_dragging: bool = false
var drag_was_handled: bool = false
var icon_rect: TextureRect = null
var sub_name_lbl: Label = null

static var _icon_cache: Dictionary = {}
static var _render_queue: Array[Dictionary] = []
static var _is_rendering: bool = false

const ItemDefs = preload("res://modules/world_player_v2/features/data_inventory/item_definitions.gd")

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(48, 48)
	_setup_icon_nodes()
	_update_display()

func _setup_icon_nodes() -> void:
	icon_rect = TextureRect.new()
	icon_rect.name = "ItemIcon"
	icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_rect.offset_left = 5
	icon_rect.offset_top = 5
	icon_rect.offset_right = -5
	icon_rect.offset_bottom = -5
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon_rect)

	sub_name_lbl = Label.new()
	sub_name_lbl.name = "SubNameLabel"
	sub_name_lbl.visible = false
	sub_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub_name_lbl)

	if count_label:
		move_child(count_label, get_child_count() - 1)

func set_slot_data(data: Dictionary, index: int) -> void:
	slot_data = data
	slot_index = index
	_update_display()

func get_slot_data() -> Dictionary:
	return slot_data

func is_empty() -> bool:
	return slot_data.get("item", {}).get("id", "empty") == "empty"

func _update_display() -> void:
	var item = slot_data.get("item", {})
	var count = slot_data.get("count", 0)
	var item_id: String = str(item.get("id", "empty"))

	if item_id == "empty" or count <= 0:
		if item_label: item_label.text = ""
		if count_label: count_label.text = ""
		if icon_rect: icon_rect.visible = false
		if sub_name_lbl: sub_name_lbl.visible = false
		tooltip_text = ""
		modulate = Color(0.55, 0.55, 0.55, 0.55)
	else:
		var item_name: String = str(item.get("name", "Предмет"))
		tooltip_text = item_name
		if item_label:
			item_label.text = ""
			item_label.visible = false
		if count_label:
			count_label.text = str(count) if count > 1 else ""
		if sub_name_lbl:
			sub_name_lbl.visible = false
		if icon_rect:
			icon_rect.offset_bottom = -5
			_apply_realistic_icon(item)
		modulate = Color.WHITE

func _resolve_png_path(item: Dictionary) -> String:
	var custom_icon: String = str(item.get("icon", ""))
	if custom_icon != "" and ResourceLoader.exists(custom_icon):
		return custom_icon
	var item_id: String = str(item.get("id", ""))
	var png_candidate := "res://assets/icons/%s.png" % item_id
	if ResourceLoader.exists(png_candidate):
		return png_candidate
	return ""

func _apply_realistic_icon(item: Dictionary) -> void:
	var item_id: String = str(item.get("id", "empty"))
	if _icon_cache.has(item_id):
		icon_rect.texture = _icon_cache[item_id]
		icon_rect.visible = true
		return

	var png_path := _resolve_png_path(item)
	if png_path != "":
		var tex = load(png_path)
		if tex:
			_icon_cache[item_id] = tex
			icon_rect.texture = tex
			icon_rect.visible = true
			return

	icon_rect.visible = false
	_render_queue.append({"slot": self, "item": item.duplicate(true)})
	_process_render_queue()

func _process_render_queue() -> void:
	if _is_rendering or _render_queue.is_empty():
		return
	_is_rendering = true

	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(vp)

	var w_env := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.94)
	env.ambient_light_energy = 1.3
	w_env.environment = env
	vp.add_child(w_env)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 35, 0)
	light.light_energy = 1.6
	vp.add_child(light)

	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)

	var pivot := Node3D.new()
	vp.add_child(pivot)

	while not _render_queue.is_empty():
		var job: Dictionary = _render_queue.pop_front()
		var item: Dictionary = job["item"]
		var item_id: String = str(item.get("id", "empty"))

		if not _icon_cache.has(item_id):
			for c in pivot.get_children():
				c.queue_free()
			await get_tree().process_frame

			var model_node := _build_3d_model_for_item(item)
			pivot.add_child(model_node)
			await get_tree().process_frame

			var aabb := _compute_merged_aabb(model_node)
			var center := aabb.get_center()
			var max_dim := maxf(maxf(aabb.size.x, aabb.size.y), maxf(aabb.size.z, 0.1))
			model_node.position = -center
			pivot.rotation_degrees = Vector3(18, -38, 12)
			cam.position = Vector3(0, 0, max_dim * 2.25)
			cam.look_at(Vector3.ZERO, Vector3.UP)

			await get_tree().process_frame
			await get_tree().process_frame
			var img := vp.get_texture().get_image()
			if img:
				_icon_cache[item_id] = ImageTexture.create_from_image(img)

		var target_slot = job["slot"]
		if is_instance_valid(target_slot) and _icon_cache.has(item_id):
			if str(target_slot.slot_data.get("item", {}).get("id", "")) == item_id:
				target_slot.icon_rect.texture = _icon_cache[item_id]
				target_slot.icon_rect.visible = true

	vp.queue_free()
	_is_rendering = false

func _build_3d_model_for_item(item: Dictionary) -> Node3D:
	var id_low: String = (str(item.get("id", "")) + " " + str(item.get("name", ""))).to_lower()
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.45
	mat.metallic = 0.25

	if "axe" in id_low or "топор" in id_low:
		var root := Node3D.new()
		var handle := MeshInstance3D.new()
		var h_mesh := BoxMesh.new()
		h_mesh.size = Vector3(0.06, 0.72, 0.08)
		handle.mesh = h_mesh
		var w_mat := StandardMaterial3D.new()
		w_mat.albedo_color = Color(0.55, 0.34, 0.16)
		handle.material_override = w_mat
		root.add_child(handle)

		var blade := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(0.28, 0.18, 0.04)
		blade.mesh = b_mesh
		blade.position = Vector3(0.11, 0.24, 0)
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = Color(0.75, 0.78, 0.84)
		s_mat.metallic = 0.8
		blade.material_override = s_mat
		root.add_child(blade)
		return root

	if "shovel" in id_low or "лопат" in id_low:
		var root := Node3D.new()
		var handle := MeshInstance3D.new()
		var h_mesh := CylinderMesh.new()
		h_mesh.top_radius = 0.025; h_mesh.bottom_radius = 0.025; h_mesh.height = 0.72
		handle.mesh = h_mesh
		var w_mat := StandardMaterial3D.new()
		w_mat.albedo_color = Color(0.55, 0.34, 0.16)
		handle.material_override = w_mat
		root.add_child(handle)

		var scoop := MeshInstance3D.new()
		var s_mesh := BoxMesh.new()
		s_mesh.size = Vector3(0.22, 0.26, 0.03)
		scoop.mesh = s_mesh
		scoop.position = Vector3(0, -0.34, 0)
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = Color(0.68, 0.72, 0.78)
		s_mat.metallic = 0.8
		scoop.material_override = s_mat
		root.add_child(scoop)
		return root

	if "pickaxe" in id_low or "кирка" in id_low:
		var root := Node3D.new()
		var handle := MeshInstance3D.new()
		var h_mesh := BoxMesh.new()
		h_mesh.size = Vector3(0.06, 0.72, 0.06)
		handle.mesh = h_mesh
		var w_mat := StandardMaterial3D.new()
		w_mat.albedo_color = Color(0.55, 0.34, 0.16)
		handle.material_override = w_mat
		root.add_child(handle)

		var head := MeshInstance3D.new()
		var hd_mesh := BoxMesh.new()
		hd_mesh.size = Vector3(0.52, 0.07, 0.07)
		head.mesh = hd_mesh
		head.position = Vector3(0, 0.28, 0)
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = Color(0.75, 0.78, 0.84)
		s_mat.metallic = 0.8
		head.material_override = s_mat
		root.add_child(head)
		return root

	var mi := MeshInstance3D.new()
	if "bucket" in id_low or "ведро" in id_low:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24; cyl.bottom_radius = 0.19; cyl.height = 0.42
		mi.mesh = cyl
		mat.albedo_color = Color(0.55, 0.62, 0.72)
		mat.metallic = 0.75
	elif "ramp" in id_low or "рамп" in id_low:
		var prism := PrismMesh.new()
		prism.left_to_right = 0.0; prism.size = Vector3(0.5, 0.4, 0.5)
		mi.mesh = prism
		mat.albedo_color = Color(0.62, 0.42, 0.22)
	elif "door" in id_low or "двер" in id_low:
		var box := BoxMesh.new()
		box.size = Vector3(0.36, 0.68, 0.07)
		mi.mesh = box
		mat.albedo_color = Color(0.56, 0.35, 0.17)
	elif "block" in id_low or "cube" in id_low or "куб" in id_low or "wood" in id_low:
		var box := BoxMesh.new()
		box.size = Vector3(0.45, 0.45, 0.45)
		mi.mesh = box
		mat.albedo_color = Color(0.66, 0.44, 0.22)
	elif "stone" in id_low or "камен" in id_low or "rock" in id_low or "ore" in id_low:
		var sph := SphereMesh.new()
		sph.radius = 0.24; sph.height = 0.42; sph.radial_segments = 12; sph.rings = 6
		mi.mesh = sph
		mat.albedo_color = Color(0.52, 0.54, 0.58)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.44, 0.34, 0.34)
		mi.mesh = box
		mat.albedo_color = Color(0.28, 0.55, 0.72)

	mi.material_override = mat
	return mi

func _compute_merged_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any := false
	for mi in node.find_children("*", "VisualInstance3D", true, false):
		var aabb: AABB = mi.get_aabb()
		aabb.position += mi.position
		if not has_any:
			result = aabb
			has_any = true
		else:
			result = result.merge(aabb)
	if node is VisualInstance3D and not has_any:
		result = node.get_aabb()
		has_any = true
	return result if has_any else AABB(Vector3(-0.25, -0.25, -0.25), Vector3(0.5, 0.5, 0.5))

func _get_drag_data(_at_position: Vector2) -> Variant:
	if is_empty(): return null
	is_dragging = true
	drag_was_handled = false
	var preview = Label.new()
	preview.text = str(slot_data.get("item", {}).get("name", "Item"))
	preview.add_theme_color_override("font_color", Color.WHITE)
	set_drag_preview(preview)
	return {
		"source_slot": slot_index,
		"item": slot_data.get("item", {}).duplicate(),
		"count": slot_data.get("count", 0)
	}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("item")

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not data is Dictionary: return
	_mark_drag_handled(data.get("source_slot", -1))
	var node = get_parent()
	while node:
		if node.has_method("handle_slot_drop"):
			node.handle_slot_drop(data.get("source_slot", -1), slot_index)
			return
		node = node.get_parent()

func _mark_drag_handled(source_slot_index: int) -> void:
	var all_slots = get_tree().root.find_children("*", "InventorySlotV2", true, false)
	for s in all_slots:
		if s.slot_index == source_slot_index and s.is_dragging:
			s.drag_was_handled = true
			break

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		slot_clicked.emit(slot_index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		if is_dragging:
			is_dragging = false
			if not drag_was_handled and not is_empty():
				item_dropped_outside.emit(slot_data.get("item", {}), slot_data.get("count", 0))
			drag_was_handled = false

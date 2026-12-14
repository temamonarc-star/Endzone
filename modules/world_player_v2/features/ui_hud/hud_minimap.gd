extends Control
class_name HUDMinimap
## HUD Minimap — плавная 3D-камера сверху в левом нижнем углу с выбором формы (квадрат / скруглённая / круг) и размера

const FULLMAP_SIZE: int = 600

var map_size: int = 220
var map_shape: String = "square" # "square", "rounded", "circle"

var _border: Panel
var _clip_panel: Panel
var _viewport_container: SubViewportContainer
var _sub_viewport: SubViewport
var _top_camera: Camera3D
var _player_arrow: Polygon2D
var _coord_label: Label
var _player: Node3D = null

var _fullmap_panel: Panel = null
var _fullmap_tex: TextureRect = null
var _fullmap_arrow: Polygon2D = null
var _fullmap_coord: Label = null
var _fullmap_hint: Label = null
var _fullmap_open: bool = false
var _camera_height: float = 110.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true

	_border = Panel.new()
	_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_border)

	_clip_panel = Panel.new()
	_clip_panel.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_clip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_border.add_child(_clip_panel)

	_viewport_container = SubViewportContainer.new()
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip_panel.add_child(_viewport_container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.size = Vector2i(260, 260)
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_sub_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport_container.add_child(_sub_viewport)

	_top_camera = Camera3D.new()
	_top_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_top_camera.size = 150.0
	_top_camera.far = 500.0
	_top_camera.rotation_degrees = Vector3(-90, 0, 0)
	_sub_viewport.add_child(_top_camera)
	_player_arrow = Polygon2D.new()
	_player_arrow.polygon = PackedVector2Array([
		Vector2(0, -8),
		Vector2(-5, 5),
		Vector2(0, 2),
		Vector2(5, 5)
	])
	_player_arrow.color = Color(1.0, 0.25, 0.15, 1.0)
	_border.add_child(_player_arrow)

	_coord_label = Label.new()
	_coord_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coord_label.add_theme_font_size_override("font_size", 11)
	_coord_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.95))
	_coord_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_coord_label.add_theme_constant_override("outline_size", 3)
	_coord_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_border.add_child(_coord_label)

	_apply_map_layout()
	_create_fullmap_overlay()
	call_deferred("_bind_world_3d")

func set_map_shape(shape_id: String) -> void:
	map_shape = shape_id
	_apply_map_layout()

func set_map_size(new_size: int) -> void:
	map_size = new_size
	_apply_map_layout()

func _apply_map_layout() -> void:
	var radius := 6
	if map_shape == "rounded":
		radius = 28
	elif map_shape == "circle":
		radius = int((map_size + 4) / 2)

	var b_style = StyleBoxFlat.new()
	b_style.bg_color = Color(0.05, 0.06, 0.08, 0.88)
	b_style.border_color = Color(0.28, 0.82, 1.0, 0.85)
	b_style.set_border_width_all(2)
	b_style.set_corner_radius_all(radius)
	_border.add_theme_stylebox_override("panel", b_style)

	var c_radius := maxi(radius - 2, 0)
	var c_style = StyleBoxFlat.new()
	c_style.bg_color = Color.WHITE
	c_style.set_corner_radius_all(c_radius)
	_clip_panel.add_theme_stylebox_override("panel", c_style)

	var total := map_size + 4
	_border.custom_minimum_size = Vector2(total, total)
	_border.size = Vector2(total, total)
	_clip_panel.position = Vector2(2, 2)
	_clip_panel.size = Vector2(map_size, map_size)
	_viewport_container.position = Vector2.ZERO
	_viewport_container.size = Vector2(map_size, map_size)
	_player_arrow.position = Vector2(total * 0.5, total * 0.5)
	_coord_label.position = Vector2(0, total + 4)
	_coord_label.size = Vector2(total, 18)

	# Привязываем к левому нижнему углу экрана
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 22
	offset_right = 22 + total
	offset_bottom = -28
	offset_top = -28 - total
func _bind_world_3d() -> void:
	if get_viewport() and get_viewport().world_3d:
		_sub_viewport.world_3d = get_viewport().world_3d
	_player = get_tree().get_first_node_in_group("player") as Node3D

func _create_fullmap_overlay() -> void:
	_fullmap_panel = Panel.new()
	_fullmap_panel.name = "FullMapOverlay"
	_fullmap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fullmap_panel.visible = false

	var bg_style = StyleBoxFlat.new()
	bg_style.bg_color = Color(0.04, 0.05, 0.07, 0.92)
	bg_style.border_color = Color(0.28, 0.82, 1.0, 0.8)
	bg_style.set_border_width_all(2)
	bg_style.set_corner_radius_all(8)
	_fullmap_panel.add_theme_stylebox_override("panel", bg_style)
	add_child(_fullmap_panel)

	_fullmap_tex = TextureRect.new()
	_fullmap_tex.position = Vector2(4, 4)
	_fullmap_tex.size = Vector2(FULLMAP_SIZE, FULLMAP_SIZE)
	_fullmap_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_fullmap_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fullmap_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fullmap_panel.add_child(_fullmap_tex)

	_fullmap_arrow = Polygon2D.new()
	_fullmap_arrow.polygon = PackedVector2Array([
		Vector2(0, -10),
		Vector2(-7, 7),
		Vector2(0, 3),
		Vector2(7, 7)
	])
	_fullmap_arrow.color = Color(1.0, 0.25, 0.15, 1.0)
	_fullmap_arrow.position = Vector2(FULLMAP_SIZE / 2 + 4, FULLMAP_SIZE / 2 + 4)
	_fullmap_panel.add_child(_fullmap_arrow)

	_fullmap_coord = Label.new()
	_fullmap_coord.position = Vector2(4, FULLMAP_SIZE + 8)
	_fullmap_coord.size = Vector2(FULLMAP_SIZE, 20)
	_fullmap_coord.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fullmap_coord.add_theme_font_size_override("font_size", 13)
	_fullmap_coord.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1))
	_fullmap_coord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fullmap_panel.add_child(_fullmap_coord)

	_fullmap_hint = Label.new()
	_fullmap_hint.position = Vector2(4, FULLMAP_SIZE + 28)
	_fullmap_hint.size = Vector2(FULLMAP_SIZE, 20)
	_fullmap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fullmap_hint.text = "Колёсико — масштаб • M или Esc — закрыть"
	_fullmap_hint.add_theme_font_size_override("font_size", 11)
	_fullmap_hint.add_theme_color_override("font_color", Color(0.65, 0.68, 0.74, 0.9))
	_fullmap_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fullmap_panel.add_child(_fullmap_hint)

func _show_fullmap() -> void:
	_fullmap_open = true
	_top_camera.size = 360.0
	var vp_size = get_viewport().get_visible_rect().size
	var panel_w = FULLMAP_SIZE + 8
	var panel_h = FULLMAP_SIZE + 56
	_fullmap_panel.position = Vector2((vp_size.x - panel_w) / 2 - offset_left, (vp_size.y - panel_h) / 2 - (vp_size.y + offset_top))
	_fullmap_panel.size = Vector2(panel_w, panel_h)
	_fullmap_tex.texture = _sub_viewport.get_texture()
	_fullmap_panel.visible = true
	_border.visible = false

func _hide_fullmap() -> void:
	_fullmap_open = false
	_top_camera.size = 150.0
	_fullmap_panel.visible = false
	_border.visible = true

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			if _fullmap_open:
				_hide_fullmap()
			else:
				_show_fullmap()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and _fullmap_open:
			_hide_fullmap()
			get_viewport().set_input_as_handled()
	if _fullmap_open and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_top_camera.size = clampf(_top_camera.size - 40.0, 120.0, 800.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_top_camera.size = clampf(_top_camera.size + 40.0, 120.0, 800.0)
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not _player or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not _player:
		return

	if _sub_viewport.world_3d != get_viewport().world_3d:
		_sub_viewport.world_3d = get_viewport().world_3d

	var ppos: Vector3 = _player.global_position
	_top_camera.global_position = Vector3(ppos.x, ppos.y + _camera_height, ppos.z)

	var forward: Vector3 = -_player.global_transform.basis.z
	var angle: float = atan2(forward.x, -forward.z)
	_player_arrow.rotation = angle
	_coord_label.text = "%d, %d" % [int(ppos.x), int(ppos.z)]

	if _fullmap_open:
		_fullmap_arrow.rotation = angle
		_fullmap_coord.text = "%d, %d" % [int(ppos.x), int(ppos.z)]

extends CanvasLayer
class_name EndzonePauseMenu
## Меню паузы ENDZONE RP в стиле Radmir RP + Полноэкранные настройки

const ACCENT_ORANGE := Color(1.0, 0.56, 0.04)
const ACCENT_HOVER := Color(1.0, 0.66, 0.18)
const CARD_BG := Color(0.09, 0.10, 0.13, 0.88)

var root_ctrl: Control
var settings_drawer: PanelContainer
var nav_buttons: Dictionary = {}
var tabs: Dictionary = {}
var prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

var afk_seconds: float = 0.0
var afk_time_label: Label = null

var listening_action: String = ""
var listening_button: Button = null
var keybind_buttons: Dictionary = {}

const REBIND_ACTIONS := [
	{"action": "move_forward", "fallbacks": ["ui_up"], "title": "Движение вперёд", "default": KEY_W},
	{"action": "move_backward", "fallbacks": ["ui_down"], "title": "Движение назад", "default": KEY_S},
	{"action": "move_left", "fallbacks": ["ui_left"], "title": "Движение влево", "default": KEY_A},
	{"action": "move_right", "fallbacks": ["ui_right"], "title": "Движение вправо", "default": KEY_D},
	{"action": "jump", "fallbacks": [], "title": "Прыжок", "default": KEY_SPACE},
	{"action": "sprint", "fallbacks": [], "title": "Бег / ускорение", "default": KEY_SHIFT},
	{"action": "crouch", "fallbacks": [], "title": "Присесть", "default": KEY_CTRL},
	{"action": "inventory", "fallbacks": [], "title": "Открыть инвентарь", "default": KEY_TAB},
	{"action": "interact", "fallbacks": [], "title": "Взаимодействие (лут / авто)", "default": KEY_E},
	{"action": "reload", "fallbacks": [], "title": "Перезарядка оружия", "default": KEY_R}
]

const RESOLUTIONS := [
	{"label": "800 × 600 (4:3)", "size": Vector2i(800, 600)},
	{"label": "1024 × 768 (4:3)", "size": Vector2i(1024, 768)},
	{"label": "1280 × 720 (HD)", "size": Vector2i(1280, 720)},
	{"label": "1280 × 800 (16:10)", "size": Vector2i(1280, 800)},
	{"label": "1280 × 1024 (5:4)", "size": Vector2i(1280, 1024)},
	{"label": "1366 × 768 (WXGA)", "size": Vector2i(1366, 768)},
	{"label": "1440 × 900 (16:10)", "size": Vector2i(1440, 900)},
	{"label": "1600 × 900 (HD+)", "size": Vector2i(1600, 900)},
	{"label": "1680 × 1050 (16:10)", "size": Vector2i(1680, 1050)},
	{"label": "1920 × 1080 (Full HD)", "size": Vector2i(1920, 1080)},
	{"label": "2560 × 1080 (21:9)", "size": Vector2i(2560, 1080)},
	{"label": "2560 × 1440 (2K QHD)", "size": Vector2i(2560, 1440)},
	{"label": "3440 × 1440 (UWQHD)", "size": Vector2i(3440, 1440)},
	{"label": "3840 × 2160 (4K UHD)", "size": Vector2i(3840, 2160)}
]

const FPS_LIMITS := [
	{"label": "Без ограничений", "fps": 0},
	{"label": "30 FPS", "fps": 30},
	{"label": "60 FPS", "fps": 60},
	{"label": "75 FPS", "fps": 75},
	{"label": "120 FPS", "fps": 120},
	{"label": "144 FPS", "fps": 144},
	{"label": "165 FPS", "fps": 165},
	{"label": "240 FPS", "fps": 240}
]

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_default_actions()
	_build_ui()
	root_ctrl.visible = false
	call_deferred("_hide_legacy_debug_ui")

func _process(delta: float) -> void:
	if root_ctrl and root_ctrl.visible:
		afk_seconds += delta
		if afk_time_label:
			var total := int(afk_seconds)
			afk_time_label.text = "%02d:%02d" % [total / 60, total % 60]
func _ensure_default_actions() -> void:
	for item in REBIND_ACTIONS:
		var act = _resolve_action_name(item)
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var ev = InputEventKey.new()
			ev.physical_keycode = item["default"]
			InputMap.action_add_event(act, ev)

func _resolve_action_name(item: Dictionary) -> String:
	if InputMap.has_action(item["action"]):
		return item["action"]
	for fb in item["fallbacks"]:
		if InputMap.has_action(fb):
			return fb
	return item["action"]

func _input(event: InputEvent) -> void:
	if listening_action != "" and root_ctrl.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode != KEY_ESCAPE:
				_apply_new_bind(listening_action, event)
			_stop_listening()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			_apply_new_bind(listening_action, event)
			_stop_listening()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if listening_action != "":
		return
	if event.is_action_pressed("ui_cancel"):
		if root_ctrl.visible:
			if settings_drawer.visible:
				settings_drawer.visible = false
			else:
				_resume_game()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()

func _hide_legacy_debug_ui() -> void:
	if has_node("/root/PlayerSignals"):
		var sig = get_node("/root/PlayerSignals")
		if sig.has_signal("game_menu_toggled"):
			sig.game_menu_toggled.emit(false)
	for gm in get_tree().root.find_children("GameMenu", "Control", true, false):
		gm.visible = false
		gm.process_mode = Node.PROCESS_MODE_DISABLED
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if node != self and node.layer >= 50:
			for c in node.get_children():
				if c is Control and ("Debug" in node.name or "Pause" in node.name):
					c.visible = false
	var dbg = get_node_or_null("/root/DebugManager")
	if dbg:
		for child in dbg.get_children():
			if child is CanvasItem or child is CanvasLayer:
				child.visible = false
func _open_pause() -> void:
	prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hide_legacy_debug_ui()
	afk_seconds = 0.0
	if afk_time_label:
		afk_time_label.text = "00:00"
	settings_drawer.visible = false
	root_ctrl.visible = true

func _resume_game() -> void:
	_stop_listening()
	settings_drawer.visible = false
	root_ctrl.visible = false
	Input.mouse_mode = prev_mouse_mode

func _make_radmir_menu_btn(icon_char: String, title_text: String, accent_col: Color = Color.WHITE) -> Button:
	var btn = Button.new()
	btn.text = "  %s    %s" % [icon_char, title_text]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, 50)
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", accent_col)
	btn.add_theme_color_override("font_hover_color", ACCENT_ORANGE)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.06)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	btn.add_theme_stylebox_override("normal", sb)
	var hov = sb.duplicate()
	hov.bg_color = Color(1.0, 0.56, 0.04, 0.16)
	hov.border_color = ACCENT_ORANGE
	hov.border_width_left = 3
	btn.add_theme_stylebox_override("hover", hov)
	return btn

func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.anchor_left = 0.0
	root_ctrl.anchor_top = 0.0
	root_ctrl.anchor_right = 1.0
	root_ctrl.anchor_bottom = 1.0
	root_ctrl.offset_left = 0
	root_ctrl.offset_top = 0
	root_ctrl.offset_right = 0
	root_ctrl.offset_bottom = 0
	add_child(root_ctrl)

	var grad_tex = GradientTexture2D.new()
	var grad = Gradient.new()
	grad.set_color(0, Color(0.02, 0.02, 0.03, 0.92))
	grad.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.5)
	grad_tex.fill_to = Vector2(0.45, 0.5)

	var left_shadow = TextureRect.new()
	left_shadow.texture = grad_tex
	left_shadow.anchor_right = 1.0
	left_shadow.anchor_bottom = 1.0
	left_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(left_shadow)

	var left_margin = MarginContainer.new()
	left_margin.anchor_bottom = 1.0
	left_margin.custom_minimum_size = Vector2(310, 0)
	left_margin.add_theme_constant_override("margin_left", 36)
	left_margin.add_theme_constant_override("margin_top", 44)
	left_margin.add_theme_constant_override("margin_bottom", 44)
	root_ctrl.add_child(left_margin)

	var sidebar = VBoxContainer.new()
	sidebar.add_theme_constant_override("separation", 12)
	left_margin.add_child(sidebar)
	var logo = Label.new()
	logo.text = "ENDZONE"
	logo.add_theme_font_size_override("font_size", 32)
	logo.add_theme_color_override("font_color", Color(0.28, 0.82, 1.0))
	logo.add_theme_color_override("font_outline_color", Color(0.98, 0.78, 0.12))
	logo.add_theme_constant_override("outline_size", 4)
	sidebar.add_child(logo)

	var sub = Label.new()
	sub.text = "ROLEPLAY  •  ПАУЗА"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	sidebar.add_child(sub)

	var sep = Control.new()
	sep.custom_minimum_size = Vector2(0, 18)
	sidebar.add_child(sep)

	var btn_resume = _make_radmir_menu_btn("▶", "Продолжить игру", Color.WHITE)
	btn_resume.pressed.connect(_resume_game)
	sidebar.add_child(btn_resume)

	var btn_settings = _make_radmir_menu_btn("⚙", "Настройки", Color.WHITE)
	btn_settings.pressed.connect(func():
		settings_drawer.visible = true
		_switch_tab("graphics")
	)
	sidebar.add_child(btn_settings)

	var btn_quit = _make_radmir_menu_btn("⏻", "Выйти из игры", Color(0.96, 0.42, 0.42))
	btn_quit.pressed.connect(func(): get_tree().quit())
	sidebar.add_child(btn_quit)

	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)

	var afk_card = PanelContainer.new()
	var afk_sb = StyleBoxFlat.new()
	afk_sb.bg_color = Color(0.06, 0.07, 0.09, 0.82)
	afk_sb.border_color = Color(1.0, 0.56, 0.04, 0.45)
	afk_sb.border_width_left = 3
	afk_sb.set_corner_radius_all(8)
	afk_sb.content_margin_left = 14
	afk_sb.content_margin_right = 14
	afk_sb.content_margin_top = 10
	afk_sb.content_margin_bottom = 10
	afk_card.add_theme_stylebox_override("panel", afk_sb)
	sidebar.add_child(afk_card)

	var afk_vbox = VBoxContainer.new()
	afk_vbox.add_theme_constant_override("separation", 2)
	afk_card.add_child(afk_vbox)

	var afk_title = Label.new()
	afk_title.text = "⏳  ВРЕМЯ В АФК"
	afk_title.add_theme_font_size_override("font_size", 11)
	afk_title.add_theme_color_override("font_color", Color(0.65, 0.68, 0.74))
	afk_vbox.add_child(afk_title)

	afk_time_label = Label.new()
	afk_time_label.text = "00:00"
	afk_time_label.add_theme_font_size_override("font_size", 22)
	afk_time_label.add_theme_color_override("font_color", ACCENT_ORANGE)
	afk_vbox.add_child(afk_time_label)

	_build_settings_drawer()
func _build_settings_drawer() -> void:
	settings_drawer = PanelContainer.new()
	settings_drawer.anchor_left = 0.0
	settings_drawer.anchor_top = 0.0
	settings_drawer.anchor_right = 1.0
	settings_drawer.anchor_bottom = 1.0
	settings_drawer.offset_left = 0
	settings_drawer.offset_top = 0
	settings_drawer.offset_right = 0
	settings_drawer.offset_bottom = 0
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.07, 0.96)
	sb.content_margin_left = 48
	sb.content_margin_right = 48
	sb.content_margin_top = 34
	sb.content_margin_bottom = 34
	settings_drawer.add_theme_stylebox_override("panel", sb)
	settings_drawer.visible = false
	root_ctrl.add_child(settings_drawer)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 18)
	settings_drawer.add_child(vbox)

	var top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	vbox.add_child(top_bar)

	var title_lbl = Label.new()
	title_lbl.text = "НАСТРОЙКИ ИГРЫ"
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", ACCENT_ORANGE)
	title_lbl.custom_minimum_size = Vector2(260, 0)
	top_bar.add_child(title_lbl)

	var nav_items = [
		{"id": "graphics", "title": "ГРАФИКА И ЭКРАН"},
		{"id": "controls", "title": "УПРАВЛЕНИЕ (КЛАВИШИ)"},
		{"id": "audio", "title": "ЗВУК И ИНТЕРФЕЙС"}
	]
	for item in nav_items:
		var tb = Button.new()
		tb.text = item["title"]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 44)
		tb.add_theme_font_size_override("font_size", 14)
		var id_copy = item["id"]
		tb.pressed.connect(func(): _switch_tab(id_copy))
		top_bar.add_child(tb)
		nav_buttons[id_copy] = tb

	var close_btn = Button.new()
	close_btn.text = "← НАЗАД В МЕНЮ"
	close_btn.custom_minimum_size = Vector2(180, 44)
	close_btn.add_theme_font_size_override("font_size", 13)
	close_btn.pressed.connect(func(): settings_drawer.visible = false)
	top_bar.add_child(close_btn)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var holder = VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(holder)

	_build_graphics_tab(holder)
	_build_controls_tab(holder)
	_build_audio_tab(holder)

func _switch_tab(tab_id: String) -> void:
	_stop_listening()
	for k in tabs.keys():
		tabs[k].visible = (k == tab_id)
	for k in nav_buttons.keys():
		var active = (k == tab_id)
		var btn: Button = nav_buttons[k]
		var sb = StyleBoxFlat.new()
		sb.bg_color = ACCENT_ORANGE if active else Color(0.11, 0.12, 0.15, 0.9)
		sb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_color_override("font_color", Color.WHITE)
func _make_row_card(parent: Control, title_text: String, desc_text: String = "") -> HBoxContainer:
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb = StyleBoxFlat.new()
	sb.bg_color = CARD_BG
	sb.border_color = Color(1.0, 1.0, 1.0, 0.08)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	var left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)

	var t = Label.new()
	t.text = title_text
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_font_size_override("font_size", 15)
	t.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	left.add_child(t)

	if desc_text != "":
		var d = Label.new()
		d.text = desc_text
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 11)
		d.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64))
		left.add_child(d)

	return row

func _style_selector(ctrl: Control) -> void:
	ctrl.custom_minimum_size = Vector2(210, 38)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.15, 0.19, 1.0)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	ctrl.add_theme_stylebox_override("normal", sb)
	var hov = sb.duplicate()
	hov.border_color = ACCENT_ORANGE
	ctrl.add_theme_stylebox_override("hover", hov)

func _build_graphics_tab(parent: Control) -> void:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	tabs["graphics"] = box

	var r_mode = _make_row_card(box, "Режим экрана", "Полноэкранный или оконный режим")
	var opt_mode = OptionButton.new()
	opt_mode.add_item("Оконный", 0)
	opt_mode.add_item("Без рамок", 1)
	opt_mode.add_item("Полный экран", 2)
	opt_mode.selected = 2
	_style_selector(opt_mode)
	opt_mode.item_selected.connect(func(idx: int):
		match idx:
			0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			1: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			2: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	)
	r_mode.add_child(opt_mode)

	var r_res = _make_row_card(box, "Разрешение экрана", "Масштаб окон, HUD и 3D-рендера")
	var opt_res = OptionButton.new()
	for i in range(RESOLUTIONS.size()):
		opt_res.add_item(RESOLUTIONS[i]["label"], i)
	opt_res.selected = 9
	_style_selector(opt_res)
	opt_res.item_selected.connect(func(idx: int):
		var target_res: Vector2i = RESOLUTIONS[idx]["size"]
		var win := get_window()
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		win.content_scale_size = target_res
		win.content_scale_factor = clampf(float(target_res.x) / 1600.0, 0.65, 1.35)
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_size(target_res)
	)
	r_res.add_child(opt_res)

	var r_fps = _make_row_card(box, "Ограничитель FPS", "Максимальная частота кадров")
	var opt_fps = OptionButton.new()
	for i in range(FPS_LIMITS.size()):
		opt_fps.add_item(FPS_LIMITS[i]["label"], i)
	_style_selector(opt_fps)
	opt_fps.item_selected.connect(func(idx: int):
		Engine.max_fps = FPS_LIMITS[idx]["fps"]
	)
	r_fps.add_child(opt_fps)

	var r_vsync = _make_row_card(box, "Вертикальная синхронизация", "Устраняет разрывы кадров")
	var chk_vsync = CheckButton.new()
	chk_vsync.button_pressed = true
	chk_vsync.toggled.connect(func(on: bool):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
	)
	r_vsync.add_child(chk_vsync)

	var r_bright = _make_row_card(box, "Яркость изображения", "Общая экспозиция сцены")
	var bright_val = Label.new()
	bright_val.text = "100%"
	bright_val.custom_minimum_size = Vector2(48, 0)
	var sl_bright = HSlider.new()
	sl_bright.min_value = 60.0
	sl_bright.max_value = 160.0
	sl_bright.value = 100.0
	sl_bright.custom_minimum_size = Vector2(160, 28)
	sl_bright.value_changed.connect(func(v: float):
		bright_val.text = "%d%%" % int(v)
		for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			if we.environment:
				we.environment.adjustment_enabled = true
				we.environment.adjustment_brightness = v / 100.0
	)
	r_bright.add_child(sl_bright)
	r_bright.add_child(bright_val)

	var r_dist = _make_row_card(box, "Дальность прорисовки", "Дистанция видимости камеры")
	var dist_val = Label.new()
	dist_val.text = "1500 м"
	dist_val.custom_minimum_size = Vector2(60, 0)
	var sl_dist = HSlider.new()
	sl_dist.min_value = 300.0
	sl_dist.max_value = 4000.0
	sl_dist.step = 100.0
	sl_dist.value = 1500.0
	sl_dist.custom_minimum_size = Vector2(160, 28)
	sl_dist.value_changed.connect(func(v: float):
		dist_val.text = "%d м" % int(v)
		var cam = get_viewport().get_camera_3d()
		if cam:
			cam.far = v
	)
	r_dist.add_child(sl_dist)
	r_dist.add_child(dist_val)

	var r_scale = _make_row_card(box, "Качество рендера 3D", "Чёткость 3D-буфера")
	var scale_val = Label.new()
	scale_val.text = "100%"
	scale_val.custom_minimum_size = Vector2(48, 0)
	var sl_scale = HSlider.new()
	sl_scale.min_value = 50.0
	sl_scale.max_value = 100.0
	sl_scale.step = 10.0
	sl_scale.value = 100.0
	sl_scale.custom_minimum_size = Vector2(160, 28)
	sl_scale.value_changed.connect(func(v: float):
		scale_val.text = "%d%%" % int(v)
		get_viewport().scaling_3d_scale = v / 100.0
	)
	r_scale.add_child(sl_scale)
	r_scale.add_child(scale_val)

func _build_controls_tab(parent: Control) -> void:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	tabs["controls"] = box

	var hint = Label.new()
	hint.text = "Нажмите на кнопку справа и выберите новую клавишу"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", ACCENT_ORANGE)
	box.add_child(hint)

	for item in REBIND_ACTIONS:
		var act = _resolve_action_name(item)
		var row = _make_row_card(box, item["title"])
		var btn = Button.new()
		btn.text = _get_action_key_text(act)
		_style_selector(btn)
		btn.custom_minimum_size = Vector2(150, 36)
		btn.pressed.connect(func(): _start_listening(act, btn))
		row.add_child(btn)
		keybind_buttons[act] = btn

func _get_action_key_text(action_name: String) -> String:
	var events = InputMap.action_get_events(action_name)
	for ev in events:
		if ev is InputEventKey:
			var code = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			return OS.get_keycode_string(code).to_upper()
	for ev in events:
		if ev is InputEventMouseButton:
			return "МБ " + str(ev.button_index)
	return "Не назначено"

func _start_listening(action_name: String, btn: Button) -> void:
	_stop_listening()
	listening_action = action_name
	listening_button = btn
	btn.text = "[ Клавиша... ]"
	btn.add_theme_color_override("font_color", ACCENT_ORANGE)

func _stop_listening() -> void:
	if listening_button and listening_action != "":
		listening_button.text = _get_action_key_text(listening_action)
		listening_button.add_theme_color_override("font_color", Color.WHITE)
	listening_action = ""
	listening_button = null

func _apply_new_bind(action_name: String, new_event: InputEvent) -> void:
	InputMap.action_erase_events(action_name)
	InputMap.action_add_event(action_name, new_event)

func _build_audio_tab(parent: Control) -> void:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	tabs["audio"] = box

	var r_vol = _make_row_card(box, "Общая громкость звука", "Громкость выстрелов, шагов и окружения")
	var vol_val = Label.new()
	vol_val.text = "100%"
	vol_val.custom_minimum_size = Vector2(48, 0)
	var sl_vol = HSlider.new()
	sl_vol.min_value = 0.0
	sl_vol.max_value = 100.0
	sl_vol.value = 100.0
	sl_vol.custom_minimum_size = Vector2(160, 28)
	sl_vol.value_changed.connect(func(v: float):
		vol_val.text = "%d%%" % int(v)
		var db = linear_to_db(v / 100.0) if v > 0 else -80.0
		AudioServer.set_bus_volume_db(0, db)
	)
	r_vol.add_child(sl_vol)
	r_vol.add_child(vol_val)

	var r_hud = _make_row_card(box, "Прозрачность HUD", "Прозрачность интерфейса здоровья, денег и слотов")
	var hud_val = Label.new()
	hud_val.text = "100%"
	hud_val.custom_minimum_size = Vector2(48, 0)
	var sl_hud = HSlider.new()
	sl_hud.min_value = 30.0
	sl_hud.max_value = 100.0
	sl_hud.value = 100.0
	sl_hud.custom_minimum_size = Vector2(160, 28)
	sl_hud.value_changed.connect(func(v: float):
		hud_val.text = "%d%%" % int(v)
		var hud = get_tree().root.find_child("PlayerHUD", true, false)
		if hud:
			for c in hud.get_children():
				if c is Control and c.name != "InventoryPanel" and c.name != "ContainerPanel":
					c.modulate.a = v / 100.0
	)
	r_hud.add_child(sl_hud)
	r_hud.add_child(hud_val)

	var r_shape = _make_row_card(box, "Форма миникарты", "Выбор между квадратной, скруглённой и круглой картой")
	var opt_shape = OptionButton.new()
	opt_shape.add_item("Квадратная", 0)
	opt_shape.add_item("Скруглённая", 1)
	opt_shape.add_item("Круглая", 2)
	opt_shape.selected = 0
	_style_selector(opt_shape)
	opt_shape.item_selected.connect(func(idx: int):
		var shape_ids := ["square", "rounded", "circle"]
		var mm = get_tree().root.find_child("Minimap", true, false)
		if mm and mm.has_method("set_map_shape"):
			mm.set_map_shape(shape_ids[idx])
	)
	r_shape.add_child(opt_shape)

	var r_msize = _make_row_card(box, "Размер миникарты", "Масштаб радара в левом нижнем углу экрана")
	var opt_msize = OptionButton.new()
	opt_msize.add_item("Компактная (180 px)", 0)
	opt_msize.add_item("Средняя (220 px)", 1)
	opt_msize.add_item("Большая (260 px)", 2)
	opt_msize.selected = 1
	_style_selector(opt_msize)
	opt_msize.item_selected.connect(func(idx: int):
		var sizes := [180, 220, 260]
		var mm = get_tree().root.find_child("Minimap", true, false)
		if mm and mm.has_method("set_map_size"):
			mm.set_map_size(sizes[idx])
	)
	r_msize.add_child(opt_msize)

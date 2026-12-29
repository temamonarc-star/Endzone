extends CanvasLayer
## Круговое радиальное меню ENDZONE RP на клавишу R (Машина с проверкой ключей/владельца, Игрок, Фракция, Анимации, Другое)

const ACCENT_ORANGE := Color(1.0, 0.56, 0.04)
const BG_RING := Color(0.06, 0.07, 0.09, 0.92)
const HOVER_RING := Color(0.14, 0.16, 0.21, 0.96)

var root_ctrl: Control
var center_title: Label
var center_sub: Label
var sector_buttons: Array[Button] = []
var current_page: String = "main"
var prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

var car_engine_on: bool = false
var car_locked: bool = false
var car_trunk_open: bool = false
var car_hood_open: bool = false
var car_lights_on: bool = false

func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	root_ctrl.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			if root_ctrl.visible:
				_close_menu()
			else:
				_open_menu()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and root_ctrl.visible:
			if current_page != "main":
				_open_page("main")
			else:
				_close_menu()
			get_viewport().set_input_as_handled()

func _open_menu() -> void:
	for p in get_tree().root.find_children("EndzoneDeathScreen", "Control", true, false):
		if p.visible: return
	prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root_ctrl.visible = true
	_open_page("main")

func _close_menu() -> void:
	root_ctrl.visible = false
	Input.mouse_mode = prev_mouse_mode

func _build_ui() -> void:
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root_ctrl)

	var dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.01, 0.02, 0.55)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			if current_page != "main": _open_page("main")
			else: _close_menu()
	)
	root_ctrl.add_child(dim)

	var hub = Button.new()
	hub.name = "CenterHub"
	hub.custom_minimum_size = Vector2(160, 160)
	hub.size = Vector2(160, 160)
	hub.set_anchors_preset(Control.PRESET_CENTER)
	hub.offset_left = -80; hub.offset_top = -80; hub.offset_right = 80; hub.offset_bottom = 80
	var hsb = StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.06, 0.08, 0.96)
	hsb.border_color = ACCENT_ORANGE
	hsb.set_border_width_all(2)
	hsb.set_corner_radius_all(80)
	hub.add_theme_stylebox_override("normal", hsb)
	var hhov = hsb.duplicate(); hhov.bg_color = Color(0.11, 0.12, 0.16, 0.98)
	hub.add_theme_stylebox_override("hover", hhov)
	hub.pressed.connect(func():
		if current_page != "main": _open_page("main")
		else: _close_menu()
	)
	root_ctrl.add_child(hub)

	var hub_vbox = VBoxContainer.new()
	hub_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	hub_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hub_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub.add_child(hub_vbox)

	center_title = Label.new()
	center_title.text = "МЕНЮ [R]"
	center_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_title.add_theme_font_size_override("font_size", 16)
	center_title.add_theme_color_override("font_color", ACCENT_ORANGE)
	hub_vbox.add_child(center_title)

	center_sub = Label.new()
	center_sub.text = "Закрыть"
	center_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_sub.add_theme_font_size_override("font_size", 11)
	center_sub.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84))
	hub_vbox.add_child(center_sub)
func _open_page(page_id: String) -> void:
	current_page = page_id
	for b in sector_buttons:
		if is_instance_valid(b): b.queue_free()
	sector_buttons.clear()

	var items: Array[Dictionary] = []
	if page_id == "main":
		center_title.text = "ENDZONE"
		center_sub.text = "✕ Закрыть"
		items = [
			{"icon": "🚗", "title": "Машина", "action": "page_car"},
			{"icon": "👤", "title": "Игрок", "action": "page_player"},
			{"icon": "🛡", "title": "Фракция", "action": "page_faction"},
			{"icon": "🕺", "title": "Анимации", "action": "page_anim"},
			{"icon": "⚙", "title": "Другое", "action": "page_other"}
		]
	elif page_id == "car":
		var in_car := _is_player_inside_car()
		center_title.text = "МАШИНА"
		center_sub.text = "← Назад"
		items = [
			{"icon": "🔑", "title": ("Открыть замки" if car_locked else "Закрыть замки"), "action": "car_lock"},
			{"icon": "📦", "title": ("Закрыть багажник" if car_trunk_open else "Открыть багажник"), "action": "car_trunk"},
			{"icon": "🔧", "title": ("Закрыть капот" if car_hood_open else "Открыть капот"), "action": "car_hood"},
			{"icon": "🔥", "title": ("Заглушить мотор" if car_engine_on else "Завести мотор"), "action": "car_engine", "locked_hint": not in_car},
			{"icon": "💡", "title": ("Выкл. фары" if car_lights_on else "Вкл. фары"), "action": "car_lights"}
		]
	elif page_id == "player":
		center_title.text = "ИГРОК"
		center_sub.text = "← Назад"
		items = [
			{"icon": "💵", "title": "Передать $100", "action": "give_money"},
			{"icon": "🎒", "title": "Передать предмет", "action": "give_item"},
			{"icon": "🪪", "title": "Показать паспорт", "action": "show_pass"},
			{"icon": "🤝", "title": "Предложить обмен", "action": "trade"}
		]
	elif page_id == "faction":
		center_title.text = "ФРАКЦИЯ"
		center_sub.text = "← Назад"
		items = [
			{"icon": "📻", "title": "Доклад в рацию", "action": "radio"},
			{"icon": "🎖", "title": "Удостоверение", "action": "badge"},
			{"icon": "🚨", "title": "Запрос подмоги", "action": "backup"}
		]
	elif page_id == "anim":
		center_title.text = "АНИМАЦИИ"
		center_sub.text = "← Назад"
		items = [
			{"icon": "🙌", "title": "Поднять руки", "action": "anim_hands"},
			{"icon": "👋", "title": "Помахать рукой", "action": "anim_wave"},
			{"icon": "🪑", "title": "Присесть", "action": "anim_sit"},
			{"icon": "👀", "title": "Осмотреться", "action": "anim_look"}
		]
	elif page_id == "other":
		center_title.text = "ДРУГОЕ"
		center_sub.text = "← Назад"
		items = [
			{"icon": "📊", "title": "Статистика", "action": "stats"},
			{"icon": "🧭", "title": "GPS / Карта", "action": "open_map"},
			{"icon": "🎒", "title": "Инвентарь", "action": "open_inv"}
		]

	var count := items.size()
	var radius := 195.0
	for i in range(count):
		var angle := -PI * 0.5 + (TAU / float(count)) * float(i)
		var pos := Vector2(cos(angle), sin(angle)) * radius
		var btn := _make_sector_button(items[i], pos)
		root_ctrl.add_child(btn)
		sector_buttons.append(btn)

func _make_sector_button(data: Dictionary, offset_pos: Vector2) -> Button:
	var btn = Button.new()
	var w := 148.0
	var h := 68.0
	btn.custom_minimum_size = Vector2(w, h)
	btn.size = Vector2(w, h)
	btn.set_anchors_preset(Control.PRESET_CENTER)
	btn.offset_left = offset_pos.x - w * 0.5
	btn.offset_top = offset_pos.y - h * 0.5
	btn.offset_right = offset_pos.x + w * 0.5
	btn.offset_bottom = offset_pos.y + h * 0.5
	btn.text = "%s\n%s" % [data["icon"], data["title"]]
	btn.add_theme_font_size_override("font_size", 12)

	var dimmed: bool = data.get("locked_hint", false)
	btn.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64) if dimmed else Color.WHITE)
	btn.add_theme_color_override("font_hover_color", ACCENT_ORANGE)

	var sb = StyleBoxFlat.new()
	sb.bg_color = BG_RING
	sb.border_color = Color(1, 1, 1, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	btn.add_theme_stylebox_override("normal", sb)

	var hov = sb.duplicate()
	hov.bg_color = HOVER_RING
	hov.border_color = ACCENT_ORANGE
	hov.set_border_width_all(2)
	btn.add_theme_stylebox_override("hover", hov)

	var act: String = data["action"]
	btn.pressed.connect(func(): _handle_action(act))
	return btn
func _get_player_nick() -> String:
	if get_tree().has_meta("endzone_user_data"):
		return str(get_tree().get_meta("endzone_user_data").get("username", ""))
	return ""

func _player_has_car_keys() -> bool:
	var player = get_tree().get_first_node_in_group("player")
	if not player: return false
	for sys_path in ["Systems/Hotbar", "Systems/Inventory"]:
		var sys = player.get_node_or_null(sys_path)
		if sys and sys.has_method("get_all_slots"):
			for s in sys.get_all_slots():
				var it = s.get("item", s) if s is Dictionary else {}
				if it is Dictionary:
					var id_str := str(it.get("id", "")).to_lower()
					var name_str := str(it.get("name", "")).to_lower()
					if "car_keys" in id_str or "key" in id_str or "ключ" in name_str:
						return true
	return false

func _can_access_car(car: Node3D) -> bool:
	var my_nick := _get_player_nick()
	var has_keys := _player_has_car_keys()
	if not car: return has_keys
	var car_owner := ""
	if car.has_meta("owner_name"): car_owner = str(car.get_meta("owner_name"))
	elif "owner_name" in car: car_owner = str(car.owner_name)
	if car_owner != "" and my_nick != "" and car_owner == my_nick: return true
	if has_keys:
		if car_owner == "" and my_nick != "": car.set_meta("owner_name", my_nick)
		return true
	return false

func _find_nearest_car() -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player: return null
	var best_car: Node3D = null
	var best_dist: float = 8.5
	for c in get_tree().get_nodes_in_group("vehicles") + get_tree().get_nodes_in_group("cars"):
		if c is Node3D:
			var d: float = player.global_position.distance_to((c as Node3D).global_position)
			if d < best_dist: best_dist = d; best_car = c as Node3D
	if not best_car:
		for node in get_tree().root.find_children("*", "VehicleBody3D", true, false):
			if node is Node3D:
				var d: float = player.global_position.distance_to((node as Node3D).global_position)
				if d < best_dist: best_dist = d; best_car = node as Node3D
	return best_car

func _is_player_inside_car() -> bool:
	var player = get_tree().get_first_node_in_group("player")
	if not player: return false
	if "is_in_vehicle" in player and player.is_in_vehicle: return true
	if "current_vehicle" in player and player.current_vehicle != null: return true
	var p = player.get_parent()
	while p:
		if p is VehicleBody3D or p.is_in_group("vehicles") or p.is_in_group("cars"): return true
		p = p.get_parent()
	return false

func _toast(msg: String, kind: String = "info") -> void:
	var hud = get_tree().root.find_child("PlayerHUD", true, false)
	if hud and hud.has_method("show_toast"): hud.show_toast(msg, kind)

func _handle_action(act: String) -> void:
	if act == "page_car": _open_page("car"); return
	if act == "page_player": _open_page("player"); return
	if act == "page_faction": _open_page("faction"); return
	if act == "page_anim": _open_page("anim"); return
	if act == "page_other": _open_page("other"); return
	if act.begins_with("car_"):
		var car := _find_nearest_car()
		if not car and not _is_player_inside_car():
			_toast("Рядом нет автомобиля", "warn"); _close_menu(); return
		if not _can_access_car(car):
			_toast("Это не ваш автомобиль и у вас нет ключей!", "error"); return
		if act == "car_engine":
			if not _is_player_inside_car():
				_toast("Сядьте внутрь машины, чтобы завести двигатель", "error"); return
			car_engine_on = not car_engine_on
			if car and "engine_running" in car: car.engine_running = car_engine_on
			_toast("Двигатель заведён" if car_engine_on else "Двигатель заглушен", "success" if car_engine_on else "warn")
			_open_page("car"); return
		elif act == "car_lock":
			car_locked = not car_locked
			if car and "is_locked" in car: car.is_locked = car_locked
			_toast("Двери закрыты" if car_locked else "Двери открыты", "warn" if car_locked else "success")
			_open_page("car"); return
		elif act == "car_trunk":
			car_trunk_open = not car_trunk_open
			_toggle_car_part(car, "Trunk", car_trunk_open, Vector3(-45, 0, 0))
			_toast("Багажник открыт" if car_trunk_open else "Багажник закрыт", "info")
			_open_page("car"); return
		elif act == "car_hood":
			car_hood_open = not car_hood_open
			_toggle_car_part(car, "Hood", car_hood_open, Vector3(38, 0, 0))
			_toast("Капот открыт" if car_hood_open else "Капот закрыт", "info")
			_open_page("car"); return
		elif act == "car_lights":
			car_lights_on = not car_lights_on
			if car:
				for l in car.find_children("*", "Light3D", true, false): l.visible = car_lights_on
			_toast("Фары включены" if car_lights_on else "Фары выключены", "info")
			_open_page("car"); return
	_close_menu()
	match act:
		"give_money": _toast("Рядом нет игрока для передачи денег", "warn")
		"give_item": _toast("Выберите предмет в руках и подойдите к игроку", "info")
		"show_pass": _toast("Вы показали паспорт гражданина ENDZONE", "success")
		"trade": _toast("Предложение обмена отправлено", "info")
		"radio": _toast("[Рация] Сектор чист, продолжаю патруль", "info")
		"badge": _toast("Вы предъявили служебное удостоверение", "success")
		"backup": _toast("[SOS] Координаты отправлены союзникам!", "error")
		"anim_hands": _toast("Анимация: Поднять руки вверх", "info")
		"anim_wave": _toast("Анимация: Помахать рукой", "info")
		"anim_sit": _toast("Анимация: Присесть отдохнуть", "info")
		"anim_look": _toast("Анимация: Осмотреться вокруг", "info")
		"stats": _toast("Персонаж: 100 HP • 1 LVL • ENDZONE RP", "info")
		"open_map":
			var mm = get_tree().root.find_child("Minimap", true, false)
			if mm and mm.has_method("_show_fullmap"): mm._show_fullmap()
		"open_inv":
			if has_node("/root/PlayerSignals"): PlayerSignals.inventory_toggled.emit(true)

func _toggle_car_part(car: Node3D, part_name: String, is_open: bool, open_rot: Vector3) -> void:
	if not car: return
	var part = car.find_child("*" + part_name + "*", true, false)
	if part and part is Node3D:
		var tw = create_tween()
		tw.tween_property(part, "rotation_degrees", open_rot if is_open else Vector3.ZERO, 0.3)

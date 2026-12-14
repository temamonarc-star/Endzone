extends Control
class_name EndzoneAuthScreen
## Окно входа, регистрации и создания персонажа ENDZONE RP (Пункт 2.1: Пол + Квест 6 вопросов + Роль и стартовые деньги)

signal login_submitted(username: String, password: String)
signal register_submitted(data: Dictionary)
signal auth_completed(user_data: Dictionary)

@export_file("*.tscn") var main_world_scene: String = "res://addons/renderer_fallback/compatibility_checker.tscn"

var is_register_mode: bool = true
var bg_video_player: VideoStreamPlayer = null
var video_started_seek: bool = false

var auth_card: PanelContainer
var gender_card: PanelContainer
var quest_card: PanelContainer
var role_card: PanelContainer

var subtitle_lbl: Label
var nick_input: LineEdit
var pass_input: LineEdit
var pass_confirm_block: VBoxContainer
var pass_confirm_input: LineEdit
var error_label: Label
var submit_btn: Button
var switch_btn: Button

var reg_username: String = ""
var reg_password: String = ""
var selected_gender: String = "male"
var gender_cards_ui: Dictionary = {}

var quest_index: int = 0
var quest_answers: Array[int] = [-1, -1, -1, -1, -1, -1]
var quest_progress: ProgressBar
var quest_step_lbl: Label
var quest_q_lbl: Label
var quest_opts_box: VBoxContainer
var quest_next_btn: Button

var recommended_role: String = "survivor"
var selected_role: String = "survivor"
var role_rec_lbl: Label
var role_cards_ui: Dictionary = {}

const ACCENT_ORANGE := Color(1.0, 0.56, 0.04)
const ACCENT_ORANGE_HOVER := Color(1.0, 0.65, 0.16)

const QUEST_QUESTIONS := [
	{
		"q": "1. Вы нашли заброшенный склад с припасами, но рядом слышны шаги. Ваши действия?",
		"opts": [
			{"text": "Попытаюсь договориться или объединиться для защиты", "role": "survivor"},
			{"text": "Тихо заберу нужное и уйду в глушь, избегая людей", "role": "hermit"}
		]
	},
	{
		"q": "2. Что для вас важнее в первые дни после катастрофы?",
		"opts": [
			{"text": "Поиск союзников, торговля и укрепление поселения", "role": "survivor"},
			{"text": "Скрытный тайник в лесу и полная автономность", "role": "hermit"}
		]
	},
	{
		"q": "3. На чёрном рынке предлагают редкий ремкомплект втридорога. Как поступите?",
		"opts": [
			{"text": "Выполню контракт для фракции и честно выкуплю деталь", "role": "survivor"},
			{"text": "Смастерю аналог сам из найденного в руинах хлама", "role": "hermit"}
		]
	},
	{
		"q": "4. Начинается кислотный туман и падает аирдроп в опасной зоне.",
		"opts": [
			{"text": "Соберу отряд и пойду за грузом первым", "role": "survivor"},
			{"text": "Пережду бурю в укрытии и проверю зону позже", "role": "hermit"}
		]
	},
	{
		"q": "5. Раненый незнакомец просит аптечку у дороги.",
		"opts": [
			{"text": "Помогу ему — в пустоши репутация и связи решают всё", "role": "survivor"},
			{"text": "Оставлю бинт на земле и уйду, не раскрывая себя", "role": "hermit"}
		]
	},
	{
		"q": "6. Какой стиль выживания в ENDZONE вам ближе?",
		"opts": [
			{"text": "Активная жизнь: кланы, рейды, торговля и захват точек", "role": "survivor"},
			{"text": "Одиночный волк: охота, крафт, тайники и исследование", "role": "hermit"}
		]
	}
]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_ui()
	_set_mode(true)
	_show_step("auth")
	resized.connect(_update_video_zoom)

func _process(_delta: float) -> void:
	if bg_video_player and bg_video_player.is_playing():
		if not video_started_seek and bg_video_player.stream_position > 0.02:
			bg_video_player.stream_position = 3.8
			video_started_seek = true
			await get_tree().process_frame
			bg_video_player.visible = true
		elif bg_video_player.stream_position >= 26.5:
			bg_video_player.stream_position = 3.8

func _update_video_zoom() -> void:
	if bg_video_player:
		bg_video_player.pivot_offset = get_viewport_rect().size * 0.5
		bg_video_player.scale = Vector2(1.32, 1.32)
func _show_step(step: String) -> void:
	auth_card.visible = (step == "auth")
	gender_card.visible = (step == "gender")
	quest_card.visible = (step == "quest")
	role_card.visible = (step == "role")

func _make_card_panel(min_w: int) -> PanelContainer:
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(min_w, 0)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.05, 0.90)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 30
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	return card

func _make_primary_btn(text: String) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 48)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color.WHITE)
	var sb = StyleBoxFlat.new()
	sb.bg_color = ACCENT_ORANGE
	sb.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", sb)
	var hov = sb.duplicate()
	hov.bg_color = ACCENT_ORANGE_HOVER
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn

func _make_field_style(focused: bool = false) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.14, 0.85)
	sb.border_color = ACCENT_ORANGE if focused else Color(1.0, 1.0, 1.0, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

func _create_labeled_field(parent: Control, label_text: String, placeholder: String, is_secret: bool = false) -> LineEdit:
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)

	var lbl = Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", ACCENT_ORANGE)
	box.add_child(lbl)

	var le = LineEdit.new()
	le.placeholder_text = placeholder
	le.secret = is_secret
	le.custom_minimum_size = Vector2(0, 46)
	le.add_theme_font_size_override("font_size", 14)
	le.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	le.add_theme_color_override("font_placeholder_color", Color(0.50, 0.52, 0.56))
	le.add_theme_stylebox_override("normal", _make_field_style(false))
	le.add_theme_stylebox_override("focus", _make_field_style(true))
	box.add_child(le)
	return le

func _build_video_background() -> void:
	var video_path = "res://assets/ui/10425372510877.ogv"
	if ResourceLoader.exists(video_path):
		bg_video_player = VideoStreamPlayer.new()
		bg_video_player.name = "BgVideoPlayer"
		bg_video_player.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_video_player.expand = true
		bg_video_player.loop = true
		bg_video_player.volume_db = -80.0
		bg_video_player.visible = false
		bg_video_player.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg_video_player.stream = load(video_path)
		add_child(bg_video_player)
		bg_video_player.play()
		call_deferred("_update_video_zoom")

func _build_ui() -> void:
	_build_video_background()

	var dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.03, 0.48)
	add_child(dim)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_build_auth_card(center)
	_build_gender_card(center)
	_build_quest_card(center)
	_build_role_card(center)
func _build_auth_card(parent: Control) -> void:
	auth_card = _make_card_panel(490)
	parent.add_child(auth_card)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 15)
	auth_card.add_child(vbox)

	var brand = Label.new()
	brand.text = "ENDZONE RP"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 32)
	brand.add_theme_color_override("font_color", ACCENT_ORANGE)
	vbox.add_child(brand)

	subtitle_lbl = Label.new()
	subtitle_lbl.text = "Создание аккаунта"
	subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_lbl.add_theme_font_size_override("font_size", 14)
	subtitle_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.90))
	vbox.add_child(subtitle_lbl)

	nick_input = _create_labeled_field(vbox, "Игрок", "Введите игровой никнейм", false)
	pass_input = _create_labeled_field(vbox, "Пароль", "Придумайте пароль", true)

	pass_confirm_block = VBoxContainer.new()
	vbox.add_child(pass_confirm_block)
	pass_confirm_input = _create_labeled_field(pass_confirm_block, "Повторите пароль", "Повторите пароль", true)

	error_label = Label.new()
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	error_label.add_theme_font_size_override("font_size", 13)
	error_label.add_theme_color_override("font_color", Color(0.96, 0.34, 0.34))
	error_label.visible = false
	vbox.add_child(error_label)

	submit_btn = _make_primary_btn("ДАЛЕЕ → ВЫБОР ПЕРСОНАЖА")
	submit_btn.pressed.connect(_on_submit_pressed)
	vbox.add_child(submit_btn)

	switch_btn = Button.new()
	switch_btn.flat = true
	switch_btn.add_theme_font_size_override("font_size", 13)
	switch_btn.add_theme_color_override("font_color", Color(0.62, 0.65, 0.70))
	switch_btn.add_theme_color_override("font_hover_color", ACCENT_ORANGE)
	switch_btn.pressed.connect(func(): _set_mode(not is_register_mode))
	vbox.add_child(switch_btn)

func _build_gender_card(parent: Control) -> void:
	gender_card = _make_card_panel(640)
	parent.add_child(gender_card)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 18)
	gender_card.add_child(vbox)

	var head = Label.new()
	head.text = "ШАГ 1 ИЗ 3 — ВЫБОР ПОЛА ПЕРСОНАЖА"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", ACCENT_ORANGE)
	vbox.add_child(head)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	vbox.add_child(row)

	var genders = [
		{"id": "male", "title": "МУЖСКОЙ", "tag": "♂", "desc": "Стандартная комплектация, армейская выправка и тактическая экипировка пустоши."},
		{"id": "female", "title": "ЖЕНСКИЙ", "tag": "♀", "desc": "Лёгкий силуэт, высокая мобильность и адаптация под снаряжение выживших."}
	]
	for g in genders:
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(260, 230)
		row.add_child(card)
		gender_cards_ui[g["id"]] = card

		var cv = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)

		var icon_lbl = Label.new()
		icon_lbl.text = g["tag"]
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 46)
		icon_lbl.add_theme_color_override("font_color", ACCENT_ORANGE)
		cv.add_child(icon_lbl)

		var t_lbl = Label.new()
		t_lbl.text = g["title"]
		t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t_lbl.add_theme_font_size_override("font_size", 16)
		t_lbl.add_theme_color_override("font_color", Color.WHITE)
		cv.add_child(t_lbl)

		var d_lbl = Label.new()
		d_lbl.text = g["desc"]
		d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_lbl.add_theme_font_size_override("font_size", 12)
		d_lbl.add_theme_color_override("font_color", Color(0.68, 0.70, 0.75))
		cv.add_child(d_lbl)

		var sel_btn = Button.new()
		sel_btn.text = "ВЫБРАТЬ"
		sel_btn.custom_minimum_size = Vector2(0, 38)
		var gid = g["id"]
		sel_btn.pressed.connect(func(): _select_gender(gid))
		cv.add_child(sel_btn)

	_select_gender("male")

	var btn_next = _make_primary_btn("ДАЛЕЕ → КВЕСТ ИЗ 6 ВОПРОСОВ")
	btn_next.pressed.connect(func():
		quest_index = 0
		_render_quest_question()
		_show_step("quest")
	)
	vbox.add_child(btn_next)

func _select_gender(gid: String) -> void:
	selected_gender = gid
	for k in gender_cards_ui.keys():
		var active = (k == gid)
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.56, 0.04, 0.14) if active else Color(0.08, 0.09, 0.12, 0.85)
		sb.border_color = ACCENT_ORANGE if active else Color(1.0, 1.0, 1.0, 0.12)
		sb.set_border_width_all(2 if active else 1)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 16
		sb.content_margin_bottom = 16
		gender_cards_ui[k].add_theme_stylebox_override("panel", sb)
func _build_quest_card(parent: Control) -> void:
	quest_card = _make_card_panel(680)
	parent.add_child(quest_card)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 16)
	quest_card.add_child(vbox)

	var head = Label.new()
	head.text = "ШАГ 2 ИЗ 3 — ТЕСТ ВЫЖИВШЕГО"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", ACCENT_ORANGE)
	vbox.add_child(head)

	quest_step_lbl = Label.new()
	quest_step_lbl.text = "Вопрос 1 из 6"
	quest_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quest_step_lbl.add_theme_font_size_override("font_size", 13)
	quest_step_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	vbox.add_child(quest_step_lbl)

	quest_progress = ProgressBar.new()
	quest_progress.min_value = 0
	quest_progress.max_value = 6
	quest_progress.value = 1
	quest_progress.show_percentage = false
	quest_progress.custom_minimum_size = Vector2(0, 8)
	var bg_sb = StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.14, 0.15, 0.18)
	bg_sb.set_corner_radius_all(4)
	var fill_sb = StyleBoxFlat.new()
	fill_sb.bg_color = ACCENT_ORANGE
	fill_sb.set_corner_radius_all(4)
	quest_progress.add_theme_stylebox_override("background", bg_sb)
	quest_progress.add_theme_stylebox_override("fill", fill_sb)
	vbox.add_child(quest_progress)

	quest_q_lbl = Label.new()
	quest_q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_q_lbl.custom_minimum_size = Vector2(580, 0)
	quest_q_lbl.add_theme_font_size_override("font_size", 15)
	quest_q_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(quest_q_lbl)

	quest_opts_box = VBoxContainer.new()
	quest_opts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_opts_box.add_theme_constant_override("separation", 10)
	vbox.add_child(quest_opts_box)

	quest_next_btn = _make_primary_btn("СЛЕДУЮЩИЙ ВОПРОС →")
	quest_next_btn.pressed.connect(_on_quest_next)
	vbox.add_child(quest_next_btn)

func _render_quest_question() -> void:
	var qdata = QUEST_QUESTIONS[quest_index]
	quest_step_lbl.text = "Вопрос %d из %d" % [quest_index + 1, QUEST_QUESTIONS.size()]
	quest_progress.value = quest_index + 1
	quest_q_lbl.text = qdata["q"]
	quest_next_btn.text = "УЗНАТЬ РЕКОМЕНДАЦИЮ РОЛИ →" if quest_index == QUEST_QUESTIONS.size() - 1 else "СЛЕДУЮЩИЙ ВОПРОС →"

	for c in quest_opts_box.get_children():
		c.queue_free()

	var grp = ButtonGroup.new()
	for i in range(qdata["opts"].size()):
		var opt = qdata["opts"][i]
		var rb = CheckBox.new()
		rb.button_group = grp
		rb.text = opt["text"]
		rb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.add_theme_font_size_override("font_size", 14)
		rb.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
		if quest_answers[quest_index] == i or (quest_answers[quest_index] == -1 and i == 0):
			rb.button_pressed = true
			quest_answers[quest_index] = i
		var idx_copy = i
		rb.pressed.connect(func(): quest_answers[quest_index] = idx_copy)
		quest_opts_box.add_child(rb)

func _on_quest_next() -> void:
	if quest_index < QUEST_QUESTIONS.size() - 1:
		quest_index += 1
		_render_quest_question()
	else:
		var surv_score = 0
		var herm_score = 0
		for i in range(QUEST_QUESTIONS.size()):
			var ans_idx = maxi(quest_answers[i], 0)
			if QUEST_QUESTIONS[i]["opts"][ans_idx]["role"] == "survivor":
				surv_score += 1
			else:
				herm_score += 1
		recommended_role = "survivor" if surv_score >= herm_score else "hermit"
		role_rec_lbl.text = "По результатам теста вам рекомендована роль: " + ("SURVIVOR (Выживший)" if recommended_role == "survivor" else "HERMIT (Отшельник)")
		_select_role(recommended_role)
		_show_step("role")

func _build_role_card(parent: Control) -> void:
	role_card = _make_card_panel(680)
	parent.add_child(role_card)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 16)
	role_card.add_child(vbox)

	var head = Label.new()
	head.text = "ШАГ 3 ИЗ 3 — ВЫБОР РОЛИ"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", ACCENT_ORANGE)
	vbox.add_child(head)

	role_rec_lbl = Label.new()
	role_rec_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_rec_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role_rec_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role_rec_lbl.add_theme_font_size_override("font_size", 14)
	role_rec_lbl.add_theme_color_override("font_color", Color(0.35, 0.90, 0.55))
	vbox.add_child(role_rec_lbl)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)

	var roles = [
		{
			"id": "survivor",
			"title": "SURVIVOR (Выживший)",
			"desc": "Командный игрок, торговец и участник фракций.",
			"rewards": "Награда: $1 000, Пистолет, 2 аптечки, 2 воды"
		},
		{
			"id": "hermit",
			"title": "HERMIT (Отшельник)",
			"desc": "Одиночка, охотник и мастер скрытых тайников.",
			"rewards": "Награда: $600, Охотничий нож, Ремкомплект, 3 консервы"
		}
	]
	for r in roles:
		var card = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(card)
		role_cards_ui[r["id"]] = card

		var rv = VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 8)
		card.add_child(rv)

		var tl = Label.new()
		tl.text = r["title"]
		tl.add_theme_font_size_override("font_size", 16)
		tl.add_theme_color_override("font_color", Color.WHITE)
		rv.add_child(tl)

		var dl = Label.new()
		dl.text = r["desc"]
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dl.add_theme_font_size_override("font_size", 12)
		dl.add_theme_color_override("font_color", Color(0.72, 0.75, 0.80))
		rv.add_child(dl)

		var rl = Label.new()
		rl.text = r["rewards"]
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", ACCENT_ORANGE)
		rv.add_child(rl)

		var sb_btn = Button.new()
		sb_btn.text = "ВЫБРАТЬ РОЛЬ"
		sb_btn.custom_minimum_size = Vector2(0, 36)
		var rid = r["id"]
		sb_btn.pressed.connect(func(): _select_role(rid))
		rv.add_child(sb_btn)

	var confirm_btn = _make_primary_btn("ПОДТВЕРДИТЬ И НАЧАТЬ ИГРУ →")
	confirm_btn.pressed.connect(_finish_registration)
	vbox.add_child(confirm_btn)

func _select_role(rid: String) -> void:
	selected_role = rid
	for k in role_cards_ui.keys():
		var active = (k == rid)
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.56, 0.04, 0.14) if active else Color(0.08, 0.09, 0.12, 0.85)
		sb.border_color = ACCENT_ORANGE if active else Color(1.0, 1.0, 1.0, 0.12)
		sb.set_border_width_all(2 if active else 1)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		role_cards_ui[k].add_theme_stylebox_override("panel", sb)

func _set_mode(register: bool) -> void:
	is_register_mode = register
	pass_confirm_block.visible = register
	error_label.visible = false
	subtitle_lbl.text = "Создание аккаунта" if register else "Авторизация"
	pass_input.placeholder_text = "Придумайте пароль" if register else "Введите пароль"
	submit_btn.text = "ДАЛЕЕ → СОЗДАНИЕ ПЕРСОНАЖА" if register else "ВОЙТИ В ИГРУ →"
	switch_btn.text = "Уже есть аккаунт? Войти" if register else "Нет аккаунта? Создать аккаунт"

func _show_error(msg: String) -> void:
	error_label.text = msg
	error_label.visible = true

func _on_submit_pressed() -> void:
	error_label.visible = false
	var nick = nick_input.text.strip_edges()
	var pwd = pass_input.text

	if nick.length() < 4:
		_show_error("Никнейм должен содержать минимум 4 символа")
		return
	if pwd.length() < 6:
		_show_error("Пароль должен содержать минимум 6 символов")
		return

	if is_register_mode:
		if pwd != pass_confirm_input.text:
			_show_error("Введённые пароли не совпадают")
			return
		reg_username = nick
		reg_password = pwd
		_show_step("gender")
	else:
		login_submitted.emit(nick, pwd)
		auth_completed.emit({"username": nick})
		_enter_world()

func _finish_registration() -> void:
	var start_money = 1000 if selected_role == "survivor" else 600
	var data = {
		"username": reg_username,
		"password": reg_password,
		"gender": selected_gender,
		"role": selected_role,
		"money": start_money
	}
	get_tree().set_meta("endzone_user_data", data)
	register_submitted.emit(data)
	auth_completed.emit(data)
	_enter_world()

func _enter_world() -> void:
	if main_world_scene != "" and ResourceLoader.exists(main_world_scene):
		var tree := get_tree()
		tree.change_scene_to_file(main_world_scene)
		_apply_start_rewards_on_tree(tree)

func _apply_start_rewards_on_tree(tree: SceneTree) -> void:
	if not is_instance_valid(tree) or not tree.has_meta("endzone_user_data"):
		return
	var data: Dictionary = tree.get_meta("endzone_user_data")
	var start_money: int = data.get("money", 500)
	for i in range(25):
		await tree.create_timer(0.3).timeout
		if not is_instance_valid(tree) or not tree.root:
			return
		var stats = tree.root.get_node_or_null("PlayerStats")
		if stats:
			if "money" in stats:
				stats.set("money", start_money)
			elif "cash" in stats:
				stats.set("cash", start_money)
		var hud = tree.root.find_child("PlayerHUD", true, false)
		if hud:
			if hud.has_method("set_money"):
				hud.set_money(start_money)
			for lbl in hud.find_children("*", "Label", true, false):
				if lbl.text.strip_edges().begins_with("$"):
					lbl.text = "$ %d" % start_money
					return

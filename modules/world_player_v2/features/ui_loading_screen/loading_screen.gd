extends CanvasLayer
class_name LoadingScreen
## LoadingScreen — Полноэкранный экран загрузки мира ENDZONE RP с прогресс-баром и советами выжившего

signal loading_complete
signal terrain_ready

@onready var panel: PanelContainer = $Panel
@onready var progress_bar: ProgressBar = $Panel/VBox/ProgressBar
@onready var status_label: Label = $Panel/VBox/StatusLabel

var is_loading: bool = true
var fade_timer: float = 0.0
const FADE_DURATION: float = 0.5

var has_emitted_terrain_ready: bool = false
var ez_root: ColorRect = null
var ez_bar: ProgressBar = null
var ez_percent_lbl: Label = null
var ez_status_lbl: Label = null
var ez_tip_lbl: Label = null
var tip_timer: float = 0.0
var tip_idx: int = 0

const SURVIVAL_TIPS := [
	"Совет: Нажмите [Tab], чтобы открыть инвентарь и перетащить оружие в быстрые слоты [1–6].",
	"Совет: Используйте [U], чтобы открыть меню быстрых действий и анимаций персонажа.",
	"Совет: Нажмите [M], чтобы развернуть карту местности и приблизить её колёсиком мыши.",
	"Совет: В меню паузы [Esc] можно настроить разрешение, FPS, клавиши управления и форму миникарты.",
	"Совет: Стреляйте зомби точно в голову — два точных попадания нейтрализуют цель мгновенно."
]

enum Stage { TERRAIN, PREFABS, VEGETATION, COMPLETE }
var current_stage: Stage = Stage.TERRAIN

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	visible = true
	if panel:
		panel.visible = false
	_build_endzone_loading_ui()
	_connect_to_save_manager()
	await get_tree().process_frame
	_start_loading_sequence()

func _build_endzone_loading_ui() -> void:
	ez_root = ColorRect.new()
	ez_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ez_root.color = Color(0.03, 0.04, 0.05, 0.98)
	add_child(ez_root)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ez_root.add_child(center)

	var vbox = VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(560, 0)
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	var brand = Label.new()
	brand.text = "ENDZONE"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 46)
	brand.add_theme_color_override("font_color", Color(0.28, 0.82, 1.0))
	brand.add_theme_color_override("font_outline_color", Color(0.98, 0.78, 0.12))
	brand.add_theme_constant_override("outline_size", 5)
	vbox.add_child(brand)

	var sub = Label.new()
	sub.text = "R  O  L  E  P  L  A  Y"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.98, 0.82, 0.18))
	vbox.add_child(sub)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	vbox.add_child(spacer)

	var row = HBoxContainer.new()
	vbox.add_child(row)

	ez_status_lbl = Label.new()
	ez_status_lbl.text = "Подготовка игрового мира..."
	ez_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ez_status_lbl.add_theme_font_size_override("font_size", 14)
	ez_status_lbl.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94))
	row.add_child(ez_status_lbl)

	ez_percent_lbl = Label.new()
	ez_percent_lbl.text = "0%"
	ez_percent_lbl.add_theme_font_size_override("font_size", 14)
	ez_percent_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.04))
	row.add_child(ez_percent_lbl)

	ez_bar = ProgressBar.new()
	ez_bar.min_value = 0.0
	ez_bar.max_value = 100.0
	ez_bar.value = 0.0
	ez_bar.show_percentage = false
	ez_bar.custom_minimum_size = Vector2(560, 12)
	var bg_sb = StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.11, 0.12, 0.15)
	bg_sb.set_corner_radius_all(6)
	var fg_sb = StyleBoxFlat.new()
	fg_sb.bg_color = Color(1.0, 0.56, 0.04)
	fg_sb.set_corner_radius_all(6)
	ez_bar.add_theme_stylebox_override("background", bg_sb)
	ez_bar.add_theme_stylebox_override("fill", fg_sb)
	vbox.add_child(ez_bar)

	# Блок советов внизу экрана
	var tip_margin = MarginContainer.new()
	tip_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tip_margin.add_theme_constant_override("margin_left", 40)
	tip_margin.add_theme_constant_override("margin_right", 40)
	tip_margin.add_theme_constant_override("margin_bottom", 34)
	ez_root.add_child(tip_margin)

	ez_tip_lbl = Label.new()
	ez_tip_lbl.text = SURVIVAL_TIPS[0]
	ez_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ez_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ez_tip_lbl.add_theme_font_size_override("font_size", 13)
	ez_tip_lbl.add_theme_color_override("font_color", Color(0.62, 0.66, 0.72))
	tip_margin.add_child(ez_tip_lbl)
func _connect_to_save_manager() -> void:
	if has_node("/root/SaveManager"):
		var sm = get_node("/root/SaveManager")
		if not sm.is_connected("load_completed", _on_save_manager_load_completed):
			sm.load_completed.connect(_on_save_manager_load_completed)
		if sm.has_signal("load_step") and not sm.is_connected("load_step", _on_load_step):
			sm.load_step.connect(_on_load_step)

func _on_save_manager_load_completed(_success: bool, _path: String) -> void:
	if is_loading:
		_start_fade_out()

func _on_load_step(step_name: String, step_index: int, total_steps: int) -> void:
	var step_percent = (float(step_index) / float(maxi(total_steps, 1))) * 100.0
	update_progress(step_percent, "%s (%d/%d)" % [step_name, step_index, total_steps])

func _start_loading_sequence() -> void:
	var terrain_manager = get_tree().get_first_node_in_group("terrain_manager")
	var building_generator = get_tree().root.find_child("BuildingGenerator", true, false)
	var vegetation_manager = get_tree().get_first_node_in_group("vegetation_manager")

	if not terrain_manager:
		update_progress(100.0, "Мир готов!")
		await get_tree().create_timer(0.4).timeout
		_start_fade_out()
		return

	current_stage = Stage.TERRAIN
	var safety_ticks := 0
	while is_loading and current_stage == Stage.TERRAIN:
		safety_ticks += 1
		if terrain_manager and is_instance_valid(terrain_manager):
			var is_complete = false
			if terrain_manager.has_method("is_initial_load_complete"):
				is_complete = terrain_manager.is_initial_load_complete()
			else:
				is_complete = terrain_manager.get("initial_load_phase") == false

			if is_complete or safety_ticks > 80:
				update_progress(45.0, "Ландшафт сформирован")
				if not has_emitted_terrain_ready:
					terrain_ready.emit()
					has_emitted_terrain_ready = true
				current_stage = Stage.PREFABS
				break
			else:
				var progress = 0.0
				if terrain_manager.has_method("get_loading_progress"):
					progress = terrain_manager.get_loading_progress() * 45.0
				else:
					var chunks_loaded = terrain_manager.get("chunks_loaded_initial")
					var target = terrain_manager.get("initial_load_target_chunks")
					if target != null and target > 0:
						progress = (float(chunks_loaded) / float(target)) * 45.0
				if progress > 0 and not has_emitted_terrain_ready:
					terrain_ready.emit()
					has_emitted_terrain_ready = true
				update_progress(progress, "Генерация рельефа местности...")
		await get_tree().create_timer(0.1).timeout

	if is_loading and current_stage == Stage.PREFABS:
		if building_generator and is_instance_valid(building_generator):
			var queue = building_generator.get("spawn_queue")
			var initial_queue_size = queue.size() if queue is Array else 0
			if initial_queue_size > 0:
				var b_ticks := 0
				while is_loading and b_ticks < 60:
					b_ticks += 1
					queue = building_generator.get("spawn_queue")
					var remaining = queue.size() if queue is Array else 0
					if remaining == 0:
						break
					var spawned = initial_queue_size - remaining
					var percent = 45.0 + (float(spawned) / float(initial_queue_size)) * 30.0
					update_progress(percent, "Расстановка построек: %d/%d" % [spawned, initial_queue_size])
					await get_tree().create_timer(0.15).timeout
		current_stage = Stage.VEGETATION

	if is_loading and current_stage == Stage.VEGETATION:
		if vegetation_manager and is_instance_valid(vegetation_manager):
			var is_veg_ready = vegetation_manager.is_vegetation_ready() if vegetation_manager.has_method("is_vegetation_ready") else true
			if not is_veg_ready:
				update_progress(80.0, "Заполнение растительности...")
				var v_ticks := 0
				while is_loading and v_ticks < 45:
					v_ticks += 1
					if vegetation_manager.has_method("is_vegetation_ready") and vegetation_manager.is_vegetation_ready():
						break
					update_progress(80.0 + minf(float(v_ticks) * 0.4, 15.0), "Заполнение растительности...")
					await get_tree().create_timer(0.15).timeout
		current_stage = Stage.COMPLETE

	update_progress(100.0, "Мир готов к выживанию!")
	await get_tree().create_timer(0.35).timeout
	_start_fade_out()

func update_progress(percent: float, message: String) -> void:
	var clamped := clampf(percent, 0.0, 100.0)
	if ez_bar:
		ez_bar.value = clamped
	if ez_percent_lbl:
		ez_percent_lbl.text = "%d%%" % int(clamped)
	if ez_status_lbl:
		ez_status_lbl.text = message
	if progress_bar:
		progress_bar.value = clamped
	if status_label:
		status_label.text = message

func _start_fade_out() -> void:
	get_tree().paused = false
	is_loading = false
	fade_timer = FADE_DURATION
	loading_complete.emit()

func _process(delta: float) -> void:
	if is_loading and ez_tip_lbl:
		tip_timer += delta
		if tip_timer >= 3.2:
			tip_timer = 0.0
			tip_idx = (tip_idx + 1) % SURVIVAL_TIPS.size()
			ez_tip_lbl.text = SURVIVAL_TIPS[tip_idx]

	if not is_loading and fade_timer > 0:
		fade_timer -= delta
		if ez_root:
			ez_root.modulate.a = fade_timer / FADE_DURATION
		if fade_timer <= 0:
			visible = false
			queue_free()

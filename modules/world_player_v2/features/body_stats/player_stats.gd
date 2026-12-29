extends Node
class_name PlayerStatsFeature
## PlayerStats - Player health, stamina, and death state

var signals: Node = null

var health: int = 100
var max_health: int = 100

var stamina: float = 100.0
var max_stamina: float = 100.0
var stamina_regen_rate: float = 10.0
var stamina_drain_sprint: float = 20.0
var stamina_drain_jump: float = 15.0
var stamina_regen_delay: float = 1.5
var stamina_regen_timer: float = 0.0

var is_dead: bool = false
var is_sprinting: bool = false
var _hp_initialized: bool = false

func _ready() -> void:
	max_health = 100
	health = 100
	signals = get_node_or_null("../signals")
	if not signals:
		signals = get_node_or_null("signals")
	call_deferred("_emit_initial_stats")

func _emit_initial_stats() -> void:
	max_health = 100
	if health == 10:
		health = 100
	if signals:
		signals.health_changed.emit(health, max_health)
		signals.stamina_changed.emit(stamina, max_stamina)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.health_changed.emit(health, max_health)
		PlayerSignals.stamina_changed.emit(stamina, max_stamina)

func _process(delta: float) -> void:
	if not _hp_initialized:
		_hp_initialized = true
		if max_health < 100:
			max_health = 100
		if health <= 10 and not is_dead:
			health = 100
		_emit_initial_stats()
	if is_dead:
		return
	if is_sprinting:
		stamina_regen_timer = stamina_regen_delay
		drain_stamina(stamina_drain_sprint * delta)
		if stamina <= 0:
			is_sprinting = false
	else:
		if stamina_regen_timer > 0:
			stamina_regen_timer -= delta
		elif stamina < max_stamina:
			restore_stamina(stamina_regen_rate * delta)

func take_damage(amount: int, source: String = "generic") -> void:
	if is_dead or amount <= 0:
		return
	if max_health < 100:
		max_health = 100
	health = maxi(health - amount, 0)
	if signals:
		signals.health_changed.emit(health, max_health)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.health_changed.emit(health, max_health)
	if health <= 0:
		die(source)

func heal(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	health = mini(health + amount, max_health)
	if signals:
		signals.health_changed.emit(health, max_health)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.health_changed.emit(health, max_health)

func die(source: String = "generic") -> void:
	if is_dead:
		return
	is_dead = true
	health = 0
	if signals:
		signals.player_died.emit()
	if has_node("/root/PlayerSignals"):
		PlayerSignals.player_died.emit()

func reset() -> void:
	is_dead = false
	max_health = 100
	health = 100
	stamina = max_stamina
	stamina_regen_timer = 0.0
	is_sprinting = false
	if signals:
		signals.health_changed.emit(health, max_health)
		signals.stamina_changed.emit(stamina, max_stamina)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.health_changed.emit(health, max_health)
		PlayerSignals.stamina_changed.emit(stamina, max_stamina)

func drain_stamina(amount: float) -> bool:
	if amount <= 0:
		return true
	stamina = maxf(stamina - amount, 0.0)
	stamina_regen_timer = stamina_regen_delay
	if signals:
		signals.stamina_changed.emit(stamina, max_stamina)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.stamina_changed.emit(stamina, max_stamina)
	return stamina > 0

func restore_stamina(amount: float) -> void:
	if amount <= 0:
		return
	stamina = minf(stamina + amount, max_stamina)
	if signals:
		signals.stamina_changed.emit(stamina, max_stamina)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.stamina_changed.emit(stamina, max_stamina)

func has_stamina(amount: float) -> bool:
	return stamina >= amount

func set_sprinting(sprinting: bool) -> void:
	is_sprinting = sprinting and stamina > 0

func get_save_data() -> Dictionary:
	return {
		"health": health,
		"max_health": max_health,
		"stamina": stamina,
		"max_stamina": max_stamina
	}

func load_save_data(data: Dictionary) -> void:
	max_health = maxi(data.get("max_health", 100), 100)
	health = data.get("health", max_health)
	if health == 10:
		health = 100
	max_stamina = data.get("max_stamina", 100.0)
	stamina = data.get("stamina", max_stamina)
	is_dead = health <= 0
	if signals:
		signals.health_changed.emit(health, max_health)
		signals.stamina_changed.emit(stamina, max_stamina)
	if has_node("/root/PlayerSignals"):
		PlayerSignals.health_changed.emit(health, max_health)
		PlayerSignals.stamina_changed.emit(stamina, max_stamina)

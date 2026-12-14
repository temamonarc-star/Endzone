extends RigidBody3D
class_name PickupItemV2
## PickupItem - Physics-based item pickup in the world

signal collected(item_data: Dictionary, count: int)

@export var item_data: Dictionary = {}
@export var item_count: int = 1
@export var pickup_delay: float = 0.5

@onready var mesh: MeshInstance3D = $Mesh
@onready var collision: CollisionShape3D = $Collision
@onready var pickup_area: Area3D = $PickupArea

var preferred_slot: int = -1
var can_pickup: bool = false
var time_spawned: float = 0.0

const ItemDefs = preload("res://modules/world_player_v2/features/data_inventory/item_definitions.gd")

func _ready() -> void:
	time_spawned = Time.get_ticks_msec() / 1000.0
	mass = 1.0
	gravity_scale = 1.0
	linear_damp = 0.5
	angular_damp = 0.5
	collision_layer = 256
	collision_mask = 512
	_update_visual()

func _process(_delta: float) -> void:
	if not can_pickup:
		if (Time.get_ticks_msec() / 1000.0) - time_spawned >= pickup_delay:
			can_pickup = true

func get_interaction_prompt() -> String:
	var item_name = item_data.get("name", "Предмет")
	return "[E] Подобрать %s" % item_name

func get_item_data() -> Dictionary:
	return item_data.duplicate()

func set_item(data: Dictionary, count: int = 1) -> void:
	item_data = data.duplicate()
	item_count = count
	_update_visual()

func _resolve_scene_path() -> String:
	var scene_path: String = item_data.get("scene", "")
	if scene_path != "" and ResourceLoader.exists(scene_path):
		return scene_path
	var id_low: String = (item_data.get("id", "") + " " + item_data.get("name", "")).to_lower()
	if "pistol" in id_low or "пистолет" in id_low:
		return "res://models/pistol/heavy_pistol_physics.tscn"
	if "pickaxe" in id_low or "кирка" in id_low:
		return "res://models/items/player_pickaxe/1/sketchfab_scene.tscn"
	if "axe" in id_low or "топор" in id_low:
		return "res://models/items/player_axe/1/animated_fps_axe.glb"
	if "shovel" in id_low or "лопат" in id_low:
		return "res://models/items/player_shovel/1/sketchfab_scene.tscn"
	return ""

func _update_visual() -> void:
	if not mesh:
		return
	var scene_path := _resolve_scene_path()
	if scene_path != "":
		var custom_scene = load(scene_path)
		if custom_scene:
			for child in mesh.get_children():
				child.queue_free()
			var model_instance = custom_scene.instantiate()
			if model_instance is RigidBody3D:
				model_instance.freeze = true
				model_instance.collision_layer = 0
				model_instance.collision_mask = 0
			_hide_collision_shapes(model_instance)
			model_instance.scale = Vector3(0.55, 0.55, 0.55)
			model_instance.position = Vector3.ZERO
			mesh.add_child(model_instance)
			mesh.mesh = null
			return

	if not mesh.mesh:
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = Vector3(0.28, 0.28, 0.28)
	var mat = StandardMaterial3D.new()
	var category = item_data.get("category", ItemDefs.ItemCategory.NONE)
	match category:
		ItemDefs.ItemCategory.RESOURCE: mat.albedo_color = Color(0.6, 0.5, 0.3)
		ItemDefs.ItemCategory.TOOL: mat.albedo_color = Color(0.7, 0.7, 0.8)
		ItemDefs.ItemCategory.BLOCK: mat.albedo_color = Color(0.55, 0.40, 0.25)
		ItemDefs.ItemCategory.OBJECT: mat.albedo_color = Color(0.8, 0.6, 0.4)
		_: mat.albedo_color = Color.WHITE
	mesh.material_override = mat

func _hide_collision_shapes(node: Node) -> void:
	if node is CollisionShape3D:
		node.disabled = true
		node.visible = false
	elif node is CollisionPolygon3D:
		node.disabled = true
	for child in node.get_children():
		_hide_collision_shapes(child)

func _on_body_entered(body: Node3D) -> void:
	if can_pickup and body.is_in_group("player"):
		_try_collect(body)

func _try_collect(player: Node3D) -> void:
	var hotbar = player.get_node_or_null("Systems/Hotbar")
	var inventory = player.get_node_or_null("Systems/Inventory")
	var remaining = item_count
	if hotbar and preferred_slot >= 0 and remaining > 0:
		if hotbar.get_count_at(preferred_slot) == 0:
			hotbar.set_item_at(preferred_slot, item_data, 1)
			remaining -= 1
	if hotbar and hotbar.has_method("add_item"):
		while remaining > 0:
			if hotbar.add_item(item_data): remaining -= 1
			else: break
	if remaining > 0 and inventory and inventory.has_method("add_item"):
		remaining = inventory.add_item(item_data, remaining)
	var collected_count = item_count - remaining
	if collected_count > 0:
		collected.emit(item_data, collected_count)
		if remaining <= 0: queue_free()
		else: item_count = remaining

static func spawn_pickup(parent: Node, data: Dictionary, count: int, pos: Vector3, velocity: Vector3 = Vector3.ZERO) -> PickupItemV2:
	var scene = load("res://modules/world_player_v2/features/data_pickups/pickup_item.tscn")
	var instance = scene.instantiate() as PickupItemV2
	parent.add_child(instance)
	instance.global_position = pos
	instance.set_item(data, count)
	instance.linear_velocity = velocity if velocity != Vector3.ZERO else Vector3(randf_range(-2, 2), randf_range(2, 4), randf_range(-2, 2))
	return instance

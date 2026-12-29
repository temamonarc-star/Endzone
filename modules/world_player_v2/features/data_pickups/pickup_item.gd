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

func _update_visual() -> void:
	if not mesh:
		return
	for child in mesh.get_children():
		child.queue_free()

	var id_low: String = (str(item_data.get("id", "")) + " " + str(item_data.get("name", ""))).to_lower()

	if "pistol" in id_low or "пистолет" in id_low:
		var custom_scene = load("res://models/pistol/heavy_pistol_physics.tscn")
		if custom_scene:
			var model_instance = custom_scene.instantiate()
			if model_instance is RigidBody3D:
				model_instance.freeze = true
				model_instance.collision_layer = 0
				model_instance.collision_mask = 0
			_hide_collision_shapes(model_instance)
			model_instance.scale = Vector3(0.65, 0.65, 0.65)
			mesh.add_child(model_instance)
			mesh.mesh = null
			return

	if "axe" in id_low or "топор" in id_low:
		mesh.mesh = null
		mesh.add_child(_build_clean_axe_mesh())
		return

	if "pickaxe" in id_low or "кирка" in id_low:
		mesh.mesh = null
		mesh.add_child(_build_clean_pickaxe_mesh())
		return

	if "shovel" in id_low or "лопат" in id_low:
		mesh.mesh = null
		mesh.add_child(_build_clean_shovel_mesh())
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

func _build_clean_axe_mesh() -> Node3D:
	var root := Node3D.new()
	var w_mat := StandardMaterial3D.new(); w_mat.albedo_color = Color(0.52, 0.32, 0.15)
	var s_mat := StandardMaterial3D.new(); s_mat.albedo_color = Color(0.72, 0.75, 0.80); s_mat.metallic = 0.8
	var h := MeshInstance3D.new(); var hm := BoxMesh.new(); hm.size = Vector3(0.05, 0.68, 0.07)
	h.mesh = hm; h.material_override = w_mat; root.add_child(h)
	var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.26, 0.16, 0.035)
	b.mesh = bm; b.position = Vector3(0.10, 0.22, 0); b.material_override = s_mat; root.add_child(b)
	return root

func _build_clean_pickaxe_mesh() -> Node3D:
	var root := Node3D.new()
	var w_mat := StandardMaterial3D.new(); w_mat.albedo_color = Color(0.52, 0.32, 0.15)
	var s_mat := StandardMaterial3D.new(); s_mat.albedo_color = Color(0.72, 0.75, 0.80); s_mat.metallic = 0.8
	var h := MeshInstance3D.new(); var hm := BoxMesh.new(); hm.size = Vector3(0.05, 0.68, 0.05)
	h.mesh = hm; h.material_override = w_mat; root.add_child(h)
	var hd := MeshInstance3D.new(); var hdm := BoxMesh.new(); hdm.size = Vector3(0.48, 0.06, 0.06)
	hd.mesh = hdm; hd.position = Vector3(0, 0.26, 0); hd.material_override = s_mat; root.add_child(hd)
	return root

func _build_clean_shovel_mesh() -> Node3D:
	var root := Node3D.new()
	var w_mat := StandardMaterial3D.new(); w_mat.albedo_color = Color(0.52, 0.32, 0.15)
	var s_mat := StandardMaterial3D.new(); s_mat.albedo_color = Color(0.68, 0.72, 0.78); s_mat.metallic = 0.8
	var h := MeshInstance3D.new(); var hm := CylinderMesh.new(); hm.top_radius = 0.022; hm.bottom_radius = 0.022; hm.height = 0.68
	h.mesh = hm; h.material_override = w_mat; root.add_child(h)
	var sc := MeshInstance3D.new(); var scm := BoxMesh.new(); scm.size = Vector3(0.20, 0.24, 0.025)
	sc.mesh = scm; sc.position = Vector3(0, -0.32, 0); sc.material_override = s_mat; root.add_child(sc)
	return root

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

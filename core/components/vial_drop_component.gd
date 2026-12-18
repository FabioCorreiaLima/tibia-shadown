extends Node
class_name VialDropComponent

@export_range(0, 1) var drop_percent: float = .5
@export var health_component: Node
@export var vial_scene: PackedScene

func _ready():
	(health_component as HealthComponent).died.connect(on_died)

func on_died() -> void:
	# The Faro de Caçador talent makes monsters leave experience more often.
	var adjusted_drop_percent := drop_percent + float(TalentTree.current_bonuses().get("vial_drop", 0.0))

	if randf() > adjusted_drop_percent: return
	if vial_scene == null: return
	if not owner is Node2D: return
	
	var spawn_position = (owner as Node2D).global_position
	var vial_instance = vial_scene.instantiate() as Node2D
	
	var entities_layer = get_tree().get_first_node_in_group('entities_layer')
	entities_layer.add_child(vial_instance)
	vial_instance.global_position = spawn_position

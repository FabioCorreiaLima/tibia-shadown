extends GameData
class_name BossPhaseData

@export var phase_name: String = ""
@export_range(0.0, 1.0, 0.01) var minimum_health_fraction: float = 0.0
@export_range(0.0, 10.0, 0.05) var damage_multiplier: float = 1.0
@export_range(0.0, 10.0, 0.05) var movement_multiplier: float = 1.0
@export var spells: Array[SpellData] = []

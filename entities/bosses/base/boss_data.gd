extends EnemyData
class_name BossData

## Short title shown under the boss name, e.g. "Guardiã da Floresta Sombria".
@export var title: String = ""
## A line or two of lore for the bestiary and the hunter in town.
@export_multiline var lore: String = ""
## Stage where this boss appears, by id from StageRegistry.
@export var stage_id: String = ""
## Draw the boss bigger than ordinary monsters.
@export_range(0.5, 4.0, 0.05) var sprite_scale: float = 1.0
## Colour laid over the sprite, so a monster sheet from the project can be a
## boss of another element (white keeps the sheet's own colours).
@export var sprite_tint: Color = Color.WHITE
@export var portrait: Texture2D
@export var phases: Array[BossPhaseData] = []

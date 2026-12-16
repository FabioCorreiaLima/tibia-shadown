class_name BossRegistry
## Every boss in the game, in the order players meet them.  The hunter in
## town reads this list for the bestiary, and each stage scene points its
## EnemyManager.data_boss at one of these files.

const BOSSES := [
	"res://entities/bosses/data/thorn_matriarch.tres",
	"res://entities/bosses/data/crowned_beholder.tres",
	"res://entities/bosses/data/glacial_colossus.tres",
	"res://entities/bosses/data/ossuary_king.tres",
	"res://entities/bosses/data/mire_hydra.tres",
	"res://entities/bosses/data/bell_gargoyle.tres",
	"res://entities/bosses/data/stained_glass_knight.tres",
	"res://entities/bosses/data/spectral_abbess.tres",
	"res://entities/bosses/data/awakened_statue.tres",
	"res://entities/bosses/data/profane_archbishop.tres",
]


static func all() -> Array[BossData]:
	var bosses: Array[BossData] = []
	for path in BOSSES:
		var data := load(path) as BossData
		if data != null:
			bosses.append(data)
	return bosses


static func stage_title(stage_id: String) -> String:
	for stage in StageRegistry.all():
		if str(stage.get("id", "")) == stage_id:
			return str(stage.get("title", stage_id))
	return stage_id

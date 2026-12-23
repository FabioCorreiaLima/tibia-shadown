class_name BossRegistry
## Every boss in the game, in the order players meet them.  The hunter in
## town reads this list for the bestiary, and each stage scene points its
## EnemyManager.data_boss at one of these files.

const BOSSES := [
	"res://entities/bosses/data/abyssal_behemoth.tres",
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
	"res://entities/bosses/data/dune_scarab.tres",
	"res://entities/bosses/data/armored_crab.tres",
	"res://entities/bosses/data/magma_smith.tres",
	"res://entities/bosses/data/spore_queen.tres",
	"res://entities/bosses/data/storm_griffin.tres",
	"res://entities/bosses/data/ore_golem.tres",
	"res://entities/bosses/data/crystal_spider.tres",
	"res://entities/bosses/data/ash_phoenix.tres",
	"res://entities/bosses/data/crimson_archmage.tres",
	"res://entities/bosses/data/temple_prophet.tres",
	"res://entities/bosses/data/vampire_lord.tres",
	"res://entities/bosses/data/dwarf_king.tres",
	"res://entities/bosses/data/orc_chief.tres",
	"res://entities/bosses/data/flesh_warlock.tres",
	"res://entities/bosses/data/drowned_king.tres",
]


static func all() -> Array[BossData]:
	var bosses: Array[BossData] = []
	for path in BOSSES:
		var data := load(path) as BossData
		if data != null:
			bosses.append(data)
	return bosses


## The boss with this id, or null.
static func find(boss_id: String) -> BossData:
	var path := "res://entities/bosses/data/%s.tres" % boss_id
	return load(path) as BossData if path in BOSSES else null


## The boss that ends this stage, or null.
static func for_stage(stage: Dictionary) -> BossData:
	for boss in all():
		if boss.stage_id == str(stage.get("id", "")):
			return boss
	return null


static func stage_title(stage_id: String) -> String:
	for stage in StageRegistry.all():
		if str(stage.get("id", "")) == stage_id:
			return str(stage.get("title", stage_id))
	return stage_id

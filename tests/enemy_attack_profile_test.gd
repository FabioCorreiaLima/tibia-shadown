extends SceneTree
## Each monster family attacks with the same numbers it had before the attack
## rules moved from AnimatedEnemy into EnemyAttackProfile, and the newer
## families keep theirs. Each row of the table: family, small, range, cooldown,
## sprite height, then (mode, impact frame) for a player 20, 48, 49 and 100
## pixels away.
# Run: godot --headless --path . --script res://tests/enemy_attack_profile_test.gd

const DISTANCES := [20.0, 48.0, 49.0, 100.0]
const BEFORE := [
	["bushmage", false, 66.0, 1.2, -6.0, "vine", 3, "vine", 3, "vine", 3, "vine", 3],
	["bushmage", true, 66.0, 1.2, -6.0, "vine", 3, "vine", 3, "vine", 3, "vine", 3],
	["bushsniper", false, 200.0, 2.0, -18.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["bushsniper", true, 200.0, 2.0, -18.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["electricsprite", false, 240.0, 2.5, -25.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["electricsprite", true, 240.0, 2.5, -25.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["firesprite", false, 220.0, 2.0, -25.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["firesprite", true, 220.0, 2.0, -25.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["poisonslime", false, 170.0, 2.2, -19.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["poisonslime", true, 150.0, 2.6, -19.0, "projectile", 14, "projectile", 14, "projectile", 14, "projectile", 14],
	["skeleton", false, 36.0, 1.8, -17.0, "melee", 6, "melee", 6, "melee", 6, "melee", 6],
	["skeleton", true, 36.0, 1.8, -17.0, "melee", 6, "melee", 6, "melee", 6, "melee", 6],
	["bossenemy", false, 120.0, 1.5, -25.0, "melee", 4, "melee", 4, "projectile", 7, "projectile", 7],
	["bossenemy", true, 120.0, 1.5, -25.0, "melee", 4, "melee", 4, "projectile", 7, "projectile", 7],
	["darkmage", false, 190.0, 2.4, -28.0, "projectile", 8, "projectile", 8, "projectile", 8, "projectile", 8],
	["skeletonmage", false, 200.0, 2.2, -21.0, "projectile", 6, "projectile", 6, "projectile", 6, "projectile", 6],
	["cultist", false, 170.0, 2.6, -11.0, "projectile", 7, "projectile", 7, "projectile", 7, "projectile", 7],
	["cursedcultist", false, 170.0, 2.6, -11.0, "projectile", 7, "projectile", 7, "projectile", 7, "projectile", 7],
	["vampire", false, 38.0, 1.6, -14.0, "melee", 7, "melee", 7, "melee", 7, "melee", 7],
	["vampirenoble", false, 150.0, 2.0, -14.0, "melee", 7, "melee", 7, "projectile", 7, "projectile", 7],
	["shadowwolf", false, 40.0, 1.5, -24.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["skeletonwarrior", false, 40.0, 1.7, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["hornedskeleton", false, 42.0, 1.8, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["skeletonarcher", false, 210.0, 2.2, -20.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["lich", false, 200.0, 2.4, -24.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["shadowmantis", false, 46.0, 1.8, -26.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["reapermage", false, 200.0, 2.4, -20.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["bonedragon", false, 170.0, 2.6, -31.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["shadowdragon", false, 170.0, 2.6, -31.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["frostbear", false, 44.0, 1.7, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["frostshaman", false, 190.0, 2.3, -20.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["frostrider", false, 160.0, 2.6, -23.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["orcwarrior", false, 44.0, 1.7, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["orcarcher", false, 210.0, 2.2, -20.0, "projectile", 5, "projectile", 5, "projectile", 5, "projectile", 5],
	["orcshaman", false, 190.0, 2.3, -20.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["fireorcknight", false, 46.0, 1.7, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["fireorcshaman", false, 190.0, 2.4, -20.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["dwarfsoldier", false, 42.0, 1.6, -18.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["dwarfwarrior", false, 42.0, 1.8, -18.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["forgedwarf", false, 44.0, 1.9, -19.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["lavabehemoth", false, 50.0, 2.0, -25.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["abyssdemon", false, 50.0, 1.8, -25.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["dwarfgeomancer", false, 190.0, 2.3, -18.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["elfraider", false, 44.0, 1.6, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["frostelf", false, 44.0, 1.6, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["frostlancer", false, 56.0, 1.9, -22.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["giantant", false, 40.0, 1.5, -19.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["bubbleslime", false, 160.0, 2.3, -19.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["bloodslime", false, 170.0, 2.4, -21.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["knightslime", false, 42.0, 1.8, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["stonegolem", false, 46.0, 2.0, -22.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["jackal", false, 40.0, 1.4, -19.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["shadowjackal", false, 42.0, 1.5, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["fishman", false, 50.0, 1.6, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["coralcrab", false, 42.0, 1.8, -18.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["tidepriestess", false, 190.0, 2.3, -20.0, "projectile", 4, "projectile", 4, "projectile", 4, "projectile", 4],
	["hammerhead", false, 52.0, 2.0, -23.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["abyssshark", false, 46.0, 1.6, -20.0, "melee", 4, "melee", 4, "melee", 4, "melee", 4],
	["other", false, 0.0, 1.0, -25.0, "projectile", 0, "projectile", 0, "projectile", 0, "projectile", 0],
	["other", true, 0.0, 1.0, -25.0, "projectile", 0, "projectile", 0, "projectile", 0, "projectile", 0],
]

var failures := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	for row in BEFORE:
		var p := EnemyAttackProfile.for_family(row[0], row[1])
		var who := "%s%s" % [row[0], " pequeno" if row[1] else ""]
		_check(is_equal_approx(p.attack_range, row[2]), who + ": alcance")
		_check(is_equal_approx(p.cooldown, row[3]), who + ": intervalo")
		_check(is_equal_approx(p.sprite_y, row[4]), who + ": altura do sprite")
		for i in DISTANCES.size():
			var mode := p.mode_for(DISTANCES[i])
			_check(mode == row[5 + i * 2], "%s: tipo de ataque a %d" % [who, DISTANCES[i]])
			_check(p.impact_frame(mode) == row[6 + i * 2], "%s: quadro do golpe a %d" % [who, DISTANCES[i]])

	# Attack decision: in reach and with the cooldown over.
	var skeleton := EnemyAttackProfile.for_family("skeleton", false)
	_check(skeleton.wants_to_attack(36.0, 0.0), "ataca no limite do alcance")
	_check(not skeleton.wants_to_attack(36.5, 0.0), "não ataca fora do alcance")
	_check(not skeleton.wants_to_attack(10.0, 0.1), "espera o intervalo")

	# Animations: the boss casts from afar, small monsters use their own set.
	var boss := EnemyAttackProfile.for_family("bossenemy", false)
	_check(boss.attack_animation("projectile", "left") == "castleft", "chefe lança de longe")
	_check(boss.attack_animation("melee", "up") == "attackup", "chefe golpeia de perto")
	_check(EnemyAttackProfile.for_family("poisonslime", true).attack_animation("projectile", "down") == "smallattackdown", "slime pequeno")

	# Shots: fire and electric sprites fire three, the rest one.
	var aim := Vector2.RIGHT
	_check(EnemyAttackProfile.for_family("firesprite", false).shot_directions(aim).size() == 3, "fogo solta 3")
	_check(EnemyAttackProfile.for_family("electricsprite", false).shot_directions(aim).size() == 3, "raio solta 3")
	_check(EnemyAttackProfile.for_family("bushsniper", false).shot_directions(aim).size() == 1, "arqueiro solta 1")
	var fire_dirs := EnemyAttackProfile.for_family("firesprite", false).shot_directions(aim)
	_check(fire_dirs[0] == aim and is_equal_approx(fire_dirs[1].angle(), -0.24), "o primeiro tiro vai na mira")

	# Projectile animations keep their frame counts and are built once.
	var counts := {"bushsniper": 1, "electricsprite": 8, "firesprite": 8, "poisonslime": 1, "bossenemy": 5, "darkmage": 8, "skeletonmage": 8, "cultist": 8, "cursedcultist": 8, "vampirenoble": 8, "reapermage": 8, "bonedragon": 8, "shadowdragon": 8, "skeletonarcher": 1, "lich": 8, "frostshaman": 8, "frostrider": 8, "orcarcher": 1, "orcshaman": 8, "fireorcshaman": 8, "dwarfgeomancer": 8, "bubbleslime": 8, "bloodslime": 8, "tidepriestess": 8}
	for fam in counts:
		var frames := EnemyAttackProfile.for_family(fam, false).projectile_frames()
		_check(frames.get_frame_count("projectile") == counts[fam], fam + ": quadros do projétil")
	_check(EnemyAttackProfile.for_family("firesprite", false).projectile_frames() == EnemyAttackProfile.for_family("firesprite", true).projectile_frames(), "animação do projétil reaproveitada")

	_check(EnemyAttackProfile.for_family("bushsniper", false).projectile_turns(), "a flecha aponta para onde voa")
	_check(not EnemyAttackProfile.for_family("poisonslime", false).projectile_turns(), "a bola de veneno não gira")

	if failures == 0:
		print("ENEMY_ATTACK_PROFILE_TEST_PASSED")
	quit(0 if failures == 0 else 1)

class_name FrostMind
extends RefCounted


const MIMIC := 12
const WRECK := 13
const LAUNCHER := 14
const RUNNER := 15


static func make(enemy: KineticEnemy) -> AlteredMind:
	match enemy.enemy_type:
		MIMIC:
			return MimicMind.new(enemy)
		WRECK:
			return WreckMind.new(enemy)
		LAUNCHER:
			return RackMind.new(enemy)
		RUNNER:
			return FugitiveMind.new(enemy)
	return null


static func is_frost(type: int) -> bool:
	return type >= MIMIC


static func is_bug(type: int) -> bool:
	return type == WRECK or type == LAUNCHER or type == RUNNER

extends RefCounted
class_name Attribs

enum WeightClass {
	LIGHT,
	MEDIUM,
	HEAVY
}

const WEIGHT_MULTIPLIERS: Dictionary = {
	WeightClass.LIGHT: 85197,   # 1,3
	WeightClass.MEDIUM: 65536,  # 1,0
	WeightClass.HEAVY: 52429    # 0,8
}

enum StateEnum {
	GROUNDED,
	AIRBORNE,
	DODGE,
	ATTACK,
	SHIELDING,
	HITSTUN,
	BLOCKSTUN,
}

enum GroundState {
	IDLE,
	WALKING,
	CROUCHING,
	DECELERATING
}

enum AirState {
	JUMPING,
	FALLING
}

enum DodgeState {
	SPOTDODGING,
	DODGING
}

enum AttackState {
	NEUTRAL_GROUND,
	SIDE_GROUND,
	UP_GROUND,
	DOWN_GROUND,
	NAIR,
	FAIR,
	BAIR,
	DAIR,
	NEUTRAL_SPECIAL,
	SIDE_SPECIAL,
	UP_SPECIAL,
	DOWN_SPECIAL
}

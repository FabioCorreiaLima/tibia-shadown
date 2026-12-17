class_name Groups
extends RefCounted
## Scene group names in one place. A typo here is a parse error instead of a
## lookup that silently finds nothing.

const PLAYER := &"player"
const ENEMY := &"enemy"
const BOSS := &"boss"
const ENTITIES_LAYER := &"entities_layer"
const FOREGROUND_LAYER := &"foreground_layer"
const STAGE_CHARGE := &"stage_charge"
const ARENA_TIME_MANAGER := &"arena_time_manager"
const EXPERIENCE_MANAGER := &"experience_manager"

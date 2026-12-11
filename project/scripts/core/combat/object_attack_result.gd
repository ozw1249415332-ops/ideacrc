class_name ObjectAttackResult
extends RefCounted

## 攻击场景可破坏物件（古松大树 / 烈火油坛 / 演武木架）或石墙的预测与结算模型（纯逻辑层）。

const TARGET_KIND_PROP: String = "prop"
const TARGET_KIND_WALL: String = "wall"

var target_kind: String = TARGET_KIND_PROP
var target_coord: Vector2i = Vector2i.ZERO
var target_name: String = ""
var skill_name: String = ""
var strike_direction: int = 0

var damage: int = 0
var hp_before: int = 0
var hp_after: int = 0
var will_destroy: bool = false

var destroy_effect_kind: String = ""
var destroy_summary: String = ""

## 破坏后触发的连带受影响单位列表：[{unit: UnitData, damage: int, guard_damage: int, stun_turns: int, is_lethal: bool, reason: String}]
var affected_units: Array[Dictionary] = []
var effect_coords: Array[Vector2i] = []

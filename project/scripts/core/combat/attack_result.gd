class_name AttackResult
extends RefCounted

## 单次攻击的预测与结算结果数据模型（纯逻辑层）。

var attacker_id: String = ""
var defender_id: String = ""
var skill_name: String = ""

var aspect_key: String = "front"
var aspect_label: String = "正面招架"
var aspect_color: Color = Color.WHITE

var height_diff: int = 0
var elevation_multiplier: float = 1.0
var elevation_label: String = "平势"

var base_damage: int = 0
var final_damage: int = 0
var total_damage: int = 0
var guard_damage: int = 0
var guard_before: int = 0
var guard_after: int = 0
var triggers_guard_break: bool = false
var ct_delay_applied: float = 0.0
var displacement: DisplacementResult = null
var is_lethal: bool = false

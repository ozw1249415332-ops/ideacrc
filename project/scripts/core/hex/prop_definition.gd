class_name PropDefinition
extends RefCounted

## 场景可破坏物件定义模型（纯逻辑层），由 data/props/props.json 驱动加载。

const EFFECT_TOPPLE_CRUSH: String = "topple_crush"
const EFFECT_EXPLODE_AOE: String = "explode_aoe"
const EFFECT_SHATTER_CLEAR: String = "shatter_clear"

var id: String = ""
var display_name: String = ""
var description: String = ""
var max_hp: int = 30
var blocks_movement: bool = true
var blocks_los: bool = false
var blocks_knockback: bool = true
var vault_height_bonus: int = 1
var on_destroy_effect: String = EFFECT_SHATTER_CLEAR
var effect_damage: int = 0
var effect_guard_damage: int = 0
var effect_stun_turns: int = 0
var effect_radius: int = 0
var primary_color: Color = Color(0.5, 0.5, 0.5)
var accent_color: Color = Color(0.8, 0.7, 0.4)
var texture_path: String = ""
var visual_style: String = ""
var sprite_height: float = 1.65


static func from_dict(prop_id: String, raw: Dictionary) -> PropDefinition:
	var def: PropDefinition = PropDefinition.new()
	def.id = prop_id
	def.display_name = String(raw.get("display_name", prop_id))
	def.description = String(raw.get("description", ""))
	def.max_hp = maxi(1, int(raw.get("max_hp", 30)))
	def.blocks_movement = bool(raw.get("blocks_movement", true))
	def.blocks_los = bool(raw.get("blocks_los", false))
	def.blocks_knockback = bool(raw.get("blocks_knockback", true))
	def.vault_height_bonus = maxi(0, int(raw.get("vault_height_bonus", 1)))
	def.on_destroy_effect = String(raw.get("on_destroy_effect", EFFECT_SHATTER_CLEAR))
	def.effect_damage = maxi(0, int(raw.get("effect_damage", 0)))
	def.effect_guard_damage = maxi(0, int(raw.get("effect_guard_damage", 0)))
	def.effect_stun_turns = maxi(0, int(raw.get("effect_stun_turns", 0)))
	def.effect_radius = maxi(0, int(raw.get("effect_radius", 0)))
	def.primary_color = Color.html(String(raw.get("primary_color", "#666666")))
	def.accent_color = Color.html(String(raw.get("accent_color", "#ccaa66")))
	def.texture_path = String(raw.get("texture_path", ""))
	def.visual_style = String(raw.get("visual_style", prop_id))
	def.sprite_height = float(raw.get("sprite_height", 1.65))
	return def

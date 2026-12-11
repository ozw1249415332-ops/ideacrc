class_name SkillData
extends RefCounted

## 外功招式数据模型（纯逻辑层），由 data/skills/*.json 驱动加载。
## 已预留击退/拉拽字段供 Step 4 无缝复用。

var id: String = ""
var display_name: String = ""
var description: String = ""
var icon_path: String = ""
var min_range: int = 1
var max_range: int = 1
var max_height_diff: int = 2
var power_multiplier: float = 1.0
var guard_damage_bonus: int = 0
var requires_los: bool = false
var knockback_distance: int = 0
var pull_distance: int = 0


static func from_dict(skill_id: String, raw: Dictionary) -> SkillData:
	var skill: SkillData = SkillData.new()
	skill.id = skill_id
	skill.display_name = String(raw.get("display_name", skill_id))
	skill.description = String(raw.get("description", ""))
	skill.icon_path = String(raw.get("icon_path", ""))
	skill.min_range = maxi(1, int(raw.get("min_range", 1)))
	skill.max_range = maxi(skill.min_range, int(raw.get("max_range", 1)))
	skill.max_height_diff = maxi(0, int(raw.get("max_height_diff", 2)))
	skill.power_multiplier = float(raw.get("power_multiplier", 1.0))
	skill.guard_damage_bonus = int(raw.get("guard_damage_bonus", 0))
	skill.requires_los = bool(raw.get("requires_los", false))
	skill.knockback_distance = int(raw.get("knockback_distance", 0))
	skill.pull_distance = int(raw.get("pull_distance", 0))
	return skill


static func load_skills_from_json(file_path: String) -> Dictionary:
	var result: Dictionary = {}
	if not FileAccess.file_exists(file_path):
		push_error("SkillData: 招式数据文件不存在: %s" % file_path)
		return result

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("SkillData: 打开招式文件失败: %s" % file_path)
		return result

	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_error("SkillData: JSON 解析失败 (%s): %s" % [file_path, json.get_error_message()])
		return result

	var root: Dictionary = json.data as Dictionary
	var raw_skills: Variant = root.get("skills", {})
	if raw_skills is Dictionary:
		var s_dict: Dictionary = raw_skills as Dictionary
		for key: Variant in s_dict.keys():
			var s_id: String = String(key)
			if s_dict[key] is Dictionary:
				result[s_id] = SkillData.from_dict(s_id, s_dict[key] as Dictionary)
	return result

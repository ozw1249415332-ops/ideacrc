class_name InnerArtData
extends RefCounted

## 内功心法静态配置模型（纯逻辑层），由 data/inner_arts/*.json 驱动加载。
## 每门内功均可装入主位或辅位，并预留 prerequisites 前置修习路径与 unlock_tier 成长层级字段。

var id: String = ""
var display_name: String = ""
var school: String = ""
var tagline: String = ""
var description: String = ""
var unlock_tier: int = 1
var prerequisites: Array[String] = []
var theme_color: Color = Color(0.7, 0.7, 0.7)
var icon_path: String = ""

var sub_effects: Dictionary = {}
var main_effects: Dictionary = {}


static func from_dict(art_id: String, raw: Dictionary) -> InnerArtData:
	var art: InnerArtData = InnerArtData.new()
	art.id = art_id
	art.display_name = String(raw.get("display_name", art_id))
	art.school = String(raw.get("school", ""))
	art.tagline = String(raw.get("tagline", ""))
	art.description = String(raw.get("description", ""))
	art.unlock_tier = maxi(1, int(raw.get("unlock_tier", 1)))
	art.theme_color = Color.html(String(raw.get("theme_color", "#b8b8b8")))
	art.icon_path = String(raw.get("icon_path", ""))

	var raw_prereqs: Variant = raw.get("prerequisites", [])
	if raw_prereqs is Array:
		var p_arr: Array = raw_prereqs as Array
		for p: Variant in p_arr:
			art.prerequisites.append(String(p))

	var raw_sub: Variant = raw.get("sub_effects", {})
	if raw_sub is Dictionary:
		art.sub_effects = (raw_sub as Dictionary).duplicate(true)

	var raw_main: Variant = raw.get("main_effects", {})
	if raw_main is Dictionary:
		art.main_effects = (raw_main as Dictionary).duplicate(true)

	return art


static func load_from_json(file_path: String) -> Dictionary:
	var result: Dictionary = {}
	if not FileAccess.file_exists(file_path):
		push_error("InnerArtData: 内功配置文件不存在: %s" % file_path)
		return result

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("InnerArtData: 打开内功文件失败: %s" % file_path)
		return result

	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_error("InnerArtData: JSON 解析失败 (%s): %s" % [file_path, json.get_error_message()])
		return result

	var root: Dictionary = json.data as Dictionary
	var raw_arts: Variant = root.get("inner_arts", {})
	if raw_arts is Dictionary:
		var arts_dict: Dictionary = raw_arts as Dictionary
		for key: Variant in arts_dict.keys():
			var a_id: String = String(key)
			if arts_dict[key] is Dictionary:
				result[a_id] = InnerArtData.from_dict(a_id, arts_dict[key] as Dictionary)
	return result


func get_slot_effects(is_main: bool) -> Dictionary:
	return main_effects if is_main else sub_effects


func get_slot_summary(is_main: bool) -> String:
	var eff: Dictionary = get_slot_effects(is_main)
	return String(eff.get("summary", "无"))


func get_exclusive_name() -> String:
	return String(main_effects.get("exclusive_name", ""))


func get_exclusive_description() -> String:
	return String(main_effects.get("exclusive_description", ""))

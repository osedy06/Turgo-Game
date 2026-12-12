class_name ProgressManager
extends RefCounted

const SAVE_PATH := "user://turbo_chaos_progress.json"

const PARKOUR_CAMPAIGN: Array[Dictionary] = [
	{"id": "desierto", "order": 1, "name": "🏜️ 1. Cañón del Desierto"},
	{"id": "forestal", "order": 2, "name": "🏔️ 2. Cordillera Montaña"},
	{"id": "hielo", "order": 3, "name": "❄️ 3. Reino de Hielo"},
	{"id": "lava", "order": 4, "name": "🌋 4. Cumbre Volcánica"},
	{"id": "agua", "order": 5, "name": "🌊 5. Arrecife Acuático"},
	{"id": "espacio", "order": 6, "name": "🌌 6. Sector Espacial"},
]

var unlocked_worlds: Array[String] = ["desierto"]
var completed_worlds: Array[String] = []


func _init() -> void:
	load_progress()


func load_progress() -> void:
	unlocked_worlds = ["desierto"]
	completed_worlds = []
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if d.has("unlocked") and d["unlocked"] is Array:
			for u in d["unlocked"]:
				var s := str(u)
				if not unlocked_worlds.has(s):
					unlocked_worlds.append(s)
		if d.has("completed") and d["completed"] is Array:
			for c in d["completed"]:
				var s := str(c)
				if not completed_worlds.has(s):
					completed_worlds.append(s)


func save_progress() -> void:
	var data := {
		"unlocked": unlocked_worlds,
		"completed": completed_worlds,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()


func is_campaign_world(theme_id: String) -> bool:
	for w in PARKOUR_CAMPAIGN:
		if str(w["id"]) == theme_id:
			return true
	return false


func is_world_unlocked(theme_id: String) -> bool:
	if unlocked_worlds.has(theme_id):
		return true
	# Bonus non-campaign worlds unlock once all 6 campaign worlds are beaten!
	if not is_campaign_world(theme_id):
		return get_completed_campaign_count() >= PARKOUR_CAMPAIGN.size()
	return false


func is_world_completed(theme_id: String) -> bool:
	return completed_worlds.has(theme_id)


func get_completed_campaign_count() -> int:
	var cnt := 0
	for w in PARKOUR_CAMPAIGN:
		if completed_worlds.has(str(w["id"])):
			cnt += 1
	return cnt


func get_world_title(theme_id: String) -> String:
	for w in PARKOUR_CAMPAIGN:
		if str(w["id"]) == theme_id:
			return str(w["name"])
	return theme_id.capitalize()


func get_required_world_label(theme_id: String) -> String:
	for i in range(PARKOUR_CAMPAIGN.size()):
		if str(PARKOUR_CAMPAIGN[i]["id"]) == theme_id:
			if i == 0:
				return ""
			return str(PARKOUR_CAMPAIGN[i - 1]["name"])
	return "🌌 6. Sector Espacial"


func get_next_world_id(theme_id: String) -> String:
	for i in range(PARKOUR_CAMPAIGN.size() - 1):
		if str(PARKOUR_CAMPAIGN[i]["id"]) == theme_id:
			return str(PARKOUR_CAMPAIGN[i + 1]["id"])
	return ""


func complete_world(theme_id: String) -> String:
	# Marks world beaten by the team & unlocks the next world in the Parkour Campaign!
	if not completed_worlds.has(theme_id):
		completed_worlds.append(theme_id)
	if not unlocked_worlds.has(theme_id):
		unlocked_worlds.append(theme_id)

	var newly_unlocked := ""
	var next_id := get_next_world_id(theme_id)
	if next_id != "" and not unlocked_worlds.has(next_id):
		unlocked_worlds.append(next_id)
		newly_unlocked = next_id
	elif get_completed_campaign_count() >= PARKOUR_CAMPAIGN.size():
		# Beat all 6 campaign worlds -> unlock all bonus worlds for Parkour!
		for bonus_id: String in ["cielo", "nieve", "hierba", "futurista"]:
			if not unlocked_worlds.has(bonus_id):
				unlocked_worlds.append(bonus_id)
	save_progress()
	return newly_unlocked


func get_highest_unlocked_campaign_world() -> String:
	var best := "desierto"
	for w in PARKOUR_CAMPAIGN:
		var wid: String = str(w["id"])
		if unlocked_worlds.has(wid):
			best = wid
	return best

extends RefCounted
## Stable IDs are used in the save, the ferry ledger, and witnessed dialogue.
const TITLES := {
	&"river_lamp":"借灯清台", &"river_echo":"双灯应拍",
	&"water_flag":"看旗识浪", &"fog_escort":"三灯引舟",
}
const CONDITIONS := {
	&"river_lamp":"在河边看棚打落两盏悬灯，为看客清出过道",
	&"river_echo":"在回声灯谱先打落近灯，再踩拍或用亮石打落远灯",
	&"water_flag":"在金山下水台和上水台各认出一次正用水旗演浪的旗手",
	&"fog_escort":"扶正三盏船灯，陪雾里的船家走完最后一弯",
}

static func restore(value: Variant) -> PackedStringArray:
	var found := PackedStringArray()
	if value is PackedStringArray or value is Array:
		for key in value:
			if key is String or key is StringName:
				var id := StringName(key)
				if TITLES.has(id) and not found.has(String(id)):
					found.append(String(id))
	return found

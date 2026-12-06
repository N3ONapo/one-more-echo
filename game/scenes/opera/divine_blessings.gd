extends RefCounted
## Blessings stay on the bill for the tour. Each granted effect readies anew in combat.

const IDS: Array[StringName] = [&"flute", &"fire_wheels", &"brocade", &"thunder"]
const NAMES := {
	&"flute": "韩湘子 · 箫引", &"fire_wheels": "哪吒 · 风火步",
	&"brocade": "织女 · 云锦", &"thunder": "雷公 · 雷鼓",
}
const EFFECTS := {
	&"flute": "每出首次合拍补石，第二个空格也装亮石",
	&"fire_wheels": "每出首次战斗闪避，冷却缩到 0.24 秒",
	&"brocade": "每出替你挡一击，可与护心绸各挡一次",
	&"thunder": "每出首次失拍的末石命中，也算合拍",
}
const WIND_COOLDOWN := 0.24

static func draw_offers(seed_value: int, act: int, owned: Array[StringName]) -> Array[StringName]:
	var pool: Array[StringName] = []
	for id in IDS:
		if id not in owned:
			pool.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ (0x4c41 * (act + 1))
	var drawn: Array[StringName] = []
	for i in mini(2, pool.size()):
		var index := rng.randi_range(0, pool.size()-1)
		drawn.append(pool[index])
		pool.remove_at(index)
	return drawn

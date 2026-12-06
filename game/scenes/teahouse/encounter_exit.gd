extends Sprite3D
## Plays in the room after the defeated collision body has already gone.
const SHEET := preload("res://art/teahouse/actors/encounter_exits.png")
const ROWS := {
	"paper_walker":0, "matchmaker":1, "paper_rider":2, "lantern_bearer":3,
	"tide_carp":4, "wave_open":5, "wave_closed":5, "sleeve_puppet":6, "drum_warden":7
}
const TIMES := [0.0, 0.065, 0.14, 0.21, 0.30, 0.41]
const END := 0.59
var age := 0.0
var row := 0

static func play(pic: Sprite3D, holder: Node3D) -> void:
	var key := pic.texture.resource_path.get_file().get_basename()
	if not ROWS.has(key): return
	var anim = new()
	anim.texture = SHEET
	anim.hframes = TIMES.size()
	anim.vframes = 8
	anim.row = ROWS[key]
	anim.frame_coords = Vector2i(0,anim.row)
	anim.pixel_size = pic.pixel_size
	anim.flip_h = pic.flip_h
	anim.billboard = pic.billboard
	anim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	anim.shaded = false
	anim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(anim)
	anim.global_transform = pic.global_transform

func _process(delta: float) -> void:
	var host := get_tree().current_scene
	if host and "mode" in host and host.mode in ["paused","dialogue","ledger","tour_map","route_map"]:
		return
	age += delta
	if age >= END:
		queue_free()
		return
	var pose := 0
	for i in range(1,TIMES.size()):
		if age < TIMES[i]: break
		pose = i
	frame_coords = Vector2i(pose,row)
	# Let the last scrap or ripple settle before lifting it off the stage.
	if age > TIMES[-1]:
		modulate.a = 1.0 - smoothstep(TIMES[-1], END, age)

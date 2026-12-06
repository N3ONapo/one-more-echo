extends Node3D
## Playable sets for the river-town route. All distances are in metres, with the floor at y=0.

const SET := "res://art/campaign/sets/"
const BANK := "res://art/river_pavilion/"
const TEA := "res://art/teahouse/world/"
const SURFACE := preload("res://art/teahouse/world/pixel_surface.gdshader")
const FLOOR_LIGHT := preload("res://art/campaign/sets/room_floor.gdshader")
const RiverDirector := preload("res://scenes/campaign/river_director.gd")
const INTERIOR_LIGHT := {&"wardrobe":1, &"riverside":2, &"backstage":3, &"drum":4, &"stage":5}
const RED := "#bf716a"
const WOOD := "#ac8278"
const DARK := "#785e72"
const TEAL := "#769e9e"
const BRASS := "#edc48c"
const TILE := "#8687a7"
const PAPER := "#eedcc6"
const STONE := "#b9b0ba"
# Wooden or wicker footprint (width, height, depth) and empty rows below its feet, in pixels.
const GROUND_PROPS := {
	BANK+"tea_table.png": Vector4(54,28,16,0),
	BANK+"low_stool.png": Vector4(21,14,12,0),
	SET+"dressing_table.png": Vector4(60,20,15,0),
	SET+"creels.png": Vector4(47,19,14,3),
}
const SUPPLY_POINTS := {
	&"tea_stop": Vector3(-1.6, 0.86, -1.65),
	&"backstage": Vector3(2.65, 0.0, -6.6),
	&"drum": Vector3(2.15, 0.0, -4.85),
}

var _variant := 0
var _lantern_side := -1.0
var _lantern_offset := 0.0
var _materials := {}
var _textures := {}
var _exit_points := {}
var _gates: Array[Node3D] = []
var _locks: Array[CollisionShape3D] = []
var _bridge: AnimatableBody3D
var _bridge_barrier: CollisionShape3D
var _gate_motion: Tween
var _open := false
var _floor_materials: Dictionary[ShaderMaterial, ShaderMaterial] = {}
var _room_light := 0

func configure(room: StringName, variant: int, elite_room: StringName = &"backstage", river_score_id := "alternate", river_route := "quay") -> void:
	_variant = posmod(variant, 97)
	_lantern_side = -1.0 if posmod(variant, 2)==0 else 1.0
	_lantern_offset = 0.22*posmod(variant, 3)
	_room_light = INTERIOR_LIGHT.get(room, 0)
	for material: ShaderMaterial in _floor_materials.values():
		material.set_shader_parameter("room_light", _room_light)
	_horizon(room)
	# A continuous outer boundary also seals the reverse side of each entrance
	if room == &"stage":
		_theatre_deck()
	else:
		_obstacle(Vector3(-7.65, 2.25, -1.55), Vector3(0.7, 4.5, 19.5))
		_obstacle(Vector3(7.65, 2.25, -1.55), Vector3(0.7, 4.5, 19.5))
		_obstacle(Vector3(0, 2.25, 7.8), Vector3(15.4, 4.5, 0.6))
		_obstacle(Vector3(0, 2.25, -10.7), Vector3(15.4, 4.5, 0.6))
	if room == &"drum":
		_deck(0.38, 14.04, "set_planks", "#f5e1dd")
	elif room == &"riverside":
		_river_dock(river_route)
	elif room == &"market":
		_deck(-1.55, 19.5, "set_market_paving", "#fbf4ef")
	elif room != &"stage":
		var stone := room in [&"wardrobe", &"backstage"]
		_deck(-1.55, 19.5, "flagstones" if stone else "set_planks", "#f0e2d9" if stone else "#faf0dc")
	match room:
		&"market": _market()
		&"wardrobe": _wardrobe()
		&"riverside": _riverside(river_score_id)
		&"tea_stop": _tea_stop()
		&"backstage": _backstage()
		&"drum": _drum_tower()
		&"stage": _theatre()
		&"ferry": _ferry()
	if room == &"market":
		_gate(&"wardrobe", -3.8, "gate_wardrobe", "prize_echo")
		_gate(&"riverside", 3.8, "gate_riverside", "prize_shoe")
		_fence_across([-3.8, 3.8], -8.95, 1.33)
	elif room == &"wardrobe" or room == &"riverside":
		_gate(&"tea_stop", -2.55, "gate_tea_stop", "prize_tea")
		_gate(elite_room, 2.55, "to_tower" if elite_room == &"drum" else "to_backstage", "prize_case")
		_fence_across([-2.55, 2.55], -8.95, 1.33)
	elif room == &"drum":
		_exit_points[&"main"] = Vector3(0, 0, -8.4)
		_fence_across([0.0], -6.68, 1.52)
	else:
		var signs := {&"stage":"to_ferry", &"ferry":"to_town"}
		_gate(&"main", 0.0, signs.get(room, "to_stage"))
		_fence_across([0.0], -8.95, 1.33)
	# Silhouettes on the shore also frame the return view
	_sprite(BANK+"riverside_houses.png", Vector3(-13, 0.65, 19), 0.10, PI)
	_sprite(BANK+"willow.png", Vector3(14, 2.6, 17), 0.062, PI)

func get_exit_points() -> Dictionary:
	var points := {}
	for key in _exit_points:
		points[key] = to_global(_exit_points[key])
	return points

func set_exits_open(value: bool) -> void:
	if value == _open:
		return
	_open = value
	for lock in _locks:
		lock.set_deferred("disabled", value)
	if _gate_motion and _gate_motion.is_valid():
		_gate_motion.kill()
	_gate_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for gate in _gates:
		var angle := float(gate.get_meta("swing")) * (1.43 if value else 0.0)
		_gate_motion.tween_property(gate, "rotation:y", angle, 0.42)
	if _bridge:
		_bridge_barrier.set_deferred("disabled", false)
		_gate_motion.tween_property(_bridge, "rotation:x", 0.0 if value else 1.23, 0.78)
		if value:
			_gate_motion.chain().tween_callback(_bridge_barrier.set_deferred.bind("disabled", true))

func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]

func _material(tint: String, pattern: String = "") -> ShaderMaterial:
	var key := tint + pattern
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("pigment", Color(tint))
		if not pattern.is_empty():
			var directory := SET if pattern.begins_with("set_") else TEA
			mat.set_shader_parameter("pattern", _texture(directory+pattern+".png"))
			var scale_uv := 0.52
			match pattern:
				"set_planks": scale_uv = 0.21
				"set_market_paving": scale_uv = 0.22
				"flagstones": scale_uv = 0.36
			mat.set_shader_parameter("repeats", Vector2.ONE * scale_uv)
		_materials[key] = mat
	return _materials[key]

func _box(pos: Vector3, size: Vector3, tint: String, pattern := "", holder: Node3D = null) -> MeshInstance3D:
	var block := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	block.mesh = cube
	block.material_override = _material(tint, pattern)
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(holder if holder else self).add_child(block)
	block.position = pos
	return block

func _obstacle(pos: Vector3, size: Vector3, layer := 1) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	body.position = pos
	return _box_shape(body, Vector3.ZERO, size)

func _box_shape(body: PhysicsBody3D, pos: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	body.add_child(shape)
	shape.position = pos
	return shape

func _sprite(path: String, pos: Vector3, px: float, yaw := 0.0) -> Sprite3D:
	var plane := Sprite3D.new()
	plane.texture = _texture(path)
	plane.pixel_size = px
	plane.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plane.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	plane.shaded = false
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	plane.position = pos
	plane.rotation.y = yaw
	return plane

func _ground_prop(path: String, foot: Vector3, px: float, yaw := 0.0, layer := 16) -> void:
	var prop := _sprite(path,foot,px,yaw)
	var base: Vector4 = GROUND_PROPS[path]
	prop.position.y += (prop.texture.get_height()*0.5-base.w)*px
	var size := Vector3(base.x,base.y,base.z)*px
	_obstacle(foot+Vector3.UP*size.y*0.5,size,layer).get_parent_node_3d().rotation.y = yaw

# Carved brackets and sewn drapes are hung from the upper, outer corner.
func _hang_corner(art: String, anchor: Vector3, side: float, px: float) -> void:
	var piece := _sprite(SET + art + ".png", anchor, px)
	piece.flip_h = side > 0
	piece.position.x -= side * piece.texture.get_width() * px * 0.5
	piece.position.y -= piece.texture.get_height() * px * 0.5

func _lantern_cast(x: float, z: float, px: float, angle := 0.0) -> void:
	var pool := _sprite(SET + "lantern_cast.png", Vector3(x, 0.011, z), px, angle)
	pool.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	pool.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	pool.render_priority = -2

func _cast_shadow(x: float, z: float, size: Vector2, angle := 0.0) -> void:
	var spot := _sprite(SET + "set_contact_shade.png", Vector3(x, 0.015, z), 1.0, angle)
	spot.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	spot.scale = Vector3(size.x / spot.texture.get_width(), size.y / spot.texture.get_height(), 1.0)
	spot.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	spot.render_priority = -1

func _horizon(room: StringName) -> void:
	var pano := PanoramaSkyMaterial.new()
	var sky_art: String = {&"drum":SET+"drum_twilight.png", &"stage":SET+"stage_afterglow.png"}.get(room, TEA+"river_dusk.png")
	pano.panorama = _texture(sky_art)
	pano.filter = false
	var sky := Sky.new()
	sky.sky_material = pano
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ede2e5")
	env.ambient_light_energy = 0.95
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = env
	add_child(atmosphere)
	var shore_tint := Color.WHITE
	var water := "#daf3e9"
	if room == &"drum":
		shore_tint = Color("#cad7e8")
		water = "#b1d4dd"
	elif room == &"stage":
		shore_tint = Color("#c3b6cf")
		water = "#aebdcb"
	_box(Vector3(0,-0.95,0), Vector3(105,0.16,100), water, "water_ripples")
	_sprite(BANK+"distant_hills.png", Vector3(0, 2.18,-28), 0.112).modulate = shore_tint
	_sprite(BANK+"riverside_houses.png", Vector3(-11, 0.7,-18), 0.105).modulate = shore_tint
	var stage_at := Vector3(2.58,1.67,-17.6) if room == &"tea_stop" else Vector3(15,1.45,-21)
	_sprite(BANK+"opera_stage.png", stage_at, 0.09).modulate = shore_tint
	_sprite(BANK+"awning_boat.png", Vector3(6.4,-0.1,-14.4), 0.066).modulate = shore_tint

func _floor(center: Vector3, size: Vector3, pattern: String, tint: String) -> void:
	var slab := _box(center, size, tint, pattern)
	var surface := slab.material_override as ShaderMaterial
	if not _floor_materials.has(surface):
		var lit := ShaderMaterial.new()
		lit.shader = FLOOR_LIGHT
		for parameter in ["pattern", "repeats", "pigment"]:
			lit.set_shader_parameter(parameter, surface.get_shader_parameter(parameter))
		lit.set_shader_parameter("room_light", _room_light)
		_floor_materials[surface] = lit
	slab.material_override = _floor_materials[surface]
	_obstacle(center, size)

func _deck(z: float, length: float, pattern: String, tint: String) -> void:
	var size := Vector3(15.25,0.5,length)
	_floor(Vector3(0,-0.25,z),size,pattern,tint)
	# Timber fascia and a kerb distinguish the walkable edge from the water
	for x in [-7.31,7.31]:
		_box(Vector3(x,0.025,z),Vector3(0.23,0.055,length), BRASS if pattern=="set_planks" else STONE)

func _post(x: float,z: float,height: float,tint:=RED,layer:=16) -> void:
	_cast_shadow(x+0.11, z+0.055, Vector2(0.94, 0.65), -0.28)
	_box(Vector3(x,0.12,z),Vector3(0.38,0.24,0.38),STONE)
	_box(Vector3(x,height*0.5,z),Vector3(0.21,height,0.21),tint)
	_box(Vector3(x,height-0.16,z),Vector3(0.32,0.17,0.32),BRASS)
	_box(Vector3(x,height-0.29,z),Vector3(0.28,0.08,0.28),DARK)
	# A target can hang on the wood. Keep its shot and picking rays clear.
	var foot := _obstacle(Vector3(x,0.12,z),Vector3(0.38,0.24,0.38),layer)
	_box_shape(foot.get_parent() as PhysicsBody3D,Vector3(0,height*0.5-0.12,0),Vector3(0.21,height,0.21))

func _rail(x: float, from: float, to: float, layer:=16) -> void:
	var length := to-from
	for z in [from, (from+to)*0.5, to]:
		_box(Vector3(x,0.55,z),Vector3(0.17,1.1,0.17),WOOD)
		_box(Vector3(x,1.13,z),Vector3(0.26,0.1,0.26),BRASS)
	for h in [0.44,0.9]:
		_box(Vector3(x,h,(from+to)*0.5),Vector3(0.12,0.12,length),WOOD if h<0.5 else BRASS)
	_obstacle(Vector3(x,0.55,(from+to)*0.5),Vector3(0.17,1.10,length+0.17),layer)

func _fence_across(gaps: Array, z: float, half_width: float) -> void:
	var start := -7.6
	for center: float in gaps:
		_barrier_segment(start, center-half_width,z)
		start = center+half_width
	_barrier_segment(start, 7.6,z)

func _barrier_segment(a: float,b: float,z: float) -> void:
	if b<=a:
		return
	_obstacle(Vector3((a+b)*0.5,0.55,z),Vector3(b-a,1.10,0.19))
	for h in [0.43,0.94]:
		_box(Vector3((a+b)*0.5,h,z),Vector3(b-a,0.14,0.13),WOOD if h<0.5 else BRASS)
	var n := ceili((b-a)/1.55)
	for i in range(n+1):
		var x := lerpf(a,b,float(i)/n)
		_box(Vector3(x,0.52,z),Vector3(0.14,1.04,0.17),DARK)
		_box(Vector3(x,1.06,z),Vector3(0.19,0.1,0.21),BRASS)

func _gate(id: StringName,x: float,sign_name: String,prize := "") -> void:
	var z := -8.95
	_exit_points[id] = Vector3(x,0,-8.4)
	for side: float in [-1.0,1.0]:
		_post(x+side*1.42,z,3.25)
		_hang_corner("cloud_bracket", Vector3(x+side*1.32, 3.13, z+0.20), side, 0.019)
		var hinge := AnimatableBody3D.new()
		hinge.sync_to_physics = false
		hinge.collision_layer = 16
		hinge.collision_mask = 0
		add_child(hinge)
		hinge.position = Vector3(x+side*1.32,0,z)
		hinge.set_meta("swing", -side)
		_gates.append(hinge)
		_box_shape(hinge, Vector3(-side*0.65,0.96,0),Vector3(1.30,1.83,0.15))
		# Lattice leaves leave the destination visible when the door is locked
		_box(Vector3(-side*0.65,0.64,0),Vector3(1.28,1.1,0.14),TEAL if prize in ["prize_shoe","prize_tea"] else RED,"",hinge)
		for h in [0.18,1.08,1.85]:
			_box(Vector3(-side*0.65,h,0.025),Vector3(1.3,0.095,0.17),BRASS,"",hinge)
		for i in range(4):
			_box(Vector3(-side*(0.06+0.40*i),1.47,0),Vector3(0.055,0.73,0.10),WOOD,"",hinge)
		_box(Vector3(-side*1.12,0.9,0.098),Vector3(0.09,0.18,0.09),BRASS,"",hinge)
	_box(Vector3(x,3.2,z),Vector3(3.3,0.23,0.4),DARK)
	_box(Vector3(x,3.4,z),Vector3(3.54,0.17,0.61),TILE,"roof_tiles")
	_sprite(SET+sign_name+".png",Vector3(x,2.94,z+0.25),0.036)
	if not prize.is_empty():
		_sprite(SET+prize+".png",Vector3(x+1.45,1.93,z+0.18),0.026)
	_locks.append(_obstacle(Vector3(x,1.5,z),Vector3(2.74,3.0,0.27)))

func _lantern(x: float,y: float,z: float,scale_px := 0.045) -> void:
	var lamp := _sprite(BANK+"paper_lantern_large.png",Vector3(x,y,z),scale_px)
	lamp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y

func _quay_standard(foot: Vector3, yaw: float) -> void:
	_sprite(SET + "troupe_quay_standard.png", foot + Vector3.UP * 1.72, 0.0478, yaw)
	_lantern_cast(foot.x - 0.54 * cos(yaw), foot.z + 0.30, 0.027, yaw)

func _span_lights(z: float, crown: float, count: int) -> void:
	# A loop of cord between hooks, with the lights hanging from their actual knots
	for i in range(count+1):
		var t := float(i)/count
		var x := lerpf(-7.0,7.0,t)
		var y := crown - (1.0-pow(2.0*t-1.0,2))*0.88
		if i>0:
			var u := float(i-1)/count
			var previous := Vector3(lerpf(-7.0,7.0,u),crown-(1.0-pow(2.0*u-1.0,2))*0.88,z)
			var delta := Vector3(x,y,z)-previous
			var cord := _box(previous+delta*0.5,Vector3(delta.length(),0.045,0.045),DARK)
			cord.rotation.z = atan2(delta.y,delta.x)
		if i%2 == 1:
			_lantern(x,y-0.64,z,0.029)

func _shop(side: float,z: float,studio: String) -> void:
	var x := side*7.03
	_box(Vector3(x+side*0.55,2.25,z),Vector3(1.05,4.5,5.47),PAPER)
	_sprite(SET+"shop_"+studio+".png",Vector3(x-side*0.05,2.2,z),0.041, -side*PI*0.5)
	var roof := _box(Vector3(x+side*0.37,4.35,z),Vector3(1.87,0.17,5.92),TILE,"roof_tiles")
	roof.rotation.z = side*0.07
	_box(Vector3(x-side*0.31,2.05,z),Vector3(0.52,0.11,5.72),BRASS)
	_obstacle(Vector3(x+side*0.40,2.2,z),Vector3(1.0,4.4,5.47))

func _lamp_balcony(side: float, lamp_x: float, lamp_y: float, z: float) -> void:
	# The painted ledge under the paper figure is the front lip of this second-storey gallery
	var edge := lamp_x+0.30
	var outer := 7.23
	var middle := side*(edge+outer)*0.5
	var wide := outer-edge
	var top := lamp_y+0.135
	_box(Vector3(middle,top-0.13,z-0.77),Vector3(wide,0.26,1.24),WOOD,"timber")
	_box(Vector3(middle,top-0.045,z-0.16),Vector3(wide,0.075,0.13),BRASS)
	_box(Vector3(middle,top-0.27,z-1.24),Vector3(wide,0.22,0.19),DARK)
	for x in [lamp_x+1.84,6.71]:
		var post_x: float = side*x
		_post(post_x,z-0.77,top-0.10,WOOD,1)
		for facing: float in [-1.0,1.0]:
			var brace := _box(Vector3(post_x+0.21*facing,top-0.49,z-0.77),Vector3(0.76,0.13,0.14),BRASS)
			brace.rotation.z = facing*0.72
	var rails := 2.35
	var rail_mid := side*(outer-rails*0.5)
	for h in [0.26,0.63]:
		_box(Vector3(rail_mid,top+h,z-0.33),Vector3(rails,0.07,0.08),RED if h<0.4 else BRASS)
	for i in range(4):
		_box(Vector3(side*(outer-rails+i*rails/3),top+0.31,z-0.33),Vector3(0.07,0.66,0.09),DARK)

func _market() -> void:
	_quay_standard(Vector3(-_lantern_side * 6.16, 0, 0.60), _lantern_side * 0.38)
	_lamp_balcony(_lantern_side,2.3+_lantern_offset,2.55,-3.3)
	for side: float in [-1.0,1.0]:
		var studios := ["silk","music","herbs"] if side<0.0 else ["herbs","silk","music"]
		for i in range(3):
			var z := -6.2+5.7*i
			_shop(side,z,studios[(i+_variant)%3])
			_post(side*6.40,z-2.6,3.8)
			_lantern(side*6.23,2.86,z-2.6,0.035)
		_sprite(BANK+"flower_bank.png",Vector3(side*7.4,0.37,-9.5),0.031)
	for z in [-6.2,1.8]:
		_span_lights(z,5.0 if z<0 else 5.7,8)
	_sprite(BANK+"riverside_houses.png",Vector3(0,2.4,-14.3),0.18)
	_sprite(BANK+"willow.png",Vector3(-9.5,2.95,-14),0.056)
	# The itinerant vendor sets up across the street from the second-storey lamp.
	var cart_side := -_lantern_side
	# One carp marks the paper stall; its bamboo arm is lashed to the street post.
	var hook := Vector3(cart_side * 4.66, 4.55, -3.10)
	var foot := Vector3(cart_side * 6.40, 3.64, -3.10)
	var arm := _box((hook + foot) * 0.5, Vector3(foot.distance_to(hook), 0.066, 0.063), WOOD)
	arm.rotation.z = atan2(hook.y - foot.y, hook.x - foot.x)
	var carp := _sprite(SET+"carp_kite.png", hook - Vector3.UP * 0.71, 0.037, -cart_side * 0.24)
	carp.flip_h = cart_side < 0.0
	var pitch := 0.22 * cart_side
	var cart_at := Vector3(cart_side * 5.61, 1.30, -2.64)
	var cart := _sprite(SET + "paper_vendor_cart.png", cart_at, 0.030, pitch)
	var axle := _sprite(SET + "paper_pinwheel.png", Vector3.ZERO, 0.030)
	axle.reparent(cart, false)
	axle.position = Vector3(-0.81, 0.63, 0.005)
	var breeze := create_tween().set_loops()
	breeze.tween_interval(1.7)
	breeze.tween_property(axle, "rotation:z", -TAU * 1.25, 3.9).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var cart_body := _obstacle(Vector3(cart_at.x, 0.42, cart_at.z), Vector3(2.36, 0.84, 0.62))
	cart_body.get_parent_node_3d().rotation.y = pitch
	_cast_shadow(cart_at.x + 0.10, cart_at.z + 0.12, Vector2(2.72, 1.06), pitch)
	_lantern_cast(-5.88, -3.20, 0.037, 0.16)
	_lantern_cast(5.97, 2.48, 0.034, -0.12)

func _wardrobe() -> void:
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*7.6,2.5,-1.25),Vector3(0.7,5,17.5),"#c7caCE")
		_box(Vector3(side*7.19,1.0,-1.25),Vector3(0.14,2,17.5),TEAL)
		for i in range(3):
			var z := -5.6+i*5.45
			_post(side*6.97,z,4.86)
			_sprite(SET+"plum_screen.png",Vector3(side*7.11,2.80,z),0.051,-side*PI*0.5)
		for i in range(2):
			var z := -4.65+i*6.1+posmod(_variant+i,3)*0.31
			var x := -6.13 if side<0 and i==0 else side*(5.32+posmod(_variant+i,2)*0.38)
			_rack(x,z,i+(1 if side<0 else 0), side > 0.0 and i == 0)
		_ground_prop(SET+"dressing_table.png",Vector3(side*5.65,0,-7.5),0.031,-side*0.35)
	# A full rack and the silk merchants' low trunks close the shortcut across the dye floor
	# Cloth hangs high enough beside the trunks to give the player a firing lane to the far aisle
	_rack(-1.49,-3.30,0)
	_rack(1.35,-3.30,2)
	_case(4.16,-3.30)
	_case(6.89,-3.30)
	_sprite(SET+"plum_screen.png",Vector3(-5.36,1.04,-6.14),0.050)
	_box(Vector3(-5.36,0.15,-6.19),Vector3(4.36,0.3,0.48),WOOD)
	_obstacle(Vector3(-5.36,0.85,-6.15),Vector3(4.36,1.70,0.36)).get_parent().add_to_group("charge_obstacle")
	for x in [-6.0,6.0]:
		_sprite(SET+"plum_screen.png",Vector3(x,0.96,-8.76),0.031)
		_box(Vector3(x,0.13,-8.81),Vector3(2.90,0.26,0.42),WOOD)
	_box(Vector3(0,5.35,-1.45),Vector3(16,0.24,18.3),"#b6a1af","timber")
	for z in [-7.7,-2.0,3.8]:
		_box(Vector3(0,4.92,z),Vector3(15.1,0.24,0.35),"#82656b")
		_lantern(0.9,4.03,z,0.036)
	_lantern_cast(0.84, 3.8, 0.048)
	_sprite(SET+"opera_valance.png",Vector3(0,4.00,-9.12),0.047)
	_sprite(BANK+"willow.png",Vector3(4.65,2.42,-13.2),0.048)

func _rack(x: float,z: float,variant: int, sampler := false) -> void:
	_cast_shadow(x+0.20, z+0.29, Vector2(3.34, 1.24), -0.12)
	for off in [-1.38,1.38]:
		_cast_shadow(x+off+0.03, z+0.03, Vector2(0.69, 1.06), -0.08)
		_box(Vector3(x+off,1.2,z),Vector3(0.105,2.39,0.12),WOOD)
		_box(Vector3(x+off,0.08,z),Vector3(0.28,0.13,0.70),BRASS)
	_box(Vector3(x,2.37,z),Vector3(2.96,0.11,0.15),BRASS)
	var robes := ["peony","jade","orchid"]
	if sampler:
		_sprite(SET+"costumer_sampler.png",Vector3(x,1.43,z+0.085),0.029)
	else:
		for j in range(2):
			_sprite(SET+"robe_"+robes[(variant+j)%3]+".png",Vector3(x-0.61+j*1.17,1.48,z+0.085),0.026)
	_obstacle(Vector3(x,1.13,z),Vector3(2.90,2.26,0.56)).get_parent().add_to_group("charge_obstacle")

func _case(x: float, z: float) -> void:
	_cast_shadow(x+0.09, z+0.04, Vector2(3.46, 1.46))
	_box(Vector3(x,0.50,z),Vector3(2.83,0.97,0.82),TEAL)
	_box(Vector3(x,0.94,z),Vector3(2.86,0.18,0.86),WOOD)
	for off in [-1.10,1.10]:
		_box(Vector3(x+off,0.50,z),Vector3(0.12,0.98,0.88),BRASS)
	_box(Vector3(x,0.81,z+0.445),Vector3(0.18,0.31,0.06),BRASS)
	_sprite(SET+"dressing_table.png",Vector3(x,1.35,z-0.12),0.022)
	_obstacle(Vector3(x,0.54,z),Vector3(2.85,1.08,0.88)).get_parent().add_to_group("charge_obstacle")


func _river_dock(route: String) -> void:
	# Three solid landings leave a genuine water berth which cuts into the left bank
	_dock_piece(-7.62,7.62,-0.36,7.85)
	_dock_piece(-7.62,7.62,-11.15,-2.44)
	_dock_piece(1.68,7.62,-2.44,-0.36)
	# The berth remains open to the river. A hired gangplank cuts a walkable centre aisle.
	var gangplank := route == "bridge"
	for bank_z: float in [-0.34, -2.47]:
		if gangplank:
			_barrier_segment(-7.58, -1.30, bank_z)
			_barrier_segment(1.30, 1.68, bank_z)
		else:
			_barrier_segment(-7.58, 1.68, bank_z)
	if gangplank:
		_obstacle(Vector3(0,-0.12,-1.40),Vector3(2.60,0.24,2.12))
		for i in 8:
			_box(Vector3(0,-0.045,-0.49-i*0.267),Vector3(2.60,0.09,0.26), BRASS if i in [0,7] else "#c99876", "timber")
		for x: float in [-1.27,1.27]:
			_rail(x, -2.46, -0.34,1)
	_rail(1.71,-2.48,-0.31,1)
	_sprite(BANK+"awning_boat.png",Vector3(-3.6 if gangplank else -2.0,-0.18,-1.76),0.053,0.035)
	_sprite(BANK+"lotus.png",Vector3(0.18,-0.71,-1.48),0.034)
	_sprite(BANK+"river_lamp.png",Vector3(-3.8,-0.60,-0.96),0.034)
	_ground_prop(SET+"creels.png",Vector3(2.60,0,0.10),0.031)
	_ground_prop(SET+"creels.png",Vector3(5.90,0,-3.42),0.041,-0.35)

func _dock_piece(left: float,right: float,far: float,near: float) -> void:
	var size := Vector3(right-left,0.48,near-far)
	var center := Vector3((right+left)*0.5,-0.24,(near+far)*0.5)
	_floor(center,size,"set_planks","#faf0dc")
	for z in [far,near]:
		_box(Vector3(center.x,-0.12,z),Vector3(size.x,0.18,0.10),BRASS)

func _riverside(score_id: String) -> void:
	for at: Vector3 in RiverDirector.lamp_positions(score_id, _lantern_side):
		_lamp_balcony(signf(at.x), absf(at.x), at.y, at.z)
	for z in [-7.7,-2.7,2.3]:
		_rail(-7.12,z,z+4.9)
	for z in [-6.5,-0.7,5.0]:
		_post(6.60,z,4.05)
		_post(4.9,z,3.48)
		var awning := _box(Vector3(6.05,3.8,z),Vector3(2.9,0.12,5.35),"#efc9a1","awning_cloth")
		awning.rotation.z = 0.19
		_lantern(5.04,2.7,z,0.033)
	for z in [-5.7,0.6]:
		_ground_prop(BANK+"tea_table.png",Vector3(6.19,0,z),0.04,-0.45,1)
		_cast_shadow(6.26, z+0.06, Vector2(2.16, 1.22), -0.45)
	_sprite(BANK+"willow.png",Vector3(-8.9,3.3,-4.8),0.064)
	_sprite(BANK+"flower_bank.png",Vector3(-8.25,0.60,0.95),0.045,0.86)
	_ground_prop(SET+"creels.png",Vector3(-5.70,0,-4.40),0.035,0.3)
	_sprite(SET+"drying_net.png",Vector3(-5.54,1.18,-2.49),0.032,0.025)
	_sprite(SET+"canal_bridge.png",Vector3(-13.4,1.24,-19.6),0.083,0.27)
	_lantern_cast(5.62, 0.40, 0.036, -0.12)
	_sprite(BANK+"lotus.png",Vector3(-7.45,-0.45,-3.1),0.053)
	_sprite(BANK+"flower_bank.png",Vector3(-6.7,0.16,-8.1),0.047)
	_sprite(BANK+"awning_boat.png",Vector3(-8.55,-0.02,-1.05),0.065,0.40)
	_sprite(BANK+"opera_stage.png",Vector3(5.2,1.4,-15.2),0.085)
	for i in range(4):
		_sprite(BANK+"river_lamp.png",Vector3(-9.2-i*0.73,-0.71,-7+i*3.1),0.033)

func _tea_stop() -> void:
	# A single occupied stall along the left bank leaves the path to the stage open.
	for x in [-5.05, -0.45]:
		for z in [-4.9, -1.0]:
			_post(x, z, 3.38, WOOD,1)
	_box(Vector3(-2.65,3.33,-1.0), Vector3(5.36,0.18,0.21), DARK)
	var canopy := _box(Vector3(-2.65,3.52,-2.95), Vector3(5.58,0.13,4.72), "#efc496", "awning_cloth")
	canopy.rotation.x = 0.075
	_box(Vector3(-2.65,3.31,-0.62), Vector3(5.58,0.22,0.12), "#a85753")
	_sprite(SET+"gate_tea_stop.png", Vector3(-2.78,3.15,-0.50), 0.029)
	_lantern(-4.48,2.52,-0.75,0.030)
	_lantern_cast(-4.35,-0.53,0.047,-0.14)
	_ground_prop(BANK+"tea_table.png", Vector3(-4.26,0,-3.78), 0.042, 0.23,1)
	_ground_prop(BANK+"low_stool.png", Vector3(-4.02,0,-1.54), 0.030, -0.09)

	var surface: Vector3 = SUPPLY_POINTS[&"tea_stop"]
	var table_size := Vector3(1.52,0.12,0.94)
	_box(surface - Vector3.UP*0.06, table_size, "#c59c84", "timber")
	_box(surface - Vector3.UP*0.19, Vector3(1.39,0.15,0.80), WOOD)
	for dx in [-0.59,0.59]:
		for dz in [-0.30,0.30]:
			_box(Vector3(surface.x+dx,0.345,surface.z+dz), Vector3(0.12,0.69,0.12), DARK)
	_obstacle(Vector3(surface.x,surface.y*0.5,surface.z), Vector3(table_size.x,surface.y,table_size.z))
	_cast_shadow(surface.x+0.12,surface.z+0.07,Vector2(1.83,1.25),-0.05)

	for side: float in [-1.0,1.0]:
		_rail(side*7.15,-8.60,6.85)
	_sprite(BANK+"willow.png", Vector3(-8.05,2.96,0.32), 0.063, 0.18)
	_sprite(BANK+"flower_bank.png", Vector3(-7.42,0.43,-2.18), 0.038, 0.45)
	_sprite(BANK+"awning_boat.png", Vector3(9.45,-0.05,-1.83), 0.068,-0.38)
	_sprite(BANK+"lotus.png", Vector3(8.02,-0.67,0.67), 0.037)

func _backstage() -> void:
	for side: float in [-1.0,1.0]:
		for z in [-7.65,-2.65,2.35]:
			_post(side*6.78,z,4.7)
			_box(Vector3(side*7,1.48,z+1.7),Vector3(0.21,2.95,3.25),TEAL)
			_box(Vector3(side*6.865,1.55,z+1.7),Vector3(0.065,2.25,2.7),"#a5b5b2","awning_cloth")
			_sprite(BANK+"opera_flags.png",Vector3(side*6.45,2.29,z),0.08,-side*0.35)
		_ground_prop(SET+"dressing_table.png",Vector3(side*5.8,0,-4.4),0.043,-side*0.27)
		_sprite(SET+"robe_"+("peony" if side<0 else "jade")+".png",Vector3(side*5.7,1.68,1.8),0.042,-side*0.3)
		_box(Vector3(side*5.72,3.04,1.78),Vector3(2.05,0.12,0.16),BRASS)
	for side: float in [-1.0,1.0]:
		_sprite(SET+"plum_screen.png",Vector3(side*5.38,1.53,-8.75),0.046,-side*0.10)
		_sprite(SET+"robe_orchid.png",Vector3(side*5.95,2.03,-6.50),0.050,-side*0.40)
		_box(Vector3(side*5.95,3.69,-6.53),Vector3(2.65,0.12,0.20),BRASS)
	_box(Vector3(0,4.80,-5.7),Vector3(15.2,0.34,0.48),WOOD)
	_hang_corner("peony_wing", Vector3(-7.04, 4.84, -5.42), -1.0, 0.039)
	_box(Vector3(0,4.93,2.5),Vector3(15.2,0.34,0.48),WOOD)
	_sprite(SET+"opera_valance.png",Vector3(0,3.46,-8.55),0.077)
	_sprite(BANK+"riverside_houses.png",Vector3(-4.20,1.65,-13.8),0.14)

func _drum_tower() -> void:
	for side: float in [-1.0,1.0]:
		for z in [-6.55,-3.62]:
			_post(side*6.52,z,4.62,"#a06167")
		_rail(side*7.0,-6.4,6.9)
		_box(Vector3(side*6.52,4.48,-5.08),Vector3(0.36,0.24,3.46),"#715c70")
		_sprite(BANK+"opera_flags.png",Vector3(side*6.3,2.94,-5.3),0.084,-side*0.16)
		_sprite(SET+"bridge_winch.png",Vector3(side*3.77,0.92,-6.04),0.040,-side*0.12)
		_cast_shadow(side*3.77+0.10, -5.94, Vector2(3.24, 1.16), -side*0.12)
		_obstacle(Vector3(side*3.77,0.47,-6.13),Vector3(2.22,0.94,0.63))
		_post(side*1.73,-6.60,3.55,WOOD)
		_box(Vector3(side*1.73,3.46,-7.24),Vector3(0.19,0.16,1.52),DARK)
		_lantern(side*1.78,2.84,-6.47,0.027)
	_sprite(SET+"roof_eaves.png",Vector3(0,5.57,-3.38),0.061).modulate = Color("#d2d3e3")
	_box(Vector3(0,4.58,-5.08), Vector3(13.62,0.24,3.48), "#8e7881", "timber")
	_box(Vector3(0,4.42,-3.55),Vector3(13.66,0.26,0.38),DARK)
	for side: float in [-1.0, 1.0]:
		_hang_corner("cloud_bracket", Vector3(side*6.48, 4.39, -3.37), side, 0.039)
	_bridge = AnimatableBody3D.new()
	_bridge.sync_to_physics = false
	_bridge.collision_layer = 1
	_bridge.collision_mask = 0
	add_child(_bridge)
	_bridge.position = Vector3(0,0,-6.62)
	_bridge.rotation.x = 1.23
	for i in range(16):
		_box(Vector3(0,-0.065,-0.142-i*0.269),Vector3(3.04,0.13,0.264),"#dfba8f" if i%3==0 else "#d2aa8a","timber",_bridge)
	for x in [-1.37,1.37]:
		_box(Vector3(x,-0.16,-2.14),Vector3(0.21,0.19,4.32),DARK,"",_bridge)
		for z in [-0.09,-2.14,-4.20]:
			_box(Vector3(x,0.41,z),Vector3(0.13,0.82,0.13),WOOD,"timber",_bridge)
		for h in [0.36,0.78]:
			_box(Vector3(x,h,-2.14),Vector3(0.10,0.10,4.24),BRASS if h>0.5 else WOOD,"",_bridge)
		_box_shape(_bridge,Vector3(x,0.41,-2.14),Vector3(0.13,0.82,4.25))
	_box_shape(_bridge,Vector3(0,-0.075,-2.15),Vector3(3.04,0.15,4.3))
	_bridge_barrier = _obstacle(Vector3(0,1.6,-6.65),Vector3(3.12,3.2,0.20))
	_box(Vector3(0,-0.22,-12),Vector3(6.1,0.4,3.92),"#dec1a6","timber")
	_sprite(SET+"to_stage.png",Vector3(0,3.4,-11.5),0.047)
	_box(Vector3(0,3.62,-11.61),Vector3(4.1,0.22,0.44),TILE)
	for x in [-1.9,1.9]:
		_post(x,-11.61,3.54,TEAL)
	_sprite(BANK+"opera_stage.png",Vector3(2.7,2.25,-16.3),0.100)

func _theatre_deck() -> void:
	# One floating apron, with a front stage and two spectator galleries over the water.
	_floor(Vector3(0,-0.27,2.15),Vector3(27.2,0.54,24.9),"set_planks","#f1debf")
	for side: float in [-1.0,1.0]:
		_obstacle(Vector3(side*13.65,1.6,2.15),Vector3(0.28,3.2,25.2))
		_rail(side*13.42,-9.7,14.35)
		_barrier_segment(side*10.55-3.0,side*10.55+3.0,-8.95)
		_box(Vector3(side*9.0,0.026,2.5),Vector3(0.095,0.04,21.2),BRASS)
		for z: float in [-5.5,4.9,13.0]:
			_post(side*13.15,z,3.35,RED)
			_lantern(side*12.9,2.55,z,0.042)
		_sprite(BANK+"awning_boat.png",Vector3(side*16.6,0.04,7.1),0.075,side*0.23)
	_obstacle(Vector3(0,1.6,-10.3),Vector3(27.6,3.2,0.3))
	_obstacle(Vector3(0,1.6,14.6),Vector3(27.6,3.2,0.3))
	_barrier_segment(-13.43,13.43,14.42)

func _theatre() -> void:
	_quay_standard(Vector3(-12.9, 0, -4.6), 0.35)
	# The painted proscenium and its backing stay behind the actor, gongs and shadow doubles
	_box(Vector3(0,2.35,-10.55),Vector3(13.1,4.7,0.31),"#b8bbc5")
	_box(Vector3(0,2.3,-10.33),Vector3(8.9,3.65,0.08),"#8ba7ae")
	_sprite(SET+"painted_river.png",Vector3(0,2.33,-10.21),0.046)
	_sprite(SET+"roof_eaves.png",Vector3(0,5.58,-8.83),0.073)
	for x in [-6.45,-4.92,4.92,6.45]:
		_post(x,-9.80,4.72)
		_sprite(BANK+"opera_flags.png",Vector3(x,3.1,-9.36),0.049)
	_box(Vector3(0,4.79,-9.95),Vector3(14.4,0.29,2.24),TILE,"roof_tiles")
	_box(Vector3(0,4.53,-8.93),Vector3(14.28,0.22,0.25),BRASS)
	_hang_corner("peony_wing", Vector3(-6.94, 4.61, -8.74), -1.0, 0.048)
	_hang_corner("peony_wing", Vector3(6.94, 4.60, -8.76), 1.0, 0.044)
	_sprite(SET+"opera.png",Vector3(0,4.44,-8.68),0.043)
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*3.90,0.013,-3.4),Vector3(0.10,0.025,10.1),BRASS)
		_box(Vector3(side*4.06,0.014,-3.4),Vector3(0.14,0.027,10.1),RED)
	for side: float in [-1.0,1.0]:
		for z in [-2.6,-0.25,2.1]:
			var x := side*11.45
			_cast_shadow(x+0.12, z+0.16, Vector2(3.2, 1.22), -0.10)
			_box(Vector3(x,0.40,z),Vector3(2.60,0.16,0.52),"#c09387","timber")
			_obstacle(Vector3(x,0.21,z),Vector3(2.60,0.43,0.52))
			for off in [-1.04,1.04]:
				_box(Vector3(x+off,0.18,z),Vector3(0.13,0.36,0.39),DARK)
		_post(side*9.05,-6.5,4.76)
		_lantern(side*8.80,3.65,-6.35,0.053)
		_box(Vector3(side*10.0,4.58,-8.93),Vector3(6.0,0.24,0.33),RED)
		_sprite(BANK+"opera_flags.png",Vector3(side*10.45,3.48,-8.78),0.057)
		_hang_corner("peony_wing",Vector3(side*12.5,4.47,-8.8),side,0.045)
	_sprite(BANK+"willow.png",Vector3(-9.9,3.42,-14.4),0.065)

func _ferry() -> void:
	_quay_standard(Vector3(-7.13, 0, -3.05), 0.46)
	for z in [-7.5,-2.5,2.5]:
		_rail(-7.10,z,z+4.8)
	for z in [-5.7,2.8]:
		_post(6.35,z,3.5,TEAL)
		_lantern(6.36,2.45,z,0.038)
	_sprite(BANK+"willow.png",Vector3(-8.3,3.08,-5.92),0.065,0.17)
	_sprite(BANK+"flower_bank.png",Vector3(-7.70,0.55,0.4),0.042,0.76)
	_sprite(BANK+"river_lamp.png",Vector3(-8.3,-0.64,-6.0),0.044)
	_sprite(BANK+"awning_boat.png",Vector3(-7.86,0.05,-3.65),0.073,0.23)
	_sprite(BANK+"awning_boat.png",Vector3(8.85,-0.02,0.45),0.092,-0.35)
	_sprite(BANK+"flower_bank.png",Vector3(-6.25,0.30,-8.20),0.046)
	_ground_prop(SET+"creels.png",Vector3(4.62,0,-2.70),0.043,-0.25)
	_sprite(SET+"drying_net.png",Vector3(5.34,1.35,-3.29),0.036,-0.24)
	_cast_shadow(5.37, -3.02, Vector2(3.74, 1.12), -0.24)
	_obstacle(Vector3(5.34,0.90,-3.29),Vector3(3.04,1.80,0.14)).get_parent_node_3d().rotation.y = -0.24
	_sprite(SET+"canal_bridge.png",Vector3(-8.9,1.40,-19.6),0.088,0.18)
	_lantern_cast(6.01, 2.8, 0.040, 0.28)
	_ground_prop(SET+"creels.png",Vector3(-5.55,0,2.7),0.039,0.4)
	# A waiting bench, kettle and mooring posts mark the ferryman's side of the pier
	_ground_prop(BANK+"tea_table.png",Vector3(-3.75,0,0.35),0.034,0.17)
	_ground_prop(BANK+"low_stool.png",Vector3(-2.72,0,0.30),0.034)
	for z in [-7.2,-3.3,0.6,4.5]:
		_box(Vector3(7.0,0.33,z),Vector3(0.32,0.66,0.32),WOOD,"timber")
		_box(Vector3(7.0,0.49,z),Vector3(0.40,0.14,0.40),BRASS)
		_obstacle(Vector3(7.0,0.33,z),Vector3(0.36,0.66,0.36),16)
	_sprite(BANK+"riverside_houses.png",Vector3(3.5,1.45,-15.0),0.13)

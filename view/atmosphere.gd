extends WorldEnvironment

func _ready() -> void:
	var env := Environment.new()
	var dome := Sky.new()
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://view/sky.gdshader")
	dome.sky_material = shader
	env.background_mode = Environment.BG_SKY
	env.sky = dome
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a4c7ef")
	env.ambient_light_energy = 0.54
	env.fog_enabled = true
	env.fog_light_color = Color("608ead")
	env.fog_sky_affect = 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 100.0
	env.fog_density = 0.84
	env.fog_depth_curve = 1.25
	environment = env
	_light(Color("ffddba"), 1.5, Vector3(-40,-40,0), true)
	_light(Color("8acbff"), 0.7, Vector3(-24,150,0), false)

func _light(tint:Color, power:float, angle:Vector3, shadows:bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = tint
	sun.light_energy = power
	sun.rotation_degrees = angle
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 64.0
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.0
	add_child(sun)

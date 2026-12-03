extends Node3D

var cigarettes := 0
var beers := 0
var bladder := 28.0
var active := ""
var time_left := 0.0
var cigarette: Node3D
var bottle: Node3D
var smoke: CPUParticles3D
var stream: MeshInstance3D
var elapsed := 0.0

func build(world, camera: Camera3D) -> void:
	cigarette = Node3D.new()
	camera.add_child(cigarette)
	cigarette.position = Vector3(0.19,-0.15,-0.44)
	cigarette.rotation.x = PI/2.5
	world.cylinder(cigarette,Vector3.ZERO,0.009,0.009,0.12,Color("#e6d9c0"))
	world.cylinder(cigarette,Vector3.UP*0.075,0.009,0.009,0.03,Color("#bb8157"))
	world.cylinder(cigarette,Vector3.DOWN*0.062,0.009,0.009,0.007,Color.CORAL)
	smoke = CPUParticles3D.new()
	smoke.amount = 22
	smoke.lifetime = 0.95
	smoke.direction = Vector3.UP
	smoke.gravity = Vector3(0,0.24,0)
	smoke.initial_velocity_min = 0.13
	smoke.initial_velocity_max = 0.21
	smoke.scale_amount_min = 0.46
	smoke.scale_amount_max = 1.2
	var puff := SphereMesh.new()
	puff.radius = 0.018
	puff.height = 0.036
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82,0.83,0.81,0.24)
	puff.material = mat
	smoke.mesh = puff
	camera.add_child(smoke)
	smoke.position = cigarette.position + Vector3(0,0,-0.05)
	bottle = Node3D.new()
	camera.add_child(bottle)
	world.cylinder(bottle,Vector3.ZERO,0.045,0.046,0.18,Color("#754623"),16)
	world.cylinder(bottle,Vector3.UP*0.07,0.0465,0.0465,0.056,Color("#d3ad69"),16)
	world.cylinder(bottle,Vector3.UP*0.11,0.046,0.017,0.045,Color("#76482d"),16)
	world.cylinder(bottle,Vector3.UP*0.154,0.018,0.018,0.05,Color("#794b2e"),16)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#80502f")
	glass.roughness = 0.18
	glass.metallic_specular = 0.82
	for index in [0,2,3]:
		(bottle.get_child(index) as MeshInstance3D).material_override = glass
	world.cylinder(bottle, Vector3.UP*0.181, 0.021, 0.021, 0.009, Color("#704829"), 24)
	world.cylinder(bottle, Vector3.UP*0.186, 0.013, 0.013, 0.002, Color("#291b12"), 24)
	var brand: Label3D = world.placard(bottle, Vector3(0,0.07,0.049), "БОР", 0.0007)
	brand.outline_size = 1
	stream = MeshInstance3D.new()
	add_child(stream)
	var water := StandardMaterial3D.new()
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.86,0.78,0.36,0.58)
	stream.material_override = water
	clear_action()

func clear_action() -> void:
	active = ""
	time_left = 0
	cigarette.hide()
	bottle.hide()
	smoke.emitting = false
	stream.hide()

func consume(kind: String) -> bool:
	if not active.is_empty():
		return false
	if kind == "beer" and beers > 0:
		beers -= 1
		bottle.show()
		bladder = minf(100, bladder+26)
		time_left = 2.6
	elif kind == "smoke" and cigarettes > 0:
		cigarettes -= 1
		cigarette.show()
		smoke.emitting = true
		time_left = 7
	else:
		return false
	active = kind
	return true

func advance(dt: float, foot: Vector3, yaw: float, relieving: bool) -> void:
	elapsed += dt
	bladder = minf(100,bladder+dt*0.016)
	if time_left > 0:
		time_left -= dt
		if active == "beer":
			var sip := sin(PI*clampf(1-time_left/2.6,0,1))
			bottle.rotation.x = lerpf(0.13, 1.98, sip)
			var mouth := Vector3(0.19,-0.13,-0.48).lerp(Vector3(0.026,-0.062,-0.084), sip)
			bottle.position = mouth - bottle.transform.basis * Vector3.UP * 0.186
		if time_left <= 0:
			clear_action()
	stream.visible = relieving and active.is_empty() and bladder > 0.1
	if stream.visible:
		bladder = maxf(0, bladder-14*dt)
		stream.position = foot + Vector3.UP*0.90
		stream.rotation.y = yaw
		if not stream.mesh:
			var arc := ImmediateMesh.new()
			arc.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 14:
				var a := float(i)/14
				var b := float(i+1)/14
				for j in 5:
					var pts := [arc_point(a,j),arc_point(b,j),arc_point(a,j+1),arc_point(a,j+1),arc_point(b,j),arc_point(b,j+1)]
					for v in pts:
						arc.surface_add_vertex(v)
			arc.surface_end()
			stream.mesh = arc

func arc_point(t: float, side: int) -> Vector3:
	var a := TAU*side/5.0
	return Vector3(cos(a)*0.009,0.15*t-1.04*t*t+sin(a)*0.009,-0.38-1.18*t)

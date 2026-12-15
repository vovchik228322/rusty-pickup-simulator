extends Node3D

const POST := Vector3(-28,0,-78)
const WATER := Vector3(-31,0,-377)
const DESK := Vector3(2.7,0,1.45)
const PRESS := POST+Vector3(-2.6,0,-1.2)
const VALVE := WATER+Vector3(-2.6,0,0.6)
const SWITCH := WATER+Vector3(0.8,0,-1.35)
const OUTLET := WATER+Vector3(-3.3,0,4.76)
const DOCK := WATER+Vector3(2,0,7.5)
const STATE := preload("res://district_state.gd")
var state := STATE.new()
var gauge: Node3D
var spinner: Node3D
var handwheel: MeshInstance3D
var press: MeshInstance3D
var serial_label: Label3D
var pressure_label: Label3D
var lamps: Array[OmniLight3D] = []
var lamp_glass := StandardMaterial3D.new()
var zinc := ShaderMaterial.new()
var outlet_flow := CPUParticles3D.new()
var ink_time := 0.0
var map

func build(world) -> void:
	map = world
	zinc.shader = preload("res://assets/galvanized.gdshader")
	zinc.set_shader_parameter("patina",preload("res://assets/materials/enamel_wear.png"))
	lamp_glass.emission_enabled = true
	lamp_glass.albedo_color = Color("#f3ddad")
	lamp_glass.emission = Color("#ffce88")
	for site in [POST,WATER]:
		var room := Node3D.new()
		add_child(room)
		room.position = site
		var postal: bool = site == POST
		var tint := Color("#6a8576") if postal else Color("#7d8171")
		var siding := ShaderMaterial.new()
		siding.shader = preload("res://assets/clapboard.gdshader")
		siding.set_shader_parameter("timber",preload("res://assets/materials/timber.jpg"))
		siding.set_shader_parameter("paint",tint)
		# Only the solid wall sections enter the vehicle / pedestrian collision grid.
		map.solid(site+Vector3(0,1.65,-3.7),Vector3(10,3.3,0.2),tint).material_override = siding
		for side in [-1,1]:
			map.solid(site+Vector3(side*5,1.65,0),Vector3(0.2,3.3,7.6),tint).material_override = siding
			map.solid(site+Vector3(side*3.1,0.49,3.7),Vector3(3.8,0.98,0.18),tint).material_override = siding
			map.box(room,Vector3(side*3.1,2.95,3.7),Vector3(3.8,0.78,0.18),tint).material_override = siding
			map.box(room,Vector3(side*3.1,1.78,3.7),Vector3(3.65,1.55,0.016),Color.WHITE).material_override = map.surfaces.glass(true)
			for offset in [-1.84,0.0,1.84]:
				map.box(room,Vector3(side*3.1+offset,1.76,3.7),Vector3(0.085,1.6,0.16),Color("#c8bda2"))
			map.box(room,Vector3(side*3.1,1.0,3.7),Vector3(3.86,0.08,0.34),Color("#b0a58b"))
		map.box(room,Vector3(0,0.014,0),Vector3(10,0.04,7.5),Color("#797873"))
		map.box(room,Vector3(0,2.97,3.7),Vector3(2.4,0.73,0.19),tint).material_override = siding
		for side in [-1,1]:
			var roof: MeshInstance3D = map.box(room,Vector3(0,3.83,side*2.08),Vector3(10.9,0.13,4.35),Color.WHITE)
			roof.rotation.x = side*0.24
			roof.material_override = zinc
			map.box(roof,Vector3(0,0.11,0),Vector3(10.97,0.10,4.35),Color("#dce4e5"))
			var gable := MeshInstance3D.new()
			var shape := PrismMesh.new()
			shape.size = Vector3(7.84,0.99,0.14)
			gable.mesh = shape
			gable.position = Vector3(side*5,3.78,0)
			gable.rotation.y = PI/2
			gable.material_override = map.material(tint)
			room.add_child(gable)
		var sign_color := Color("#294b51") if postal else Color("#355047")
		var sign_y := 3.18 if postal else 2.93
		map.box(room,Vector3(0,sign_y,3.82),Vector3(5.2,0.64,0.10),sign_color)
		map.placard(room,Vector3(0,sign_y,3.89),"ПОЧТА   •   047" if postal else "НАСОСНАЯ   № 2",0.0105)
		map.box(room,Vector3(2.7,1.22,0.56),Vector3(1.14,0.85,0.16),Color("#726153"))
		map.obstacles.append(Rect2(site.x+2.10,site.z+0.43,1.20,0.22))
		map.placard(room,Vector3(2.7,1.28,0.65),"ГРАФИК РЕЙСОВ" if postal else "НАРЯДЫ",0.0039)
		map.box(room,Vector3(2.7,0.58,0.54),Vector3(0.12,1.16,0.13),Color("#565c57"))
		lamp(room,Vector3(0.4,3.10,0))
		map.box(room,Vector3(0.4,2.73,3.98),Vector3(0.075,0.075,0.49),Color("#565c57"))
		lamp(room,Vector3(0.4,2.63,4.18))
		var apron: MeshInstance3D = map.box(room,Vector3(-site.x*0.5-2.5,0.005,7.6),Vector3(-site.x-3,0.018,6.6),Color("#a39476"))
		var aggregate := ShaderMaterial.new()
		aggregate.shader=preload("res://assets/forecourt_gravel.gdshader")
		aggregate.set_shader_parameter("gravel",preload("res://assets/materials/field_soil.jpg"))
		aggregate.set_shader_parameter("grain",preload("res://assets/materials/field_soil_n.png"))
		aggregate.set_shader_parameter("mottling",preload("res://assets/materials/enamel_wear.png"))
		aggregate.set_shader_parameter("half_length",(-site.x-3)*0.5)
		apron.material_override=aggregate
		apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if postal:
			post_office(room)
		else:
			pump_house(room)
		preload("res://mesh_batches.gd").pack(room,[press,gauge])
	refresh()
	set_daylight(1.0)

func lamp(room: Node3D, at: Vector3) -> void:
	map.cylinder(room,at+Vector3.UP*0.075,0.27,0.11,0.15,Color("#434d47"),16)
	var globe: MeshInstance3D = map.cylinder(room,at,0.094,0.14,0.095,Color.WHITE,16)
	globe.material_override = lamp_glass
	var light := OmniLight3D.new()
	light.position = at-Vector3.UP*0.14
	light.light_color = Color("#ffd299")
	light.omni_range = 5.2
	light.omni_attenuation = 1.35
	room.add_child(light)
	lamps.append(light)

func wall_chart(room: Node3D, at: Vector3, yaw: float, diagram: bool) -> void:
	var holder := Node3D.new()
	room.add_child(holder)
	holder.position=at
	holder.rotation.y=yaw
	map.box(holder,Vector3.ZERO,Vector3(1.95,1.33,0.07),Color("#82745e"))
	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size=Vector2(1.85,1.23)
	face.mesh=quad
	face.position.z=0.042
	var print_mat := StandardMaterial3D.new()
	print_mat.albedo_texture=preload("res://assets/materials/pump_diagram.jpg") if diagram else preload("res://assets/materials/county_routes.jpg")
	print_mat.roughness=0.92
	print_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material_override=print_mat
	holder.add_child(face)

func post_office(room: Node3D) -> void:
	# A shallow porch shelters the mail box and makes the street entrance legible at night.
	var awning: MeshInstance3D = map.box(room,Vector3(0,2.77,4.76),Vector3(8.7,0.12,2.05),Color.WHITE)
	awning.rotation.x=0.075
	awning.material_override=zinc
	for x in [-4.18,4.18]:
		map.solid(POST+Vector3(x,1.31,5.63),Vector3(0.13,2.62,0.13),Color("#82745e"))
		var brace: MeshInstance3D=map.box(room,Vector3(x-signf(x)*0.27,2.35,5.63),Vector3(0.085,0.77,0.085),Color("#82745e"))
		brace.rotation.z=signf(x)*0.77
	for x in [2.4,3.8]:
		map.box(room,Vector3(x,0.22,4.72),Vector3(0.10,0.44,0.39),Color("#565c57"))
	map.solid(POST+Vector3(3.1,0.48,4.70),Vector3(1.71,0.09,0.43),Color("#927657"))
	wall_chart(room,Vector3(-4.84,1.86,-0.6),PI/2,false)
	map.solid(POST+Vector3(-2.4,0.46,-2.16),Vector3(4.1,0.92,0.89),Color("#82745e"))
	map.box(room,Vector3(-2.4,0.95,-2.16),Vector3(4.24,0.09,1.04),Color("#927657"))
	map.box(room,Vector3(-2.6,1.02,-1.94),Vector3(0.36,0.04,0.25),Color("#f1e3be"))
	press = map.cylinder(room,Vector3(-2.6,1.18,-1.98),0.08,0.053,0.28,Color("#535c53"),12)
	serial_label = map.placard(room,Vector3(-2.6,1.55,-2.44),"",0.0033)
	for stack in 3:
		var x := -1.54+stack*0.39
		var parcel: MeshInstance3D=map.box(room,Vector3(x,1.10,-2.14),Vector3(0.35,0.20,0.30),Color("#a4865c").lightened(0.064*stack))
		map.box(parcel,Vector3(0,0.102,0),Vector3(0.026,0.008,0.30),Color("#e2cd9b"))
		map.box(parcel,Vector3(0,0,0.151),Vector3(0.026,0.20,0.008),Color("#e2cd9b"))
		map.box(parcel,Vector3(0.086,0.104,-0.037),Vector3(0.09,0.009,0.08),Color("#efe4c6"))
	for col in 6:
		for row in 3:
			var at := Vector3(-3.8+col*0.69,1.32+row*0.39,-3.35)
			map.box(room,at,Vector3(0.66,0.37,0.44),Color("#4f5651"))
			map.box(room,at+Vector3(0.0,-0.09,0.23),Vector3(0.49,0.12,0.12),Color("#cebfa0").darkened((col+row)%3*0.07))
	map.placard(room,Vector3(-2.1,2.72,-3.53),"ПРИЁМ  /  СОРТИРОВКА",0.006)
	map.box(room,Vector3(-4.2,1.03,4.0),Vector3(0.66,0.87,0.48),Color("#375a6c"))
	map.box(room,Vector3(-4.2,1.22,4.25),Vector3(0.40,0.052,0.02),Color("#232f33"))

func in_yard(p: Vector3) -> bool:
	for site in [POST,WATER]:
		if p.x >= site.x-10 and p.x < -5 and absf(p.z-site.z) < 11.5:
			return true
	return false

func pump_house(room: Node3D) -> void:
	var steel := Color("#565c57")
	wall_chart(room,Vector3(-1.75,2.08,-3.52),0,true)
	var teal := Color("#497676")
	map.box(room,Vector3(-3.3,1.14,3.98),Vector3(0.52,0.68,0.34),steel)
	map.placard(room,Vector3(-3.3,1.18,4.17),"СБРОС",0.0028)
	var nozzle: MeshInstance3D=map.cylinder(room,Vector3(-3.3,0.96,4.20),0.065,0.065,0.32,teal,14)
	nozzle.rotation.x=PI/2
	room.add_child(outlet_flow)
	outlet_flow.position=Vector3(-3.3,0.96,4.37)
	outlet_flow.emitting=false
	outlet_flow.one_shot=true
	outlet_flow.amount=115
	outlet_flow.lifetime=0.58
	outlet_flow.direction=Vector3(0,-0.23,1)
	outlet_flow.gravity=Vector3(0,-8,0)
	outlet_flow.spread=5
	outlet_flow.initial_velocity_min=1.32
	outlet_flow.initial_velocity_max=1.55
	var drop := SphereMesh.new()
	drop.radius=0.021
	drop.height=0.064
	drop.radial_segments=5
	drop.rings=2
	var water := StandardMaterial3D.new()
	water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color=Color(0.63,0.79,0.80,0.72)
	water.roughness=0.11
	drop.material=water
	outlet_flow.mesh=drop
	map.box(room,Vector3(-3.3,0.025,4.91),Vector3(0.68,0.041,0.67),Color("#333b39"))
	for i in 7:
		map.box(room,Vector3(-3.57+i*0.09,0.052,4.91),Vector3(0.037,0.034,0.59),steel)
	for x in [-3.6,-1.6]:
		map.cylinder(room,Vector3(x,0.75,-0.25),0.16,0.16,1.25,teal,20)
		map.cylinder(room,Vector3(x,1.25,-0.25),0.23,0.23,0.095,steel,20)
	var pipe: MeshInstance3D = map.cylinder(room,Vector3(-2.62,1.44,-0.25),0.17,0.17,2.25,teal,24)
	pipe.rotation.z=PI/2
	handwheel=preload("res://vehicle_shape.gd").hoop(room,0.255,0.31,0.045,map.material(Color("#934e3b")))
	handwheel.position=Vector3(-2.60,1.44,0.025)
	handwheel.rotation=Vector3(PI/2,0,0)
	for i in 3:
		var spoke: MeshInstance3D=map.box(handwheel,Vector3.ZERO,Vector3(0.54,0.034,0.028),Color("#934e3b"))
		spoke.rotation.y=i*PI/3
	var motor: MeshInstance3D=map.cylinder(room,Vector3(-1.62,0.81,-0.06),0.285,0.285,0.65,teal,24)
	motor.rotation.x=PI/2
	for i in 7:
		map.cylinder(motor,Vector3(0,-0.24+i*0.071,0),0.314,0.314,0.029,steel,20)
	spinner=Node3D.new()
	room.add_child(spinner)
	spinner.position=Vector3(-1.62,0.81,0.312)
	for i in 3:
		var blade: MeshInstance3D=map.box(spinner,Vector3.ZERO,Vector3(0.39,0.058,0.024),Color("#93988a"))
		blade.rotation.z=i*PI/3
	var guard:=preload("res://vehicle_shape.gd").hoop(room,0.212,0.235,0.035,map.material(steel))
	guard.position=Vector3(-1.62,0.81,0.339)
	guard.rotation=Vector3(PI/2,0,0)
	map.solid(WATER+Vector3(-2.6,0.22,-0.35),Vector3(3.3,0.44,0.9),Color("#797873"))
	map.solid(WATER+Vector3(0.8,1.32,-2.16),Vector3(1.07,1.09,0.32),Color("#364947"))
	var dial: MeshInstance3D = map.cylinder(room,Vector3(0.8,1.54,-1.95),0.303,0.303,0.06,Color("#dbd3b3"),32)
	dial.rotation.x=PI/2
	map.box(room,Vector3(0.8,0.61,-2.16),Vector3(0.11,1.22,0.14),steel)
	for i in 9:
		var angle := deg_to_rad(-110.0+i*27.5)
		var tick: MeshInstance3D=map.box(room,Vector3(0.8+0.243*sin(angle),1.54+0.243*cos(angle),-1.91),Vector3(0.014,0.048,0.01),Color("#4c554d"))
		tick.rotation.z=-angle
	gauge=Node3D.new()
	room.add_child(gauge)
	gauge.position=Vector3(0.8,1.54,-1.90)
	map.box(gauge,Vector3(0,0.097,0),Vector3(0.027,0.198,0.02),Color("#803d30"))
	pressure_label=map.placard(room,Vector3(0.8,1.00,-1.96),"",0.0034)
	map.placard(room,Vector3(0.8,2.38,-2.14),"НАПОР  /  МАНОМЕТР",0.0055)
	# Riveted header tank beside the hall silhouettes the plant from the highway.
	for x in [-1.2,1.2]:
		for z in [-1.2,1.2]:
			map.box(room,Vector3(-7.3+x,2.8,-1+z),Vector3(0.16,5.6,0.16),steel)
	map.cylinder(room,Vector3(-7.3,6.75,-1),2.02,2.02,2.6,teal,36)
	for x in [-0.24,0.24]:
		map.box(room,Vector3(-7.3+x,4.14,1.08),Vector3(0.062,8.18,0.09),steel)
	for i in 22:
		map.box(room,Vector3(-7.3,0.40+i*0.35,1.13),Vector3(0.54,0.04,0.055),steel)
	for y in [5.50,6.22,7.46,8.05]:
		map.cylinder(room,Vector3(-7.3,y,-1),2.055,2.055,0.065,steel,36)
	map.cylinder(room,Vector3(-7.3,8.27,-1),2.10,0.18,0.45,steel,36)
	map.obstacles.append(Rect2(WATER.x-9.4,WATER.z-3.1,4.2,4.2))

func command(id: String, action: String) -> bool:
	if not state.records.has(id) or not state.apply(id,action,state.records[id].revision):
		return false
	if id == "post.press":
		ink_time=0.36
	refresh()
	return true

func restore(data: Variant) -> void:
	state.restore(data)
	ink_time=0
	press.position.y=1.18
	spinner.rotation.z=0
	outlet_flow.emitting=false
	refresh()

func refresh() -> void:
	var level: int = state.records["water.pump"].value
	handwheel.rotation.z=0.65 if level>0 else 0.0
	gauge.rotation.z = deg_to_rad(100.0-95.0*level)
	pressure_label.text = ["ОСТАНОВЛЕН","ЛИНИЯ ЗАПОЛНЕНА","3,2 БАР"][level]
	serial_label.text = "ОТПРАВЛЕНО   %04d" % int(state.records["post.press"].value)

func advance(dt: float) -> void:
	if state.records["water.pump"].value == 2:
		spinner.rotate_z(dt*12.0)
	ink_time=maxf(0,ink_time-dt)
	press.position.y=1.18-0.095*sin(PI*ink_time/0.36)

func set_daylight(day: float) -> void:
	var dusk := 1.0-smoothstep(0.23,0.69,day)
	lamp_glass.emission_energy_multiplier=0.08+1.6*dusk
	for light in lamps:
		light.visible = dusk>0.01
		light.light_energy=2.1*dusk

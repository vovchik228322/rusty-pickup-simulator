extends Node3D

const GARAGE := Vector3(19, 0, 10)
const DEPOT := Vector3(19, 0, -49)
const SHOP := Vector3(-19, 0, -122)
const GAS := Vector3(17, 0, -192)
const GAS_PRICE := 3
const STOPS := [Vector3(19, 0, -267), Vector3(-19, 0, -450), Vector3(265, 0, -347)]
const STOP_NAMES := ["Ферма «Тихая»", "Лесопилка", "Озёрный причал"]
const Hills := preload("res://highlands.gd")
var traffic := preload("res://road_traffic.gd").new()
const ROAD_Z := -347.0

var people: Array[Node3D] = []
var obstacles: Array[Rect2] = []
var rng := RandomNumberGenerator.new()
var materials := {}
var surfaces := preload("res://surfaces.gd").new()
var sky_material := ProceduralSkyMaterial.new()
var ambient: Environment
var sunlight: DirectionalLight3D

func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	model.mesh = shape
	model.material_override = material(color)
	model.position = at
	parent.add_child(model)
	if parent == self:
		var collision := BoxShape3D.new()
		collision.size = size
		add_surface_collision(model, collision)
	return model

func add_surface_collision(model: MeshInstance3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	model.add_child(body)

func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.94
		surfaces.decorate(mat, color)
		materials[color] = mat
	return materials[color]

func cylinder(parent: Node3D, at: Vector3, radius: float, top: float, height: float, color: Color, sides := 10) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = sides
	model.mesh = shape
	model.material_override = material(color)
	model.position = at
	parent.add_child(model)
	return model

func placard(parent: Node3D, at: Vector3, value: String, size := 0.014, angle := 0.0) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.rotation.y = angle
	label.text = value
	label.pixel_size = size
	label.font_size = 34
	label.outline_size = 7
	parent.add_child(label)
	return label

func solid(at: Vector3, size: Vector3, color: Color) -> void:
	box(self, at, size, color)
	obstacles.append(Rect2(Vector2(at.x - size.x / 2, at.z - size.z / 2), Vector2(size.x, size.z)))

func blocked(at: Vector3, radius: float) -> bool:
	if traffic.is_inside_tree() and traffic.blocked(at,radius):
		return true
	if absf(at.x) > 1480 or absf(at.z) > 1480:
		return true
	for person in people:
		if Vector2(person.position.x-at.x,person.position.z-at.z).length_squared() < pow(radius+0.29,2):
			return true
	for rect in obstacles:
		if rect.grow(radius).has_point(Vector2(at.x, at.z)):
			return true
	return false

func building(at: Vector3, name_text: String, color: Color) -> void:
	solid(at + Vector3(0, 2, 0), Vector3(13, 4, 9), color)
	box(self, at + Vector3(0, 4.13, 0), Vector3(14, 0.3, 10), Color("#353837"))
	box(self, at + Vector3(0, 1.05, 4.53), Vector3(1.7, 2.1, 0.12), Color("#303735"))
	for x in [-4, 4]:
		box(self, at + Vector3(x, 2.04, 4.54), Vector3(2.5, 1.3, 0.12), Color("#a3cacf"))
	placard(self, at + Vector3(0, 3.25, 4.61), name_text, 0.019)

func gas_station() -> void:
	var teal := Color("#21675d")
	var cream := Color("#eadbb7")
	var red := Color("#bc4c35")
	box(self, GAS + Vector3(-2, -0.035, 0), Vector3(21, 0.1, 21), Color("#797873"))
	for x in [-4.3,4.3]:
		box(self, GAS + Vector3(x,0.023,0), Vector3(0.08,0.014,8.5), cream)
		box(self, GAS + Vector3(x*0.65,4.42,0), Vector3(0.16,0.04,3.8), Color("#fff3c9"))
	solid(GAS + Vector3(9,1.35,-4), Vector3(5,2.7,4.6), cream)
	box(self, GAS + Vector3(9,2.78,-4), Vector3(5.4,0.20,5), teal)
	box(self, GAS + Vector3(6.48,1.54,-4.65), Vector3(0.04,0.95,2.3), Color("#426166"))
	box(self, GAS + Vector3(6.38,1.01,-4.65), Vector3(0.36,0.09,2.5), red)
	placard(self, GAS + Vector3(6.46,2.29,-4.65), "КАССА", 0.006, -PI/2)
	for z in [-3.6, 3.6]:
		solid(GAS + Vector3(0, 2.3, z), Vector3(0.26, 4.6, 0.26), teal)
		box(self, GAS + Vector3(0, 0.35, z), Vector3(0.35, 0.7, 0.35), cream)
	box(self, GAS + Vector3(0, 4.6, 0), Vector3(10, 0.32, 11), cream)
	box(self, GAS + Vector3(0, 4.86, 0), Vector3(10.12, 0.22, 11.12), teal)
	for z in [-1, 1]:
		placard(self, GAS + Vector3(0, 4.63, z * 5.57), "СЕВЕР   /   ТОПЛИВО", 0.008, PI if z < 0 else 0.0)
	solid(GAS + Vector3(0, 0.09, 0), Vector3(1.45, 0.18, 5), Color("#afa893"))
	solid(GAS + Vector3(0, 0.72, 0), Vector3(0.68, 1.1, 0.92), red)
	solid(GAS + Vector3(0, 1.64, 0), Vector3(0.73, 0.84, 1.04), cream)
	for side in [-1, 1]:
		box(self, GAS + Vector3(side * 0.38, 1.68, 0), Vector3(0.025, 0.45, 0.83), Color("#253a37"))
		placard(self, GAS + Vector3(side * 0.405, 1.7, 0), "АИ–92\n$%d / л" % GAS_PRICE, 0.0044, side * PI / 2)
	var hose := [Vector3(0,1.71,0.51), Vector3(0,1.28,0.76), Vector3(0,0.52,0.86), Vector3(0,0.41,0.7), Vector3(0.26,0.53,0.59), Vector3(0.3,1.20,0.51)]
	for i in range(1, hose.size()):
		var end: Vector3 = hose[i]
		var start: Vector3 = hose[i-1]
		var rubber := cylinder(self, GAS + (start + end)/2, 0.027, 0.027, start.distance_to(end), Color("#282b29"))
		rubber.quaternion = Quaternion(Vector3.UP, (end-start).normalized())
	box(self, GAS + Vector3(0.3,1.29,0.52), Vector3(0.11,0.24,0.075), teal)
	solid(GAS + Vector3(-9, 1.7, 8), Vector3(0.22, 3.4, 0.22), teal)
	box(self, GAS + Vector3(-9, 3.25, 8), Vector3(2.5, 1.45, 0.30), teal)
	for side in [-1, 1]:
		placard(self, GAS + Vector3(-9, 3.25, 8 + side * 0.17), "АЗС  СЕВЕР\nАИ–92   $%d" % GAS_PRICE, 0.009, PI if side < 0 else 0.0)
	var lamp := OmniLight3D.new()
	lamp.position = GAS + Vector3(0,4.35,0)
	lamp.light_color = Color("#ffedce")
	lamp.omni_range = 9
	add_child(lamp)

func build() -> void:
	rng.seed = 478
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_material
	sky_material.sky_curve = 0.17
	sky_material.sun_angle_max = 4
	sky_material.sky_top_color = Color("#628baf")
	sky_material.sky_horizon_color = Color("#d3cbb3")
	env.background_color = Color("#a5c3c4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dbeced")
	env.ambient_light_energy = 0.73
	env.fog_enabled = true
	env.fog_light_color = Color("#a5c3c4")
	env.fog_density = 0.0014
	ambient = env
	sky.environment = env
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -38, 0)
	sun.light_color = Color("#ffddb0")
	sun.light_energy = 1.05
	add_child(sun)
	sunlight = sun
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 56.0
	Hills.build(self)
	for x in [-4.6, 4.6]:
		box(self, Vector3(x, 0.006, -42), Vector3(0.10, 0.012, 1120), Color("#b4b1a1"))
		box(self, Vector3(x * 1.22, -0.035, -42), Vector3(1.48, 0.022, 1120), Color("#827966"))
	for i in range(-38, 31):
		box(self, Vector3(0, 0.015, i * 16), Vector3(0.13, 0.013, 5), Color("#d0b277"))
	for p in [GARAGE, DEPOT, SHOP] + STOPS:
		if p.z != ROAD_Z:
			var start_x := signf(p.x) * 4.95
			var end_x: float = p.x + signf(p.x) * 7
			box(self, Vector3((start_x + end_x) * 0.5, -0.018, p.z), Vector3(absf(end_x - start_x), 0.047, 8), Color("#a39476"))
			if p != GARAGE:
				var post := Vector3(signf(p.x) * 7, 0, p.z + 7)
				box(self, post + Vector3(0, 0.65, 0), Vector3(0.12, 1.3, 0.13), Color("#726550"))
				box(self, post + Vector3(0, 1.33, 0), Vector3(2.3, 0.39, 0.11), Color("#354b42"))
				var stop_index: int = STOPS.find(p)
				var caption: String = STOP_NAMES[stop_index] if stop_index >= 0 else ("Перевозки" if p == DEPOT else "Запчасти")
				placard(self, post + Vector3(0, 1.33, 0.063), caption, 0.0058)
	box(self, GARAGE + Vector3(0, -0.08, 0), Vector3(13, 0.19, 14), Color("#797873"))
	solid(GARAGE + Vector3(6, 1.8, 0), Vector3(0.28, 3.6, 14), Color("#726153"))
	for z in [-7, 7]:
		solid(GARAGE + Vector3(0, 1.8, z), Vector3(12, 3.6, 0.28), Color("#82745e"))
	box(self, GARAGE + Vector3(0, 3.64, 0), Vector3(12.7, 0.22, 14.5), Color("#474b45"))
	box(self, GARAGE + Vector3(-6, 3.13, 0), Vector3(0.35, 0.62, 14), Color("#67503e"))
	placard(self, GARAGE + Vector3(-6.19, 3.14, 0), "ГАРАЖ  /  СОСНОВЫЙ КРАЙ", 0.012, -PI / 2)
	solid(GARAGE + Vector3(4.65, 0.46, 1), Vector3(1.2, 0.92, 9.5), Color("#65513c"))
	box(self, GARAGE + Vector3(4.65, 0.95, 1), Vector3(1.35, 0.12, 9.65), Color("#927657"))
	box(self, GARAGE + Vector3(1, 3.47, 0), Vector3(0.28, 0.06, 3), Color("#fff1c8"))
	for i in 7:
		box(self, GARAGE + Vector3(0, 3.34, -6.2 + i * 2.06), Vector3(12, 0.14, 0.17), Color("#514b41"))
	for i in 14:
		box(self, GARAGE + Vector3(5.83, 1.82, -6.5 + i), Vector3(0.11, 3.49, 0.09), Color("#64574b"))
	box(self, GARAGE + Vector3(5.79, 2.26, -0.32), Vector3(0.09, 0.81, 5.7), Color("#494c43"))
	placard(self, GARAGE + Vector3(5.70, 2.32, -0.34), "МОТОРНЫЙ СТЕНД", 0.017, -PI / 2)
	for x in [-1, 1]:
		box(self, GARAGE + Vector3(x * 1.35, 0.026, 0.10), Vector3(0.06, 0.008, 5.65), Color("#b3a583"))
	for i in 5:
		box(self, GARAGE + Vector3(3.55 + (i % 3) * 0.65, 0.25 + (i / 3) * 0.45, -5.84), Vector3(0.6, 0.49, 0.58), Color("#9b7a56").darkened((i % 3) * 0.08))
	gas_station()
	building(DEPOT + Vector3(0, 0, -8), "ПЕРЕВОЗКИ", Color("#ba9d6f"))
	building(SHOP + Vector3(0, 0, -8), "ЗАПЧАСТИ  /  СЕРВИС", Color("#618284"))
	for i in STOPS.size():
		building(STOPS[i] + Vector3(0, 0, -8), STOP_NAMES[i].to_upper(), Color("#817766").lightened(i * 0.09))
		for j in 3:
			box(self, STOPS[i] + Vector3(2.8 + j * 0.9, 0.38, -2.3), Vector3(0.8, 0.75, 0.75), Color("#977352"))
	building(Vector3(38, 0, 42), "СОСНОВЫЙ КРАЙ", Color("#ad8d68"))
	for i in 12:
		var x := 38.0 + (i % 3) * 19
		var z := -60.0 - (i / 3) * 19
		building(Vector3(x, 0, z), "", Color("#8d826c").lightened(rng.randf_range(0, 0.22)))
	var lake := box(self, Vector3(366, -0.012, -415), Vector3(160, 0.075, 117), Color("#56868c"))
	var water := ShaderMaterial.new()
	water.shader = preload("res://assets/lake.gdshader")
	lake.material_override = water
	obstacles.append(Rect2(286, -473, 160, 116))
	build_crop_rows()
	for i in 12:
		var at := Vector3(35 + (i % 6) * 4.8, 0.63, -246 + (i / 6) * 5.0)
		at.y += Hills.height(at)
		var bale := cylinder(self, at, 0.62, 0.62, 1.13, Color("#c0a266"), 10)
		bale.rotation.z = PI / 2
	for i in 11:
		box(self, Vector3(283 + i * 2.2, 0.15, -365), Vector3(2.12, 0.21, 3.3), Color("#7d6448").lightened((i % 3) * 0.07))
	for i in 5:
		for z in [-363.4, -366.5]:
			box(self, Vector3(283 + i * 5.0, 0.36, z), Vector3(0.17, 0.8, 0.17), Color("#564b3e"))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffddb0")
	lamp.light_energy = 1.55
	lamp.omni_range = 7
	lamp.position = GARAGE + Vector3(1,3.2,0)
	add_child(lamp)
	var banner := MeshInstance3D.new()
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(5.1, 2.68)
	cloth.subdivide_width = 88
	cloth.subdivide_depth = 8
	banner.mesh = cloth
	var cloth_mat := ShaderMaterial.new()
	cloth_mat.shader = preload("res://assets/cloth.gdshader")
	cloth_mat.set_shader_parameter("textile", preload("res://assets/garage_flag.jpg"))
	banner.material_override = cloth_mat
	banner.position = GARAGE + Vector3(1.0, 1.88, 6.73)
	banner.rotation.y = PI
	add_child(banner)
	var trees := Node3D.new()
	add_child(trees)
	for i in 620:
		var forest_edge := i >= 440
		var p := Vector3(rng.randf_range(-1000, 1000), 0, rng.randf_range(-1000, 850))
		if forest_edge:
			var side := -1.0 if i % 3 != 0 else 1.0
			p = Vector3(rng.randf_range(24, 114) * side, 0, rng.randf_range(-575, 240))
			if blocked(p, 2.9) or (p.x > 0 and p.z > -320 and p.z < 65):
				continue
		if absf(p.x) < (23 if forest_edge else 105) or absf(p.z - ROAD_Z) < 21 or (p.x > 245 and p.x < 455 and p.z > -490 and p.z < -340):
			continue
		p.y = Hills.height(p)
		var tall := rng.randf_range(4, 9)
		var trunk := cylinder(trees, p + Vector3(0, tall * 0.28, 0), 0.24, 0.17, tall * 0.56, Color("#604c3a"), 6)
		var trunk_shape := CylinderShape3D.new()
		trunk_shape.radius = 0.22
		trunk_shape.height = tall * 0.56
		add_surface_collision(trunk, trunk_shape)
		for j in 3:
			cylinder(trees, p + Vector3(0, tall * (0.50 + j * 0.17), 0), tall * (0.26 - j * 0.045), 0.06, tall * 0.45, Color("#405e48").lightened(j * 0.055), 6)
		obstacles.append(Rect2(p.x - 0.24, p.z - 0.24, 0.48, 0.48))
	for i in 28:
		var angle := TAU * i / 28.0
		var p := Vector3(cos(angle) * 1240, 0, sin(angle) * 1240)
		cylinder(self, p, rng.randf_range(115, 245), 5, rng.randf_range(80, 260), Color("#758583"), 6)

	add_grass()
	add_child(traffic)
	traffic.build(self)

func build_crop_rows() -> void:
	var strips := SurfaceTool.new()
	strips.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 13:
		var x := 70 + row*3.8
		for j in range(53):
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var p := Vector3(x+corner.x*1.35,0,-308.5+j+corner.y)
				p.y = Hills.height(p)+0.085
				strips.set_normal(Vector3(-Hills.grade(p,Vector3.RIGHT),1,-Hills.grade(p,Vector3.BACK)).normalized())
				strips.add_vertex(p)
	strips.index()
	var crop := MeshInstance3D.new()
	crop.mesh = strips.commit()
	crop.material_override = material(Color("#8d8052"))
	add_child(crop)

func add_grass() -> void:
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var root := Vector3(rng.randf_range(-0.3,0.3),0,rng.randf_range(-0.3,0.3))
		var edge := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*0.036
		for point in [root-edge,root+edge,root+Vector3(rng.randf_range(-0.1,0.1),rng.randf_range(0.18,0.4),0)]:
			blade.set_color(Color("#a6a458") if point.y>0 else Color("#526636"))
			blade.set_normal(Vector3.UP)
			blade.add_vertex(point)
	var grass := StandardMaterial3D.new()
	grass.vertex_color_use_as_albedo = true
	grass.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade.set_material(grass)
	var tuft := blade.commit()
	for z in range(-480,65,20):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = tuft
		batch.instance_count = 180
		var used := 0
		for i in 180:
			var p := Vector3(rng.randf_range(6.6,64)*(1 if i%2 else -1),-0.045,z+rng.randf()*20)
			p.y += Hills.height(p)
			var clear := absf(p.z-ROAD_Z)>5
			for site in [GARAGE,DEPOT,SHOP,GAS]+STOPS:
				if absf(p.z-site.z)<10 and absf(p.x)<absf(site.x)+8:
					clear = false
			if clear and not blocked(p,0.4):
				batch.set_instance_transform(used,Transform3D(Basis(Vector3.UP,rng.randf()*TAU),p))
				used += 1
		batch.visible_instance_count = used
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = batch
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)

func update_daylight(clock: float) -> void:
	var daylight := clampf(0.52 + sin(clock * TAU) * 0.68, 0.08, 1)
	var sky := Color("#343c55").lerp(Color("#a5c3c4"), daylight)
	if absf(sky_material.sky_horizon_color.r - sky.r)>0.008:
		sky_material.sky_horizon_color = sky
		sky_material.sky_top_color = Color("#19223d").lerp(Color("#6588a9"), daylight)
	ambient.background_color = sky
	ambient.fog_light_color = sky
	ambient.ambient_light_energy = lerpf(0.34, 0.73, daylight)
	sunlight.light_energy = lerpf(0.04, 1.05, daylight)
	sunlight.rotation_degrees.x = -15 - daylight * 36

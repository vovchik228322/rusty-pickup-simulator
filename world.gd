extends Node3D

const GARAGE := Vector3(19, 0, 10)
const DEPOT := Vector3(19, 0, -49)
const SHOP := Vector3(-19, 0, -122)
const GAS := Vector3(17, 0, -192)
const GAS_PRICE := 3
const STOPS := [Vector3(19, 0, -267), Vector3(-19, 0, -450), Vector3(265, 0, -347)]
const STOP_NAMES := ["Ферма «Тихая»", "Лесопилка", "Озёрный причал"]
const Hills := preload("res://highlands.gd")
var store := preload("res://auto_store.gd").new()
var traffic := preload("res://road_traffic.gd").new()
const Sites := preload("res://district_sites.gd")
var sites := Sites.new()
const ROAD_Z := -347.0

var people: Array[Node3D] = []
var obstacles: Array[Rect2] = []
const CELL:=16.0
const QUERY_PAD:=5.0
var obstacle_cells:Dictionary={}
var indexed_count:=0
var rng := RandomNumberGenerator.new()
var materials := {}
var surfaces := preload("res://surfaces.gd").new()
var scenery := preload("res://scenery.gd").new()
var sky_material := ShaderMaterial.new()
var lake_material := ShaderMaterial.new()
var road_material := ShaderMaterial.new()
var last_air := Vector2(-1,-1)
var last_light := -2.0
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
	label.visibility_range_end = clampf(size*34*320, 32, 500)
	label.visibility_range_end_margin = 3
	label.outline_size = 7
	parent.add_child(label)
	return label

func solid(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var wall := box(self, at, size, color)
	preload("res://mesh_batches.gd").wall(wall,size)
	obstacles.append(Rect2(Vector2(at.x - size.x / 2, at.z - size.z / 2), Vector2(size.x, size.z)))
	return wall

# Index the immutable footprints in insertion order. Each cell has a halo
# wide enough for a whole vehicle probe, including contacts across cell edges.
func obstacle_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x/CELL),floori(point.y/CELL))

func nearby(at: Vector3, radius: float) -> Array:
	if radius>QUERY_PAD: return obstacles
	if indexed_count>obstacles.size():
		obstacle_cells.clear()
		indexed_count=0
	while indexed_count<obstacles.size():
		var rect:=obstacles[indexed_count]
		var padded:=rect.grow(QUERY_PAD)
		var lo:=obstacle_cell(padded.position)
		var hi:=obstacle_cell(padded.end)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key:=Vector2i(x,y)
				if not obstacle_cells.has(key): obstacle_cells[key]=[]
				obstacle_cells[key].append(rect)
		indexed_count+=1
	return obstacle_cells.get(obstacle_cell(Vector2(at.x,at.z)),[])

func blocked(at: Vector3, radius: float) -> bool:
	if traffic.is_inside_tree() and traffic.blocked(at,radius):
		return true
	if Hills.radius(at)>Hills.COUNTY_RADIUS:
		return true
	for person in people:
		if Vector2(person.position.x-at.x,person.position.z-at.z).length_squared() < pow(radius+0.29,2):
			return true
	for rect:Rect2 in nearby(at,radius):
		if rect.grow(radius).has_point(Vector2(at.x, at.z)):
			return true
	return false

# Surface normal points out of the contacted footprint. This preserves the
# difference between sideswiping a wall and hitting it squarely.
static func footprint_normal(point: Vector2, rect: Rect2) -> Vector3:
	var delta := point-point.clamp(rect.position,rect.end)
	if delta.length_squared()>0.000001:
		return Vector3(delta.x,0,delta.y).normalized()
	var margins := [point.x-rect.position.x,rect.end.x-point.x,point.y-rect.position.y,rect.end.y-point.y]
	return [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK][margins.find(margins.min())]

func pickup_contact(at: Vector3, radius: float, bike: Node3D) -> Dictionary:
	var contact: Dictionary = traffic.contact_at(at,radius)
	if not contact.is_empty():
		return contact
	var local := bike.to_local(at)
	var bike_rect := Rect2(-0.43,-1.0,0.86,2.0)
	if bike_rect.grow(radius).has_point(Vector2(local.x,local.z)):
		var n := footprint_normal(Vector2(local.x,local.z),bike_rect)
		return {"normal":n.rotated(Vector3.UP,bike.rotation.y),"velocity":-bike.transform.basis.z*bike.speed}
	var p := Vector2(at.x,at.z)
	for rect:Rect2 in nearby(at,radius):
		if rect.grow(radius).has_point(p):
			return {"normal":footprint_normal(p,rect),"velocity":Vector3.ZERO}
	for person in people:
		var delta := (at-person.position).slide(Vector3.UP)
		if delta.length_squared()<pow(radius+0.29,2):
			return {"normal":delta.normalized(),"velocity":Vector3.ZERO}
	if Hills.radius(at)>Hills.COUNTY_RADIUS:
		return {"normal":-at.slide(Vector3.UP).normalized(),"velocity":Vector3.ZERO}
	return {}

# Window trim and glazing are scenery. The supporting wall supplies the collision.
func facade_window(parent: Node3D, at: Vector3, width: float, height: float, facing := 0.0) -> void:
	var frame := Node3D.new()
	parent.add_child(frame)
	frame.position = at
	frame.rotation.y = facing
	var trim := Color("#b4ad95")
	box(frame,Vector3(0,0,0.035),Vector3(width,height,0.065),Color("#353e3c"))
	for side in [-1,1]:
		box(frame,Vector3(side*width*0.5,0,0.095),Vector3(0.08,height,0.12),trim)
		box(frame,Vector3(0,side*height*0.5,0.095),Vector3(width+0.12,0.09,0.12),trim)
	# Slats behind the glazing give the window depth in direct sunlight.
	for i in 4:
		var slat := box(frame,Vector3(0,height*(0.39-i*0.085),0.076),Vector3(width-0.09,0.046,0.015),Color("#747b70"))
		slat.rotation.x = -0.22
	var lite := box(frame,Vector3(0,0,0.11),Vector3(width-0.07,height-0.07,0.009),Color.WHITE)
	lite.material_override = surfaces.glass(true)
	lite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(frame,Vector3(0,0,0.13),Vector3(0.045,height,0.055),trim)
	box(frame,Vector3(0,-height*0.5,0.14),Vector3(width+0.19,0.07,0.24),trim)

	preload("res://mesh_batches.gd").pack(frame)

func building(at: Vector3, name_text: String, color: Color) -> void:
	var shell := box(self, at + Vector3(0,2,0),Vector3(13,4,9),color)
	preload("res://mesh_batches.gd").wall(shell,Vector3(13,4,9))
	obstacles.append(Rect2(at.x-6.5,at.z-4.5,13,9))
	var siding := ShaderMaterial.new()
	siding.shader = preload("res://assets/clapboard.gdshader")
	siding.set_shader_parameter("paint",color)
	siding.set_shader_parameter("timber",preload("res://assets/materials/timber.jpg"))
	shell.material_override = siding
	var details := Node3D.new()
	add_child(details)
	details.position = at
	var gable := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(9,1.42,13)
	gable.mesh = prism
	gable.position.y = 4.71
	gable.rotation.y = PI/2
	gable.material_override = siding
	details.add_child(gable)
	for side in [-1,1]:
		var roof := box(details,Vector3(0,4.67,side*2.41),Vector3(13.75,0.16,5.13),Color("#474b45"))
		roof.rotation.x = side*atan(1.42/4.5)
		box(roof,Vector3(0,0.115,0),Vector3(13.81,0.10,5.13),Color("#dce4e5"))
	box(details,Vector3(0,5.46,0),Vector3(13.79,0.12,0.25),Color("#585951"))
	box(details,Vector3(0,1.05,4.55),Vector3(1.7,2.1,0.12),Color("#373e37"))
	box(details,Vector3(0.62,0.99,4.66),Vector3(0.14,0.035,0.09),Color("#aab0a6"))
	for x in [-4,4]:
		facade_window(details,Vector3(x,2.04,4.50),2.5,1.3)
	if name_text.is_empty():
		for z in [-2.4,1.7]:
			facade_window(details,Vector3(-6.51,1.86,z),1.48,1.39,-PI/2)
		facade_window(details,Vector3(2.2,2.05,-4.51),1.65,1.28,PI)
		box(details,Vector3(3.2,5.08,-1.45),Vector3(0.68,2.26,0.76),Color("#925d4c"))
		box(details,Vector3(3.2,6.20,-1.45),Vector3(0.82,0.16,0.88),Color("#757366"))
	if not name_text.is_empty():
		placard(details,Vector3(0,3.25,4.61),name_text,0.019)

	preload("res://mesh_batches.gd").pack(details)

func gas_station(site:Vector3, station_name:String) -> void:
	var teal := Color("#21675d")
	var cream := Color("#eadbb7")
	var red := Color("#bc4c35")
	box(self, site + Vector3(-2, -0.035, 0), Vector3(21, 0.1, 21), Color("#797873"))
	for x in [-4.3,4.3]:
		box(self, site + Vector3(x,0.023,0), Vector3(0.08,0.014,8.5), cream)
		box(self, site + Vector3(x*0.65,4.42,0), Vector3(0.16,0.04,3.8), Color("#fff3c9"))
	solid(site + Vector3(9,1.35,-4), Vector3(5,2.7,4.6), cream)
	box(self, site + Vector3(9,2.78,-4), Vector3(5.4,0.20,5), teal)
	facade_window(self,site + Vector3(6.50,1.54,-4.65),2.3,0.95,-PI/2)
	box(self, site + Vector3(6.31,1.01,-4.65), Vector3(0.36,0.09,2.5), red)
	placard(self, site + Vector3(6.46,2.29,-4.65), "КАССА", 0.006, -PI/2)
	for z in [-3.6, 3.6]:
		solid(site + Vector3(0, 2.3, z), Vector3(0.26, 4.6, 0.26), teal)
		box(self, site + Vector3(0, 0.35, z), Vector3(0.35, 0.7, 0.35), cream)
	box(self, site + Vector3(0, 4.6, 0), Vector3(10, 0.32, 11), cream)
	box(self, site + Vector3(0, 4.86, 0), Vector3(10.12, 0.22, 11.12), teal)
	box(self,site+Vector3(0,5.01,0),Vector3(10.21,0.10,11.21),Color("#dce4e5"))
	for z in [-1, 1]:
		placard(self, site + Vector3(0, 4.63, z * 5.57), station_name+"   /   ТОПЛИВО", 0.008, PI if z < 0 else 0.0)
	solid(site + Vector3(0, 0.09, 0), Vector3(1.45, 0.18, 5), Color("#afa893"))
	solid(site + Vector3(0, 0.72, 0), Vector3(0.68, 1.1, 0.92), red)
	solid(site + Vector3(0, 1.64, 0), Vector3(0.73, 0.84, 1.04), cream)
	for side in [-1, 1]:
		box(self, site + Vector3(side * 0.38, 1.68, 0), Vector3(0.025, 0.45, 0.83), Color("#253a37"))
		placard(self, site + Vector3(side * 0.405, 1.7, 0), "АИ–92\n$%d / л" % GAS_PRICE, 0.0044, side * PI / 2)
	var hose := [Vector3(0,1.71,0.51), Vector3(0,1.28,0.76), Vector3(0,0.52,0.86), Vector3(0,0.41,0.7), Vector3(0.26,0.53,0.59), Vector3(0.3,1.20,0.51)]
	for i in range(1, hose.size()):
		var end: Vector3 = hose[i]
		var start: Vector3 = hose[i-1]
		var rubber := cylinder(self, site + (start + end)/2, 0.027, 0.027, start.distance_to(end), Color("#282b29"))
		rubber.quaternion = Quaternion(Vector3.UP, (end-start).normalized())
	box(self, site + Vector3(0.3,1.29,0.52), Vector3(0.11,0.24,0.075), teal)
	solid(site + Vector3(-9, 1.7, 8), Vector3(0.22, 3.4, 0.22), teal)
	box(self, site + Vector3(-9, 3.25, 8), Vector3(2.5, 1.45, 0.30), teal)
	for side in [-1, 1]:
		placard(self, site + Vector3(-9, 3.25, 8 + side * 0.17), "АЗС  %s\nАИ–92   $%d" % [station_name,GAS_PRICE], 0.009, PI if side < 0 else 0.0)
	var lamp := OmniLight3D.new()
	lamp.position = site + Vector3(0,4.35,0)
	lamp.light_color = Color("#ffedce")
	lamp.omni_range = 9
	add_child(lamp)

func build() -> void:
	rng.seed = 478
	var sky := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_material.shader = preload("res://assets/county_sky.gdshader")
	sky_material.set_shader_parameter("cloud_map",preload("res://assets/materials/cloud_layers.jpg"))
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky.sky_material = sky_material
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bbcbd8")
	env.fog_enabled = true
	env.fog_sky_affect = 0.08
	env.fog_density = 0.00072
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
	sun.directional_shadow_max_distance = 66.0
	update_daylight(0.19)
	Hills.build(self)
	add_child(sites)
	sites.build(self)
	sites.set_daylight(last_light)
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
	var garage_floor := box(self, GARAGE + Vector3(0, -0.08, 0), Vector3(13, 0.19, 14), Color("#797873"))
	preload("res://garage_dressing.gd").build(self,garage_floor)
	solid(GARAGE + Vector3(6, 1.8, 0), Vector3(0.28, 3.6, 14), Color("#726153"))
	for z in [-7, 7]:
		solid(GARAGE + Vector3(0, 1.8, z), Vector3(12, 3.6, 0.28), Color("#82745e"))
	var cover:=box(self, GARAGE + Vector3(0, 3.64, 0), Vector3(12.7, 0.22, 14.5), Color("#474b45"))
	preload("res://mesh_batches.gd").wall(cover,Vector3(12.7,0.22,14.5))
	box(self,GARAGE+Vector3(0,3.83,0),Vector3(12.79,0.17,14.57),Color("#e2e8e7"))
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
	placard(self, GARAGE + Vector3(5.70, 2.32, -0.34), "МОТОРНЫЙ СТЕНД", 0.009, -PI / 2)
	for x in [-1, 1]:
		box(self, GARAGE + Vector3(x * 1.35, 0.026, 0.10), Vector3(0.06, 0.008, 5.65), Color("#b3a583"))
	for i in 5:
		box(self, GARAGE + Vector3(3.55 + (i % 3) * 0.65, 0.25 + (i / 3) * 0.45, -5.84), Vector3(0.6, 0.49, 0.58), Color("#9b7a56").darkened((i % 3) * 0.08))
	gas_station(GAS,"СЕВЕР")
	gas_station(Hills.EAST_GAS,"ВОСТОК")
	building(DEPOT + Vector3(0, 0, -8), "ПЕРЕВОЗКИ", Color("#ba9d6f"))
	add_child(store)
	store.build(self,SHOP+Vector3(0,0,-8))
	Hills.build_test_ramps(self)
	placard(store,Vector3(3.43,2.69,4.63),"ПРОБА ПОДВЕСКИ",0.0058)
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
	lake_material.shader = preload("res://assets/lake.gdshader")
	lake.material_override = lake_material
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
	sites.wall_chart(self,GARAGE+Vector3(-3.5,1.75,-6.79),0,false)
	for i in 620:
		var forest_edge := i >= 440
		var p := Vector3(rng.randf_range(-1000, 1000), 0, rng.randf_range(-1000, 850))
		if forest_edge:
			var side := -1.0 if i % 3 != 0 else 1.0
			p = Vector3(rng.randf_range(24, 114) * side, 0, rng.randf_range(-575, 240))
			if Hills.RELAY_YARD.grow(2.0).has_point(Vector2(p.x,p.z)) or blocked(p, 2.9) or (p.x > 0 and p.z > -320 and p.z < 65):
				continue
		if absf(Hills.radius(p)-Hills.RING)<13 or absf(p.z-Hills.WEST_Z)<13 or p.distance_to(Hills.EAST_GAS)<37 or p.distance_to(Hills.WEST_SERVICE)<37:
			continue
		if absf(p.x) < (23 if forest_edge else 105) or absf(p.z - ROAD_Z) < 21 or (p.x > 245 and p.x < 455 and p.z > -490 and p.z < -340):
			continue
		p.y = Hills.height(p)
		if sites.in_yard(p):
			continue
		var tall := rng.randf_range(4, 9)
		scenery.plant(p,tall,self,0.22)
	preload("res://orchard.gd").plant(self)
	scenery.finish_forest(self)
	scenery.horizon(self)
	scenery.outcrops(self)

	add_grass()
	add_child(traffic)
	traffic.build(self)
	traffic.rider(store,Vector3(-3.76,0.81,-3.84),Color("#626d52"),false)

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
	crop.material_override = material(Color("#bfd0d4"))
	add_child(crop)

func add_grass() -> void:
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 23:
		var root := Vector3(rng.randf_range(-0.26,0.26),0,rng.randf_range(-0.26,0.26))
		var direction := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		var edge := direction.cross(Vector3.UP)*rng.randf_range(0.009,0.019)
		var height := rng.randf_range(0.09,0.19)
		var middle := root+Vector3.UP*height*0.63+direction*0.025
		var tip := root+Vector3.UP*height+direction*height*0.41
		for point in [root-edge,root+edge,middle+edge*0.72,root-edge,middle+edge*0.72,middle-edge*0.72,middle-edge*0.72,middle+edge*0.72,tip]:
			var t: float = point.y/height
			blade.set_color(Color("#807966").lerp(Color("#ccc6aa"),t))
			blade.set_normal((Vector3.UP+direction*0.32).normalized())
			blade.add_vertex(point)
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://assets/grass_blades.gdshader")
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
			var clear := absf(p.z-ROAD_Z)>5 and not Hills.on_west(p)
			for site in [GARAGE,DEPOT,SHOP,GAS]+STOPS:
				if absf(p.z-site.z)<10 and absf(p.x)<absf(site.x)+8:
					clear = false
			if clear and not sites.in_yard(p) and not blocked(p,0.4):
				batch.set_instance_transform(used,Transform3D(Basis(Vector3.UP,rng.randf()*TAU),p))
				used += 1
		batch.visible_instance_count = used
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = batch
		patch.visibility_range_end=120.0
		patch.visibility_range_end_margin=12.0
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)

func update_daylight(clock: float, cloud := 0.0, mist := 0.0) -> void:
	var daylight := clampf(0.52 + sin(clock * TAU) * 0.68, 0.08, 1)
	if absf(daylight-last_light) < 0.006 and last_air.distance_to(Vector2(cloud,mist))<0.012:
		return
	last_light = daylight
	last_air=Vector2(cloud,mist)
	ambient.fog_density=0.00072+0.014*mist+0.0012*cloud
	ambient.fog_sky_affect=0.08+mist*0.72+cloud*0.07
	if traffic.is_inside_tree():
		traffic.daylight(daylight,cloud)
	if sites.is_inside_tree():
		sites.set_daylight(daylight)
	sky_material.set_shader_parameter("daylight",daylight)
	ambient.fog_light_color = Color("#283042").lerp(Color("#b1c2ca").lerp(Color("#9ca9ad"),cloud),daylight)
	ambient.background_color = ambient.fog_light_color
	ambient.ambient_light_energy = lerpf(0.22,0.43,daylight)
	sunlight.light_color = Color("#eaa575").lerp(Color("#fff2db"),daylight)
	sunlight.light_energy = lerpf(0.025,0.88,daylight)*(1.0-0.77*cloud)
	sunlight.rotation_degrees.x = -12-daylight*38

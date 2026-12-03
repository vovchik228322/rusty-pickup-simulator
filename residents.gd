extends Node3D

const NAMES := ["Вера", "Марина", "Лида"]
const LINES := [
	"Магазин за поворотом. Если нужна музыка в дороге, загляни в настройки.",
	"Я накладные уже подписала. За грузом подъезжай прямо к складу.",
	"У нас на ферме дорогу после дождя развозит. Хорошие шины тут к месту."
]
var people: Array[Node3D] = []
var legs: Array[Node3D] = []
var routes: Array[Vector3] = []
var elapsed := 0.0

func portrait_material() -> StandardMaterial3D:
	var path := OS.get_executable_path().get_base_dir().path_join("IMG_8539.jpeg")
	if not FileAccess.file_exists(path):
		return null
	var source := Image.load_from_file(path)
	if source == null:
		return null
	var w := source.get_width()
	var h := source.get_height()
	var face := source.get_region(Rect2i(int(w*0.24), int(h*0.07), int(w*0.55), int(h*0.53)))
	face.resize(192,256,Image.INTERPOLATE_LANCZOS)
	face.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(face)
	return material

func build(world) -> void:
	var portrait := portrait_material()
	routes.assign([world.SHOP + Vector3(3.7,0,1.8), world.DEPOT + Vector3(3.5,0,2.0), world.STOPS[0] + Vector3(3.7,0,2.1)])
	for i in 3:
		var person := Node3D.new()
		add_child(person)
		people.append(person)
		person.position = routes[i]
		var coat: Color = [Color("#8b5244"),Color("#3a6d70"),Color("#988148")][i]
		var hair: Color = [Color("#45312c"),Color("#927652"),Color("#653b2e")][i]
		var skin: Color = [Color("#bd8868"),Color("#dbab88"),Color("#9e7257")][i]
		world.cylinder(person,Vector3(0,1.10,0),0.19,0.225,0.45,coat,9)
		world.cylinder(person,Vector3(0,0.88,0),0.23,0.18,0.20,coat.darkened(0.13),9)
		world.cylinder(person,Vector3(0,1.41,0),0.078,0.081,0.18,skin,10)
		world.cylinder(person,Vector3(0,1.54,0),0.116,0.128,0.227,skin,12)
		world.cylinder(person,Vector3(0,1.66,0),0.135,0.098,0.12,hair,12)
		world.box(person,Vector3(0,1.53,0.089),Vector3(0.21,0.24+0.035*i,0.086),hair)
		if portrait:
			var face := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(0.204,0.235)
			face.mesh = quad
			face.rotation.y = PI
			face.position = Vector3(0,1.543,-0.145)
			face.material_override = portrait
			person.add_child(face)
		var trim: Color = coat.lightened(0.27)
		world.box(person,Vector3(0,1.18,-0.17),Vector3(0.016,0.28,0.023),trim)
		for button in 3:
			world.cylinder(person,Vector3(0,1.23-button*0.082,-0.192),0.012,0.012,0.018,Color("#d3bd96"),8).rotation.x = PI/2
		for side in [-1,1]:
			var lapel: MeshInstance3D = world.box(person,Vector3(side*0.065,1.322,-0.137),Vector3(0.092,0.074,0.043),trim)
			lapel.rotation.z = side*0.42
			world.box(person,Vector3(side*0.103,1.048,-0.16),Vector3(0.066,0.047,0.025),coat.darkened(0.13))
			world.box(person,Vector3(side*0.119,1.538,0.015),Vector3(0.043,0.164,0.12),hair)
			world.box(person,Vector3(side*0.046,1.581,-0.111),Vector3(0.037,0.007,0.012),hair)
			world.box(person,Vector3(side*0.046,1.557,-0.109),Vector3(0.036,0.015,0.014),Color("#ddd4c2"))

			world.box(person,Vector3(side*0.046,1.558,-0.109),Vector3(0.015,0.013,0.021),Color("#443c35"))
			world.box(person,Vector3(side*0.215,1.14,0),Vector3(0.092,0.30,0.12),coat)
			world.cylinder(person,Vector3(side*0.22,0.934,0),0.046,0.05,0.18,skin)
			var leg := Node3D.new()
			person.add_child(leg)
			legs.append(leg)
			leg.position = Vector3(side*0.093,0.84,0)
			world.cylinder(leg,Vector3(0,-0.36,0),0.068,0.089,0.73,Color("#434b50"),8)
			world.box(leg,Vector3(0,-0.772,-0.044),Vector3(0.147,0.122,0.226),Color("#463e38"))
		world.box(person,Vector3(0,1.476,-0.110),Vector3(0.044,0.009,0.013),skin.darkened(0.28))
		if i == 0:
			world.cylinder(person,Vector3(0.035,1.50,0.144),0.08,0.063,0.22,hair,9)
			world.cylinder(person,Vector3(0.035,1.57,0.144),0.071,0.071,0.024,trim,9)
		elif i == 1:
			world.box(person,Vector3(0,1.12,-0.185),Vector3(0.23,0.185,0.025),Color("#45575a"))
		else:
			world.cylinder(person,Vector3(0,1.655,0),0.21,0.204,0.028,Color("#ba9963"),15)
			world.cylinder(person,Vector3(0,1.708,0),0.124,0.102,0.092,Color("#bc9a67"),13)
		world.box(person,Vector3(0,1.511,-0.125),Vector3(0.034,0.042,0.03),skin)

func advance(dt: float, player: Vector3, truck: Node3D, bike: Node3D) -> void:
	elapsed += dt
	for i in people.size():
		var t := elapsed * 0.34 + i * 1.7
		var person := people[i]
		var next := routes[i] + Vector3(sin(t)*2.1,0,cos(t)*0.43)
		next = person.position.move_toward(next,dt*0.9)
		var car_local := truck.to_local(next)
		var bike_local := bike.to_local(next)
		if next.distance_to(player) < 0.54 or (absf(car_local.x)<1.25 and absf(car_local.z)<2.78) or (absf(bike_local.x)<0.56 and absf(bike_local.z)<1.3):
			continue
		person.position = next
		person.rotation.y = atan2(-cos(t)*2.1,sin(t)*0.43)
		var swing := sin(elapsed*5.2+i)*absf(cos(t))*0.31
		legs[i*2].rotation.x = swing
		legs[i*2+1].rotation.x = -swing

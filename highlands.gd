extends RefCounted

const ROAD_Z := -347.0

const RING:=720.0
const PERIMETER:=TAU*RING
const COUNTY_RADIUS:=1480.0
const WEST_Z:=10.0
const EAST_X:=631.0
const EAST_GAS:=Vector3(737,0,0)
const WEST_SERVICE:=Vector3(-737,0,10)
const TILE_CELLS := 48
const HALF_MAP := 1500
# Graded rectangles include forecourts, roadside stops, the village, and the lake basin.
const RELAY_YARD:=Rect2(-80,-469,51,38)
const CLEARINGS := [
	RELAY_YARD,Rect2(710,-30,54,60),Rect2(-766,-24,60,66),
	Rect2(-8,-5,40,31), Rect2(21,29,30,26), Rect2(0,-71,30,34),
	Rect2(26,-128,61,80), Rect2(-31,-144,33,32), Rect2(1,-207,32,31),
	Rect2(-11,-315,10,14), Rect2(0,-288,30,33), Rect2(-32,-470,33,32),
	Rect2(-41,-84,36,19), Rect2(-44,-383,39,19), Rect2(247,-368,41,37), Rect2(280,-481,172,129)
]
static var xs := PackedFloat32Array()
static var zs := PackedFloat32Array()
static var elevations := PackedFloat32Array()

static func ridge_height(at: Vector3) -> float:
	var z := maxf(absf(at.z - ROAD_Z) - 4.0, 0)
	if at.x <= 24 or at.x >= 240 or z >= 56:
		return 0
	var ridge := 0.0
	for hill: Vector3 in [Vector3(85,61,9), Vector3(177,63,14)]:
		var ratio := (at.x-hill.x)/hill.y
		var d := maxf(0, 1.0 - ratio*ratio)
		ridge += hill.z*d*d
	return ridge * (1.0-smoothstep(0,56,z))

static func rect_distance(x: float, z: float, rect: Rect2) -> float:
	var dx := maxf(maxf(rect.position.x-x, x-rect.end.x),0)
	var dz := maxf(maxf(rect.position.y-z, z-rect.end.y),0)
	return sqrt(dx*dx+dz*dz)

static func radius(at:Vector3) -> float:
	return Vector2(at.x,at.z).length()

static func within_county(at:Vector3) -> Vector3:
	var d:=radius(at)
	if d<=COUNTY_RADIUS: return at
	var f:=(COUNTY_RADIUS-5)/d
	return Vector3(at.x*f,at.y,at.z*f)

# Clockwise from the northern junction. Positive lateral offsets face out.
static func circuit(angle:float, offset:=0.0) -> Vector3:
	return Vector3(sin(angle),0,-cos(angle))*(RING+offset)

static func on_main(at:Vector3) -> bool:
	return absf(at.x)<=5 and absf(at.z)<=RING

static func on_west(at:Vector3) -> bool:
	return at.x<=0 and at.x>=-RING and absf(at.z-WEST_Z)<=5

static func lane_offset(at:Vector3) -> float:
	var offset:=absf(radius(at)-RING)
	if on_main(at): offset=minf(offset,absf(at.x))
	if on_west(at): offset=minf(offset,absf(at.z-WEST_Z))
	return offset

static func asphalt(at: Vector3) -> bool:
	return lane_offset(at)<=5.0

static func concrete_pad(at:Vector3) -> bool:
	return (absf(at.x-735)<10.5 and absf(at.z)<10.5) or (absf(at.x+737)<12 and absf(at.z-10)<11) or (absf(at.x-19)<6.5 and absf(at.z-10)<7.0) or (absf(at.x-15)<10.5 and absf(at.z+192)<10.5)

static func dirt_lane(at: Vector3) -> bool:
	return at.x >= 0 and at.x <= EAST_X and absf(at.z-ROAD_Z) <= 3.5

static func field_weight(at: Vector3) -> float:
	var clearance := minf(rect_distance(at.x,at.z,Rect2(-7,-RING,14,2*RING)),rect_distance(at.x,at.z,Rect2(0,ROAD_Z-5,EAST_X,10)))
	# Every corner of a coarse 15 m terrain cell under the carriageway must be graded.
	clearance=minf(clearance,absf(radius(at)-RING)-27.0)
	clearance=minf(clearance,rect_distance(at.x,at.z,Rect2(-RING,WEST_Z-7,RING,14)))
	for pad in CLEARINGS:
		if clearance <= 0:
			return 0
		clearance = minf(clearance,rect_distance(at.x,at.z,pad))
	return smoothstep(0,30,clearance)

static func axis_grid(fine_min: int, fine_max: int, seams: Array) -> PackedFloat32Array:
	var points := {}
	for i in range(-HALF_MAP,HALF_MAP+1,15):
		points[i] = true
	for i in range(fine_min,fine_max+1,3):
		points[i] = true
	var values := PackedFloat32Array(points.keys())
	for seam: float in seams:
		if not values.has(seam):
			values.append(seam)
	values.sort()
	return values

static func initialize_grid() -> void:
	if not elevations.is_empty():
		return
	xs = axis_grid(-360,510,[-RING,-5,5,85,299,EAST_X])
	zs = axis_grid(-690,240,[-RING,RING,WEST_Z-5,WEST_Z+5,ROAD_Z-3.5,ROAD_Z+3.5])
	var noise := FastNoiseLite.new()
	noise.seed = 7951
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0
	elevations.resize(xs.size()*zs.size())
	for j in zs.size():
		var z := zs[j]
		for i in xs.size():
			var x := xs[i]
			var p := Vector3(x,0,z)
			var weight := field_weight(p)
			var y := ridge_height(p)
			if weight > 0:
				# Broad knolls, short hummocks and winding drainage channels have different wavelengths.
				var broad := noise.get_noise_2d(x/91,z/91)
				var folds := noise.get_noise_2d(x/26+41,z/34-19)
				var drainage := absf(noise.get_noise_2d(x/62-28,z/55+63))
				var ruts := sin(x*0.49 + z*0.24 + 3.4*folds)
				var hummocks := smoothstep(0.06,0.42,drainage)
				var relief := 7.0 + 15.0*broad + (2.1+2.3*hummocks)*folds
				relief -= 3.8*(1.0-smoothstep(0.02,0.28,drainage))
				relief += (0.25+0.75*hummocks)*(0.67*ruts + 0.61*noise.get_noise_2d(x/8,z/9))
				y += weight*relief
			y+=smoothstep(COUNTY_RADIUS-95,COUNTY_RADIUS+25,radius(p))*60.0
			elevations[j*xs.size()+i] = y

# Barycentric interpolation uses the same diagonal as the rendered and collidable triangles.
static func height(at: Vector3) -> float:
	initialize_grid()
	var i := clampi(xs.bsearch(at.x)-1,0,xs.size()-2)
	var j := clampi(zs.bsearch(at.z)-1,0,zs.size()-2)
	var u := clampf((at.x-xs[i])/(xs[i+1]-xs[i]),0,1)
	var v := clampf((at.z-zs[j])/(zs[j+1]-zs[j]),0,1)
	var idx := j*xs.size()+i
	var low := elevations[idx]
	var high := elevations[idx+xs.size()+1]
	var apron := ramp_height(at)
	if u >= v:
		return apron+low*(1-u)+elevations[idx+1]*(u-v)+high*v
	return apron+low*(1-v)+elevations[idx+xs.size()]*(v-u)+high*u

# Two staggered rubber ramps at the auto store. The collision mesh and tyre
# contact sampler share this piecewise-linear cross section.
const TEST_RAMPS := [Vector3(-10.8,0.12,-119.5),Vector3(-14.1,0.16,-121.24)]
const RAMP_PROFILE := [0.0,0.30,0.78,1.0,0.78,0.30,0.0]

static func ramp_height(at: Vector3) -> float:
	if at.x < -15 or at.x > -10 or at.z < -122 or at.z > -118.9:
		return 0
	for ramp: Vector3 in TEST_RAMPS:
		var step := (at.x-ramp.x+0.75)/0.25
		if step>=0 and step<6 and absf(at.z-ramp.z)<=0.50:
			var i := floori(step)
			return ramp.y*lerpf(RAMP_PROFILE[i],RAMP_PROFILE[i+1],step-i)
	return 0

static func build_test_ramps(world) -> void:
	for ramp: Vector3 in TEST_RAMPS:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 6:
			var left := ramp.x-0.75+i*0.25
			var h0: float = ramp.y*RAMP_PROFILE[i]
			var h1: float = ramp.y*RAMP_PROFILE[i+1]
			var a := Vector3(left,h0,ramp.z-0.5)
			var b := Vector3(left+0.25,h1,ramp.z-0.5)
			var c := Vector3(left+0.25,h1,ramp.z+0.5)
			var d := Vector3(left,h0,ramp.z+0.5)
			for vertex: Vector3 in [a,b,c,a,c,d]:
				surface.set_color(Color("#b99850") if i in [1,4] else Color("#383b38"))
				surface.add_vertex(vertex)
			for edge in [[b,a],[d,c]]:
				var hi: Vector3=edge[0]
				var lo: Vector3=edge[1]
				for vertex: Vector3 in [hi,lo,lo.slide(Vector3.UP),hi,lo.slide(Vector3.UP),hi.slide(Vector3.UP)]:
					surface.set_color(Color("#383b38"))
					surface.add_vertex(vertex)
		surface.generate_normals()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		surface.set_material(mat)
		var model := MeshInstance3D.new()
		model.mesh=surface.commit()
		world.add_child(model)
		model.create_trimesh_collision()

static func grade(at: Vector3, direction: Vector3) -> float:
	return (height(at+direction)-height(at-direction))*0.5

# Pitch, camber and change of slope over the next wheelbase.
static func wheel_profile(at: Vector3, forward: Vector3, span: float) -> Vector3:
	var ahead := height(at+forward*span)
	var behind := height(at-forward*span)
	var camber := grade(at,Vector3(-forward.z,0,forward.x))
	return Vector3((ahead-behind)/(2*span),camber,absf(ahead+behind-2*height(at))/span)

static func park_on_ground(vehicle: Node3D, span: float) -> void:
	var forward := Vector3.FORWARD.rotated(Vector3.UP,vehicle.rotation.y)
	var profile := wheel_profile(vehicle.position,forward,span)
	vehicle.position.y = height(vehicle.position)
	vehicle.rotation.x = atan(profile.x)
	vehicle.rotation.z = atan(profile.y)

static func build_tile(world, x0: int, z0: int, materials: Array) -> void:
	var cols := mini(TILE_CELLS+1,xs.size()-x0)
	var rows := mini(TILE_CELLS+1,zs.size()-z0)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := [PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
	for j in rows:
		var z := z0+j
		for i in cols:
			var x := x0+i
			var index := z*xs.size()+x
			var p := Vector3(xs[x],elevations[index],zs[z])
			vertices.append(p)
			uvs.append(Vector2(p.x,p.z))
			var left := maxi(0,x-1)
			var right := mini(xs.size()-1,x+1)
			var back := mini(zs.size()-1,z+1)
			var front := maxi(0,z-1)
			var gx := (elevations[z*xs.size()+right]-elevations[z*xs.size()+left])/(xs[right]-xs[left])
			var gz := (elevations[back*xs.size()+x]-elevations[front*xs.size()+x])/(zs[back]-zs[front])
			normals.append(Vector3(-gx,1,-gz).normalized())
			if i+1 < cols and j+1 < rows:
				var center := Vector3((p.x+xs[x+1])*0.5,0,(p.z+zs[z+1])*0.5)
				var surface := 1 if on_main(center) or on_west(center) else (2 if dirt_lane(center) else 0)
				var a := j*cols+i
				indices[surface].append_array(PackedInt32Array([a,a+1,a+cols+1,a,a+cols+1,a+cols]))
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	for id in indices.size():
		if not indices[id].is_empty():
			arrays[Mesh.ARRAY_INDEX] = indices[id]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,materials[id])
	var tile := MeshInstance3D.new()
	tile.mesh = mesh
	world.add_child(tile)
	tile.create_trimesh_collision()

static func build(world) -> void:
	initialize_grid()
	var lane := ShaderMaterial.new()
	lane.shader = preload("res://assets/gravel_lane.gdshader")
	lane.set_shader_parameter("gravel",preload("res://assets/materials/field_soil.jpg"))
	lane.set_shader_parameter("variation",preload("res://assets/materials/cloud_layers.jpg"))
	lane.set_shader_parameter("center_z",ROAD_Z)
	var asphalt_material: ShaderMaterial = world.road_material
	asphalt_material.shader = preload("res://assets/county_asphalt.gdshader")
	asphalt_material.set_shader_parameter("ring",RING)
	asphalt_material.set_shader_parameter("west",WEST_Z)
	asphalt_material.set_shader_parameter("pier",ROAD_Z)
	asphalt_material.set_shader_parameter("aggregate",preload("res://assets/materials/asphalt.jpg"))
	asphalt_material.set_shader_parameter("aggregate_normal",preload("res://assets/materials/asphalt_n.png"))
	asphalt_material.set_shader_parameter("response",preload("res://assets/materials/surface_response.jpg"))
	asphalt_material.set_shader_parameter("repairs",preload("res://assets/materials/road_repairs.png"))
	var materials := [world.surfaces.meadow(),asphalt_material,lane]
	for j in range(0,zs.size()-1,TILE_CELLS):
		for i in range(0,xs.size()-1,TILE_CELLS):
			build_tile(world,i,j,materials)
	preload("res://ring_road.gd").build(world)
	for x in range(36,236,16):
		for edge in [-1,1]:
			var p := Vector3(x,0,ROAD_Z+edge*4.3)
			p.y = height(p)
			world.box(world,p+Vector3.UP*0.42,Vector3(0.13,0.84,0.13),Color("#d6c6a9"))
			world.box(world,p+Vector3.UP*0.67,Vector3(0.14,0.15,0.14),Color("#9a5c3c"))

	var grove := Node3D.new()
	world.add_child(grove)
	var rng := RandomNumberGenerator.new()
	rng.seed = 306
	for i in 95:
		var at := Vector3(rng.randf_range(35,230),0,ROAD_Z + rng.randf_range(9,53) * (-1 if i%2 else 1))
		if world.blocked(at,2.0):
			continue
		at.y = height(at)
		var tall := rng.randf_range(3.2,6.6)
		world.scenery.plant(grove,at,tall,world,0.15,1.0+rng.randf_range(0,0.11))

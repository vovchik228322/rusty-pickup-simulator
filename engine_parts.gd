extends RefCounted

# A longitudinal, pushrod inline four. Offsets are relative to the engine centre.
const ORIGIN := Vector3(0, 0.98, -1.50)
const MOUNTS := [Vector3.ZERO, Vector3(0,-0.09,0), Vector3(0,-0.017,0), Vector3(0,0.072,0),
	Vector3(0.153,0.01,0), Vector3(0,-0.165,0), Vector3(0,0.154,0), Vector3(-0.137,0.178,0),
	Vector3(0.25,0.125,0), Vector3(-0.238,0.10,0), Vector3(-0.22,-0.07,0.26),
	Vector3(0.28,-0.01,-0.24), Vector3(0,0,-0.60), Vector3(-0.59,0,0.08), Vector3(0.29,0.209,0)]
const STEEL := Color("#aab0a6")
const IRON := Color("#565c57")
const BLACK := Color("#282d2a")
const COPPER := Color("#956347")
const Casting := preload("res://engine_casting.gd")
var world

func tube(node: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, sides := 12) -> void:
	var axis := b-a
	var mesh: MeshInstance3D = world.cylinder(node, (a+b)*0.5, radius, radius, axis.length(), color, sides)
	mesh.quaternion = Quaternion(Vector3.UP, axis.normalized())

func ring(node: Node3D, at: Vector3, radius: float, thickness: float, color: Color, turn := false) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - thickness
	torus.outer_radius = radius
	torus.rings = 20
	torus.ring_segments = 8
	var mesh := MeshInstance3D.new()
	mesh.mesh = torus
	mesh.material_override = world.material(color)
	mesh.position = at
	mesh.rotation.x = PI/2 if turn else 0.0
	node.add_child(mesh)

func build(node: Node3D, id: int) -> void:
	var z_positions := [-0.228, -0.076, 0.076, 0.228]
	match id:
		0:
			for side in [-1, 1]:
				for rib in range(5):
					world.box(node, Vector3(side * 0.128, -0.035, (rib-2)*0.13), Vector3(0.015, 0.17, 0.018), Color("#546b65"))
			# Open deck and cylinder liners keep the rotating assembly visible.
			for x in [-0.104,0.104]:
				world.box(node,Vector3(x,-0.015,0),Vector3(0.045,0.255,0.66),IRON)
			for dz in [-0.32,0.32]:
				world.box(node,Vector3(0,-0.015,dz),Vector3(0.21,0.255,0.036),IRON)
			for z in z_positions:
				for i in 16:
					var a := i*TAU/16
					var wall: MeshInstance3D = world.box(node,Vector3(cos(a)*0.073,0.007,z+sin(a)*0.073),Vector3(0.013,0.175,0.03),IRON)
					wall.rotation.y = -a
				ring(node,Vector3(0,0.101,z),0.084,0.019,STEEL)
				for x in [-0.106,0.106]:
					world.cylinder(node,Vector3(x,0.119,z),0.014,0.014,0.023,BLACK,6)
		1,4:
			tube(node,Vector3(0,0,-0.35),Vector3(0,0,0.35),0.024,STEEL)
			if id == 1:
				tube(node,Vector3(0,0,-0.379),Vector3(0,0,-0.345),0.083,BLACK,24)
			for i in 4:
				var z: float = z_positions[i]
				var offset := 0.038 if i in [0,3] else -0.038
				if id == 1:
					tube(node,Vector3(0,offset,z-0.052),Vector3(0,offset,z+0.052),0.023,STEEL)
				for side in [-1,1]:
					var dz: float = z+side*0.047
					tube(node,Vector3(0,offset*0.47,dz),Vector3(0,offset*0.47,dz+0.018),0.056 if id==1 else 0.031,IRON)
		2,3,7:
			for z in z_positions:
				var member := Node3D.new()
				node.add_child(member)
				member.position.z = z
				var at := Vector3.ZERO
				if id == 2:
					ring(member,at+Vector3.DOWN*0.052,0.035,0.009,STEEL,true)
					world.box(member,at,Vector3(0.025,0.104,0.021),IRON)
					ring(member,at+Vector3.UP*0.059,0.022,0.008,STEEL,true)
				elif id == 3:
					world.cylinder(member,at,0.063,0.063,0.074,STEEL,24)
					for h in [0.010,0.022,0.031]:
						ring(member,at+Vector3.UP*h,0.064,0.003,BLACK)
				else:
					world.cylinder(member,at,0.021,0.021,0.034,STEEL,6)
					world.cylinder(member,at+Vector3.UP*0.037,0.014,0.012,0.047,Color.IVORY)
					world.cylinder(member,at+Vector3.UP*0.068,0.012,0.012,0.026,BLACK)
					tube(member,at+Vector3.UP*0.079,Vector3(-0.045,0.09,0.026),0.007,BLACK)
					tube(member,Vector3(-0.045,0.09,0.026),Vector3(-0.072,0.005,0.20-z),0.007,BLACK)
		5,6:
			var tint := BLACK if id==5 else STEEL
			world.box(node,Vector3.ZERO,Vector3(0.28,0.066,0.67),tint)
			world.box(node,Vector3(0,0.041 if id==5 else -0.038,0),Vector3(0.30,0.014,0.69),IRON)
			if id == 6:
				Casting.cover(world,node,Vector3(0,0.055,0),Vector3(0.205,0.084,0.62),Color("#913f34"))
				for x in [-0.064,-0.032,0,0.032,0.064]:
					world.box(node,Vector3(x,0.099,-0.032),Vector3(0.009,0.009,0.42),STEEL)
				world.cylinder(node,Vector3(0,0.110,0.218),0.039,0.039,0.031,BLACK,12)
			for z in z_positions:
				for x in [-0.12,0.12]:
					world.cylinder(node,Vector3(x,0.043,z),0.012,0.012,0.014,STEEL,6)
		8,9:
			var side := 1.0 if id == 8 else -1.0
			var tint := STEEL if id == 8 else COPPER
			for z in z_positions:
				var port := Vector3(-side*0.122,0.022,z)
				var elbow := Vector3(0,0.035,z)
				Casting.pipe(world,node,[port,elbow,Vector3(side*0.036,0.008,z*0.87),Vector3(side*0.035,-0.025,z*0.52)],0.025,tint)
			tube(node,Vector3(side*0.035,-0.025,-0.15),Vector3(side*0.035,-0.025,0.15),0.041,tint)
		10,11:
			tube(node,Vector3(0,0,-0.09),Vector3(0,0,0.09),0.075,IRON)
			tube(node,Vector3(0,0,-0.114),Vector3(0,0,-0.091),0.048,STEEL)
			if id == 10:
				tube(node,Vector3(0,0.069,-0.048),Vector3(0,0.069,0.064),0.035,COPPER)
			else:
				tube(node,Vector3(-0.01,0.046,-0.110),Vector3(-0.29,-0.024,-0.123),0.009,BLACK)
				tube(node,Vector3(-0.01,-0.045,-0.110),Vector3(-0.27,-0.15,-0.123),0.009,BLACK)
				for i in 12:
					var a := i*TAU/12
					tube(node,Vector3(cos(a)*0.073,sin(a)*0.073,-0.073),Vector3(cos(a)*0.073,sin(a)*0.073,0.073),0.008,STEEL)
		12:
			world.box(node,Vector3.ZERO,Vector3(0.78,0.37,0.056),BLACK)
			tube(node,Vector3(0.29,0.17,0.025),Vector3(0.27,0.18,0.19),0.023,BLACK)
			tube(node,Vector3(0.27,0.18,0.19),Vector3(0.11,0.15,0.31),0.023,BLACK)
			for i in 25:
				world.box(node,Vector3((i-12)*0.028,0,0.034),Vector3(0.009,0.34,0.014),IRON)
			for i in 14:
				world.box(node,Vector3(0,(i-6.5)*0.023,0.040),Vector3(0.73,0.004,0.003),IRON)
			world.cylinder(node,Vector3(0.24,0.224,0),0.027,0.029,0.03,STEEL,12)
			for h in [-0.192,0.192]:
				world.box(node,Vector3(0,h,0),Vector3(0.80,0.036,0.068),STEEL)
		13:
			Casting.cover(world,node,Vector3.ZERO,Vector3(0.27,0.187,0.31),BLACK)
			Casting.cover(world,node,Vector3(0,0.094,0),Vector3(0.282,0.025,0.321),Color("#333d3b"))
			for j in 6:
				world.cylinder(node,Vector3((j%3-1)*0.065,0.115,0.017+floori(j/3.0)*0.049),0.017,0.017,0.014,Color("#595c50"),12)
			for side in [-1,1]:
				var x:float=side*0.095
				var insulation:=Color("#78382e") if side<0 else BLACK
				Casting.pipe(world,node,[Vector3(x,0.13,-0.093),Vector3(x+side*0.042,0.133,-0.103),Vector3(x+side*0.070,0.084,-0.125),Vector3(x+side*0.078,-0.048,-0.152)],0.011,insulation)
				world.cylinder(node,Vector3(x,0.127,-0.093),0.024,0.024,0.016,STEEL,12)
			var decal:MeshInstance3D=world.box(node,Vector3(0,0,0.157),Vector3(0.19,0.081,0.001),Color("#c5ad75"))
			world.placard(decal,Vector3(0,0,0.002),"12 V   |   60 А·ч",0.00053)
			for i in 2:
				world.cylinder(node,Vector3((i-0.5)*0.19,0.108,-0.093),0.021,0.021,0.037,[COPPER,STEEL][i])
		14:
			world.cylinder(node,Vector3.ZERO,0.147,0.147,0.062,Color("#cba374"),32)
			for i in 28:
				var a := TAU*i/28
				world.cylinder(node,Vector3(cos(a)*0.146,0,sin(a)*0.146),0.006,0.006,0.061,Color("#916e49"),6)
			for r in [0.063,0.111,0.141]:
				ring(node,Vector3(0,0.043,0),r,0.0028,STEEL)
			world.cylinder(node,Vector3(0,0.049,0),0.012,0.012,0.02,STEEL,6)
			for h in [-0.034,0.034]:
				world.cylinder(node,Vector3.UP*h,0.151,0.151,0.014,IRON,32)

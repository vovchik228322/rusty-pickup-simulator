extends Node3D

const COPPER:=Color("#bc6c3e")
const BAND:=Color("#f5bf69")
const WOOD:=Color("#865b3c")
const DARK:=Color("#233432")
const MILK:=Color("#f6e5bb")
const IRON:=Color("#5c7176")
var piles:Array[Node3D]=[]
var steam:=Node3D.new()
var product:=Node3D.new()
var lamp:MeshInstance3D
var status:Label3D
var paints:Array[Material]=[]

func group(at:Vector3) -> Node3D:
	var root:=Node3D.new()
	add_child(root)
	root.position=at
	return root

func signboard(world,parent:Node3D,caption:String,at:Vector3,color:Color) -> Label3D:
	world.box(parent,at,Vector3(2.42,0.42,0.09),color)
	for y in [-0.185,0.185]:
		world.box(parent,at+Vector3(0,y,0.049),Vector3(2.42,0.022,0.014),BAND)
	var text:Label3D=world.placard(parent,at+Vector3(0,0,0.053),caption,0.0051)
	text.outline_size=3
	text.visibility_range_end=80.0
	return text

func bench(world,at:Vector3,caption:String,hue:Color) -> Node3D:
	var base:=group(at)
	world.obstacles.append(Rect2(at.x-1.15,at.z-0.39,2.3,0.78))
	for x in [-1.04,1.04]:
		world.box(base,Vector3(x,1.18,-0.38),Vector3(0.10,2.36,0.10),WOOD)
		world.box(base,Vector3(x,0.43,0.33),Vector3(0.10,0.86,0.10),WOOD)
	for i in 10:
		world.box(base,Vector3(-1.0+i*0.222,0.45,0.33),Vector3(0.21,0.80,0.05),hue.lightened(0.04*(i%3)))
	for y in [0.08,0.79]:
		world.box(base,Vector3(0,y,0.368),Vector3(2.26,0.09,0.05),WOOD)
	world.box(base,Vector3(0,0.89,0),Vector3(2.42,0.09,0.98),WOOD.lightened(0.25))
	world.box(base,Vector3(0,2.39,-0.02),Vector3(2.66,0.10,1.40),hue)
	world.box(base,Vector3(0,2.48,-0.02),Vector3(2.68,0.09,1.42),Color("#dce4e5"))
	signboard(world,base,caption,Vector3(0,2.16,0.385),hue)
	return base

func bottle(world,parent:Node3D,at:Vector3) -> void:
	var glass:=Color("#345b47")
	world.cylinder(parent,at+Vector3.UP*0.115,0.061,0.061,0.23,glass)
	world.cylinder(parent,at+Vector3.UP*0.255,0.06,0.026,0.05,glass)
	world.cylinder(parent,at+Vector3.UP*0.31,0.026,0.026,0.07,glass)
	world.cylinder(parent,at+Vector3.UP*0.35,0.029,0.029,0.022,BAND)
	world.cylinder(parent,at+Vector3.UP*0.125,0.063,0.063,0.097,MILK)

func build(world,work) -> void:
	var still:=bench(world,work.STATION,"САМОГОН   /   РОЗЛИВ",Color("#663927"))
	var vat:=Vector3(-0.49,0.96,0)
	world.cylinder(still,vat+Vector3.UP*0.30,0.333,0.333,0.60,COPPER,28)
	for h in [0.04,0.50,0.60]:
		world.cylinder(still,vat+Vector3.UP*h,0.35,0.35,0.037,BAND,28)
	world.cylinder(still,vat+Vector3.UP*0.69,0.34,0.087,0.17,COPPER,28)
	world.cylinder(still,vat+Vector3.UP*0.85,0.057,0.057,0.20,BAND)
	world.cylinder(still,Vector3(-0.09,1.89,0),0.041,0.041,0.85,COPPER).rotation.z=PI/2
	for i in 5:
		world.cylinder(still,Vector3(0.31,1.41+i*0.094,0),0.126,0.135,0.075,COPPER,16)
	world.cylinder(still,Vector3(0.31,1.58,0),0.068,0.068,0.64,BAND,16)
	lamp=world.cylinder(still,vat+Vector3(0,0.30,0.326),0.095,0.095,0.038,MILK,20)
	lamp.rotation.x=PI/2
	paints=[world.material(MILK),world.material(BAND),world.material(Color("#50d993"))]
	status=signboard(world,still,"",Vector3(0,0.48,0.43),DARK)
	still.add_child(product)
	for i in 3: bottle(world,product,Vector3(0.52+i*0.18,0.945,0.16))
	still.add_child(steam)
	steam.position=Vector3(0.31,1.15,0)
	for i in 6:
		world.box(steam,Vector3(cos(i)*0.13,i*0.032,sin(i)*0.13),Vector3(0.026,0.036,0.026),BAND)
	var farm:=bench(world,work.FARM,"РЫБА   /   САМОГОН",Color("#25564a"))
	for i in 3: bottle(world,farm,Vector3(0.41+i*0.19,0.94,0.04))
	world.box(farm,Vector3(-0.55,1.07,0.05),Vector3(0.63,0.27,0.46),IRON)
	world.cylinder(farm,Vector3(-0.55,1.25,0.05),0.21,0.32,0.09,MILK,18)
	signboard(world,farm,"СКУПКА",Vector3(0,0.47,0.43),DARK)
	var yard:=bench(world,work.YARD,"ПРИЁМ ЛОМА",Color("#345366"))
	for i in 3:
		world.cylinder(yard,Vector3(-0.65,1.01+i*0.16,0),0.25,0.25,0.155,IRON,16)
	signboard(world,yard,"ВЕСОВАЯ",Vector3(0,0.47,0.43),DARK)
	var fishing:=group(work.BANK+Vector3(-1.1,0,-1.27))
	world.box(fishing,Vector3(0,0.97,0),Vector3(0.12,1.94,0.12),WOOD)
	signboard(world,fishing,"РЫБАЛКА",Vector3(0,1.8,0),Color("#24536b"))
	world.box(fishing,Vector3(0.47,0.44,0),Vector3(0.60,0.36,0.40),Color("#3e7d72"))
	world.box(fishing,Vector3(0.47,0.65,0),Vector3(0.63,0.07,0.42),MILK)
	for parcel in work.SCRAP:
		var at:Vector3=parcel[0]
		at.y=world.Hills.height(at)
		var pile:=group(at)
		piles.append(pile)
		world.box(pile,Vector3(0,0.16,0),Vector3(0.86,0.32,0.59),Color("#ab512c"))
		for i in 3:
			var p:=Vector3(0.22-i*0.23,0.39+i*0.042,0)
			world.cylinder(pile,p,0.134,0.134,0.52,IRON if i%2 else DARK).rotation.x=1.38
			world.cylinder(pile,p+Vector3(0,0.05,0.25),0.144,0.144,0.05,BAND).rotation.x=1.38
		var text:Label3D=world.placard(pile,Vector3(0,0.93,0),"ЛОМ   %d кг"%parcel[1],0.0058)
		text.modulate=Color("#ffcc7b")
		text.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		text.visibility_range_end=32
	refresh(work)

func refresh(work) -> void:
	for i in piles.size(): piles[i].visible=(work.collected&(1<<i))==0
	steam.visible=work.batch>=0 and work.remaining>0
	product.visible=work.batch>=0 and work.remaining<=0
	lamp.material_override=paints[2 if product.visible else (1 if steam.visible else 0)]
	status.text="ГОТОВО" if product.visible else ("В РАБОТЕ" if steam.visible else "СВОБОДЕН")

extends Node3D

const Catalog := preload("res://workshop.gd")
const COUNTER := Vector3(-2.70,0,-1.68)
const AISLES := [Vector3(-4.45,0,1.30),Vector3(4.44,0,-1.55),Vector3(4.44,0,1.72)]
const SECTIONS := ["Комплекты тюнинга","Масла и жидкости","Дорожные товары"]
const BEER := 100
const SMOKES := 101
const OIL := 102
const COOLANT := 103
const PETROL := 104
const GOODS := {
	BEER:["Бутылка пива",5,"В рюкзак"],
	SMOKES:["Пачка сигарет",12,"10 штук в рюкзак"],
	OIL:["Моторное масло",7,"До 25% в гаражную канистру"],
	COOLANT:["Антифриз",5,"До 25% в гаражную канистру"],
	PETROL:["Бензин в канистру",12,"До 25% в гаражную канистру"]
}
var basket := {}
var receipt := ""

func product(id: int) -> Array:
	return Catalog.UPGRADES[id] if id>=0 and id<Catalog.UPGRADES.size() else GOODS.get(id,[])

func capacity(game, id: int) -> int:
	if product(id).is_empty():
		return 0
	if id<BEER:
		return 0 if game.owned[id] else 1
	if id>=OIL:
		return ceili((100.0-game.shop.canisters[id-OIL])/25.0)
	return 99

func adjust(game, id: int, delta: int) -> bool:
	var amount: int = basket.get(id,0)+delta
	if amount<0 or (delta>0 and amount>capacity(game,id)):
		return false
	if amount==0:
		basket.erase(id)
	else:
		basket[id]=amount
	receipt=""
	game.save_game()
	return true

func restore_cart(game, saved: Variant) -> void:
	basket.clear()
	if saved is Dictionary:
		for key in saved:
			if not str(key).is_valid_int() or not (saved[key] is int or saved[key] is float):
				continue
			var id := int(key)
			var count := clampi(int(saved[key]),0,capacity(game,id))
			if count>0:
				basket[id]=count

func total() -> int:
	var cost := 0
	for id in basket:
		cost += product(id)[1]*basket[id]
	return cost

func checkout(game) -> bool:
	if basket.is_empty() or game.driving or game.riding or game.hunter.position.distance_to(to_global(COUNTER))>=1.8:
		return false
	var cost := total()
	if game.money<cost:
		receipt="Недостаточно денег"
		return false
	for id in basket:
		if basket[id]>capacity(game,id):
			receipt="Количество изменилось. Уберите лишнее из корзины."
			return false
	if not game.wallet.record(-cost,"Касса автомагазина",game.clock): return false
	var units := 0
	for id: int in basket:
		var count: int=basket[id]
		units+=count
		if id<BEER:
			game.owned[id]=true
		elif id==BEER:
			game.life.beers+=count
		elif id==SMOKES:
			game.life.cigarettes+=10*count
		else:
			game.shop.canisters[id-OIL]=minf(100,game.shop.canisters[id-OIL]+25.0*count)
	basket.clear()
	game.shop.refresh()
	game.save_game()
	receipt="Оплачено $%d • товаров %d • остаток $%d" % [cost,units,game.money]
	return true

func build(map, at: Vector3) -> void:
	position=at
	var wall := Color("#618284")
	var pine := Color("#82745e")
	var metal := Color("#565c57")
	var cream := Color("#decfae")
	map.solid(at+Vector3(0,1.85,-4.5),Vector3(12,3.7,0.22),wall)
	for side in [-1,1]:
		map.solid(at+Vector3(side*6,1.85,0),Vector3(0.23,3.7,9.2),wall)
		map.solid(at+Vector3(side*3.59,0.49,4.5),Vector3(4.84,0.98,0.20),wall)
		map.box(self,Vector3(side*3.59,1.71,4.50),Vector3(4.84,1.43,0.02),Color.WHITE).material_override=map.surfaces.glass(true)
		for x in [1.20,3.59,5.92]:
			map.box(self,Vector3(side*x,1.71,4.50),Vector3(0.09,1.50,0.16),cream)
		map.box(self,Vector3(side*3.59,0.99,4.52),Vector3(4.94,0.08,0.26),cream)
	map.box(self,Vector3(0,3.06,4.5),Vector3(12,1.29,0.21),wall)
	map.box(self,Vector3(0,0.01,0),Vector3(11.9,0.03,9.0),Color("#797873"))
	map.box(self,Vector3(0,3.79,0.22),Vector3(12.7,0.19,10.45),Color("#474b45"))
	map.box(self,Vector3(0,3.96,0.22),Vector3(12.78,0.16,10.55),Color("#dce4e5"))
	map.box(self,Vector3(0,3.02,4.66),Vector3(6.7,0.76,0.13),Color("#354b42"))
	map.placard(self,Vector3(0,3.02,4.74),"АВТОЗАПЧАСТИ",0.014)
	for x in [-2.7,2.7]:
		map.box(self,Vector3(x,3.50,0.2),Vector3(0.24,0.08,2.3),Color("#fff0cb"))
		var light := OmniLight3D.new()
		light.position=Vector3(x,2.94,0.0)
		light.omni_range=5.8
		light.light_energy=0.76
		light.light_color=Color("#ffe6b9")
		add_child(light)
	map.solid(at+Vector3(-2.74,0.51,-2.91),Vector3(3.9,1.02,0.89),pine)
	map.box(self,Vector3(-2.74,1.05,-2.91),Vector3(4.02,0.1,1.04),cream)
	map.box(self,Vector3(-2.70,1.16,-2.74),Vector3(0.54,0.13,0.40),metal)
	map.box(self,Vector3(-2.70,1.39,-2.93),Vector3(0.46,0.34,0.09),Color("#303e39"))
	map.placard(self,Vector3(-2.70,1.41,-2.87),"КАССА",0.0031)
	map.placard(self,Vector3(-2.74,2.49,-4.35),"КАССА    /    СЕРВИС",0.009)
	# The pegboard and samples sit behind the till, clear of the walking aisle.
	map.box(self,Vector3(1.45,1.88,-4.32),Vector3(3.55,1.58,0.12),pine)
	for i in 5:
		var x := 0.15+0.54*i
		var length := 0.37+i*0.055
		map.box(self,Vector3(x,1.90,-4.19),Vector3(0.055,length,0.04),metal)
		map.cylinder(self,Vector3(x,1.9+length*0.5,-4.17),0.087,0.087,0.058,metal,12).rotation.x=PI/2
		map.box(self,Vector3(x,1.92+length*0.5,-4.13),Vector3(0.063,0.078,0.016),pine)
	map.placard(self,Vector3(1.43,2.52,-4.23),"ИНСТРУМЕНТ",0.0058)
	for side in [-1,1]:
		map.box(self,Vector3(side*5.87,1.06,0),Vector3(0.05,0.17,8.85),cream)
	for i in 3:
		var display := Node3D.new()
		add_child(display)
		var side := -1 if i==0 else 1
		display.position=Vector3(side*5.49,0,AISLES[i].z)
		display.rotation.y=-side*PI/2
		map.obstacles.append(Rect2(at.x+display.position.x-0.44,at.z+display.position.z-1.42,0.88,2.84))
		for x in [-1.34,1.34]:
			map.box(display,Vector3(x,0.98,0),Vector3(0.065,1.96,0.58),metal)
		for layer in 3:
			var y := 0.30+layer*0.57
			map.box(display,Vector3(0,y,0.05),Vector3(2.78,0.06,0.68),pine)
			for j in 5:
				var pos := Vector3((j-2)*0.46,y+0.035,0.10)
				if i==0:
					if layer==0:
						var tyre:=preload("res://vehicle_shape.gd").hoop(display,0.115,0.215,0.105,map.material(Color("#272c2a")))
						tyre.rotation=Vector3(PI/2,0,0)
						tyre.position=pos+Vector3.UP*0.22
					elif layer==1:
						map.cylinder(display,pos+Vector3.UP*0.13,0.14,0.14,0.26,Color("#985f42"),20)
						for ring in 3:
							map.cylinder(display,pos+Vector3.UP*(0.05+ring*0.08),0.148,0.148,0.018,metal,20)
					else:
						map.cylinder(display,pos+Vector3.UP*0.11,0.052,0.052,0.22,Color("#426b9a"),14)
						map.cylinder(display,pos+Vector3.UP*0.27,0.025,0.025,0.10,metal,14)
				elif i==1:
					var hue: Color=Catalog.FLUID_COLORS[j%3]
					map.box(display,pos+Vector3.UP*0.16,Vector3(0.23,0.32,0.16),hue)
					map.box(display,pos+Vector3(0.06,0.34,0),Vector3(0.078,0.05,0.09),metal)
					map.box(display,pos+Vector3(0,0.16,0.086),Vector3(0.16,0.12,0.008),cream)
				elif j<3:
					map.cylinder(display,pos+Vector3.UP*0.10,0.068,0.064,0.20,Color("#765239"),14)
					map.cylinder(display,pos+Vector3.UP*0.24,0.059,0.027,0.08,Color("#765239"),14)
				else:
					map.box(display,pos+Vector3.UP*0.085,Vector3(0.12,0.17,0.06),cream)
		map.placard(display,Vector3(0,2.05,0.22),SECTIONS[i],0.0065)
		preload("res://mesh_batches.gd").pack(display)
	preload("res://mesh_batches.gd").pack(self)

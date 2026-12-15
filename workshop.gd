extends Node3D

const PARTS := [
	["Блок цилиндров", [], 4, "#52646b"],
	["Коленвал", [0], 3, "#a6a296"],
	["Шатуны", [1], 4, "#98795f"],
	["Поршни", [2], 2, "#c2b8a4"],
	["Распредвал", [1], 2, "#a69583"],
	["Поддон", [3, 4], 3, "#555d58"],
	["Головка блока", [3, 4], 4, "#82918d"],
	["Свечи", [6], 4, "#ded4a9"],
	["Впускной коллектор", [6], 2, "#8c8672"],
	["Выпускной коллектор", [6], 2, "#a36a4e"],
	["Стартер", [0], 2, "#575e62"],
	["Генератор", [0], 2, "#a3a29a"],
	["Радиатор", [0], 2, "#535f59"],
	["Аккумулятор", [], 1, "#48564d"],
	["Воздушный фильтр", [8], 1, "#c08a50"]
]
const FLUIDS := ["Масло", "Антифриз", "Топливо"]
const FLUID_COLORS := [Color("#8b6636"), Color("#459b9b"), Color("#ab523e")]
const PORTION := 25.0
const UPGRADES := [
	["Спортивный впуск", 620, "Тяга +46%, выше обороты переключения"],
	["Широкие шины A/T", 730, "Лучше старт на сухом асфальте и тяга на грунте"],
	["Усиленные тормоза", 540, "Тормозное усилие +55%"],
	["Большой радиатор", 480, "Медленнее греется под нагрузкой"],
	["Турбокомпрессор", 1050, "Тяга +75%, длиннее передачи, расход +30%"],
	["Окраска «Хвойная»", 320, "Меняет цвет кузова"],
	["Блок экономичного зажигания", 710, "Расход топлива ниже на 18%"],
	["Равнодлинный выпуск 4–1", 860, "Тяга +25%, выше максимальная скорость"],
	["Масляный охладитель", 590, "Рабочая температура ниже на 9 °C"],
	["Грузовая подвеска",780,"Жёсткость пружин +22%, демпфирование +50%"]
]

const EngineParts := preload("res://engine_parts.gd")
var tuning := preload("res://engine_tuning.gd").new()
var models := EngineParts.new()
var locator: MeshInstance3D
var world
var truck
var bench: Array[Node3D] = []
var fitted: Array[Node3D] = []
var carried: Array[Node3D] = []
var fluids: Array[Node3D] = []
var slots: Array[Vector3] = []
var hand_fluids: Array[Node3D] = []
var fluid_labels: Array[Label3D] = []
var item_homes := {}
var wrench: Node3D
var hand_wrench: Node3D
var bench_marker: Vector3
var bolts: Array[int] = []
var reservoirs: Array[float] = [0.0, 0.0]
var canisters: Array[float] = [100.0, 100.0, 100.0]
var held := -1
var paired := false
var inserted := 0
var templates:Dictionary={}
var kit_pistons: Array[Node3D] = []
const CYLINDERS := [-0.228, -0.076, 0.076, 0.228]

func build(map, vehicle, camera: Node3D) -> void:
	world = map
	models.world = map
	truck = vehicle
	for i in PARTS.size():
		bolts.append(-1)
		var p: Vector3 = world.GARAGE + Vector3(4.53 + (i % 3 - 1) * 0.39, 1.07, -2.95 + (i / 3) * 1.25)
		var a := component(self, p, i)
		bench.append(a)
		if i == 12:
			a.rotation.y = PI/2
		var caption: Label3D = world.placard(a, Vector3(0, 0.23 + (i % 3) * 0.11, 0), str(i + 1), 0.003)
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		var mount: Vector3 = EngineParts.ORIGIN + EngineParts.MOUNTS[i]
		slots.append(mount)
		fitted.append(component(vehicle, mount, i))
		carried.append(component(camera, Vector3(0.43, -0.32, -0.71), i))
		carried.back().scale = Vector3.ONE*0.67
	tuning.build(self)
	for parent in [bench[2],carried[2]]:
		kit_pistons.append(component(parent,EngineParts.MOUNTS[3]-EngineParts.MOUNTS[2],3))
	for template in templates.values(): template.free()
	templates.clear()
	locator = MeshInstance3D.new()
	var halo := TorusMesh.new()
	halo.inner_radius = 0.062
	halo.outer_radius = 0.074
	locator.mesh = halo
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#82e9ce")
	glow.no_depth_test = true
	glow.render_priority = 2
	locator.material_override = glow
	vehicle.add_child(locator)
	for i in 3:
		var item := canister(self, world.GARAGE + Vector3(4.6, 1.18, 3.95 + i * 0.50), i)
		fluids.append(item)
		hand_fluids.append(canister(camera, Vector3(0.39, -0.31, -0.73), i))
		var label: Label3D = world.placard(item, Vector3(0, 0.35, 0), "", 0.0028)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fluid_labels.append(label)
	wrench = make_wrench(self, world.GARAGE + Vector3(4.55, 1.07, 3.32))
	hand_wrench = make_wrench(camera, Vector3(0.42, -0.29, -0.68))
	hand_wrench.rotation.z = -0.42
	for item in bench + fluids + [wrench]:
		item_homes[item] = item.position
	bench_marker = world.GARAGE + Vector3(-2.95, 1.25, 5.5)
	world.box(self, bench_marker - Vector3(0, 0.62, 0), Vector3(1.7, 1.21, 0.67), Color("#655644"))
	world.box(self, bench_marker, Vector3(1.8, 0.09, 0.72), Color("#a18157"))
	world.placard(self, bench_marker + Vector3(0, 0.29, -0.39), "ТЮНИНГ", 0.011, PI)
	refresh()

func canister(parent: Node3D, at: Vector3, id: int) -> Node3D:
	var item := Node3D.new()
	item.position = at
	parent.add_child(item)
	EngineParts.Casting.cover(world,item,Vector3.ZERO,Vector3(0.23,0.34,0.32),FLUID_COLORS[id])
	for x in [-0.038,0.038]:
		EngineParts.Casting.pipe(world,item,[Vector3(x,0.163,0.015),Vector3(x,0.216,0.033),Vector3(x,0.216,0.107),Vector3(x,0.166,0.127)],0.014,FLUID_COLORS[id].darkened(0.18))
	world.cylinder(item,Vector3(0,0.185,-0.094),0.041,0.041,0.03,Color("#363b36"),12)
	for x in [-0.117,0.117]:
		for angle in [-0.67,0.67]:
			var seam:MeshInstance3D=world.box(item,Vector3(x,-0.016,0),Vector3(0.009,0.19,0.012),FLUID_COLORS[id].darkened(0.12))
			seam.rotation.x=angle
	world.placard(item,Vector3(0,0.033,0.163),["МАСЛО","ОЖ","АИ-92"][id],0.001)
	return item

func make_wrench(parent: Node3D, at: Vector3) -> Node3D:
	var tool := Node3D.new()
	tool.position = at
	parent.add_child(tool)
	var steel:=EngineParts.STEEL
	EngineParts.Casting.cover(world,tool,Vector3.ZERO,Vector3(0.255,0.022,0.036),steel)
	models.ring(tool,Vector3(-0.141,0,0),0.040,0.012,steel)
	for side in [-1,1]:
		var jaw:MeshInstance3D=world.box(tool,Vector3(0.143,0,side*0.022),Vector3(0.059,0.027,0.017),steel)
		jaw.rotation.y=-side*0.29
	world.box(tool,Vector3(0.112,0,0),Vector3(0.022,0.027,0.043),steel)
	return tool

func loose_items() -> Array:
	return bench + fluids + [wrench]

func return_items() -> void:
	for item in item_homes:
		item.position = item_homes[item]
	held = -1
	refresh()

func drop_spot_free(at: Vector3) -> bool:
	for item in loose_items():
		if item.visible and item.global_position.y < world.Hills.height(item.global_position) + 0.3:
			var base: Vector3 = item.global_position.slide(Vector3.UP)
			if base.distance_to(at.slide(Vector3.UP)) < 0.37:
				return false
	return true

func drop(at: Vector3) -> bool:
	if held == -1:
		return false
	var item: Node3D = wrench
	if held >= 0:
		item = bench[held]
	elif held <= -3:
		item = fluids[-held - 3]
	item.global_position = at + Vector3.UP * (0.18 if held <= -3 else 0.09)
	held = -1
	refresh()
	return true

func take_fluid(id: int) -> void:
	held = -3 - id
	refresh()

func transfer(id: int, level: float) -> float:
	var moved := minf(PORTION, minf(canisters[id], 100.0 - level))
	canisters[id] -= moved
	refresh()
	return moved

func component(parent: Node3D, at: Vector3, id: int) -> Node3D:
	# A part on the bench, in the hand and under the hood shares mesh
	# resources. Cache the template before adding bench labels or tuning.
	if not templates.has(id):
		var template:=Node3D.new()
		models.build(template,id)
		if id in [2,3,7]:
			for member in template.get_children(): preload("res://mesh_batches.gd").pack(member)
		else:
			preload("res://mesh_batches.gd").pack(template)
		for piece:MeshInstance3D in template.find_children("*","MeshInstance3D",true,false):
			piece.visibility_range_end=48
			piece.visibility_range_end_margin=4
		templates[id]=template
	var node:Node3D=templates[id].duplicate(0)
	node.position=at
	parent.add_child(node)
	return node

func socket() -> Vector3:
	if held == 2 and paired:
		return slots[2] + Vector3(0,0.07,CYLINDERS[inserted])
	return slots[held]

func pair_kit() -> void:
	if held not in [2,3] or bolts[2]>=0 or bolts[3]>=0:
		return
	paired = true
	held = 2
	refresh()

func bolt_point(id: int) -> Vector3:
	var step := clampi(bolts[id],0,PARTS[id][2]-1)
	var offset := Vector3(0,0.037,0)
	if id in [0,5,6]:
		var pattern := [Vector2(-1,-1),Vector2(1,1),Vector2(1,-1),Vector2(-1,1)]
		offset += Vector3(pattern[step].x*0.112,0,pattern[step].y*0.22)
	elif id in [1,2,3,4,7,8,9]:
		offset.z = CYLINDERS[step]
	return truck.to_global(slots[id]+offset)

func refresh() -> void:
	locator.visible = held >= 0 and truck.hood.rotation.x > 0.4
	if held >= 0:
		locator.position = socket()
	for i in PARTS.size():
		bench[i].visible = bolts[i] < 0 and held != i
		fitted[i].visible = bolts[i] >= 0
		carried[i].visible = held == i
	for parent in kit_pistons:
		parent.visible = paired
	if paired:
		bench[3].hide()
		for id in [2,3]:
			fitted[id].visible = inserted > 0
		for i in 4:
			for id in [2,3]:
				fitted[id].get_child(i).visible = i < inserted
			for assembly in [bench[2],carried[2],kit_pistons[0],kit_pistons[1]]:
				assembly.get_child(i).visible = i >= inserted
	else:
		for i in 4:
			for assembly in [fitted[2],fitted[3],bench[2],carried[2]]:
				assembly.get_child(i).show()
	if held == -2 and truck.hood.rotation.x > 0.4:
		for id in PARTS.size():
			if bolts[id] >= 0 and bolts[id] < PARTS[id][2]:
				locator.position = truck.to_local(bolt_point(id))
				locator.show()
				break
	for i in 3:
		fluids[i].visible = held != -3 - i
		hand_fluids[i].visible = held == -3 - i
		fluid_labels[i].text = "%s %d%%" % [FLUIDS[i], ceili(canisters[i])]
	wrench.visible = held != -2
	hand_wrench.visible = held == -2

func assembled() -> bool:
	for i in PARTS.size():
		if bolts[i] < PARTS[i][2]:
			return false
	return reservoirs.all(func(level): return level >= PORTION)

func fastened() -> int:
	var count := 0
	for i in PARTS.size():
		count += int(bolts[i] == PARTS[i][2])
	return count

func missing() -> String:
	for i in PARTS.size():
		if bolts[i] < PARTS[i][2]:
			return PARTS[i][0]
	for i in reservoirs.size():
		if reservoirs[i] < PORTION:
			return FLUIDS[i]
	return ""

func take(i: int) -> String:
	if held != -1 or bolts[i] >= 0:
		return "Сначала освободите руки"
	held = i
	refresh()
	return "В руках • " + PARTS[i][0]

func install() -> String:
	if held < 0:
		return "Возьмите деталь с верстака"
	for dependency in PARTS[held][1]:
		if bolts[dependency] != PARTS[dependency][2]:
			return "Сначала установите и затяните: " + PARTS[dependency][0]
	if held == 2 and bolts[3] < 0:
		if not paired:
			return "Соедините шатуны и поршни на верстаке"
		inserted += 1
		if inserted < 4:
			refresh()
			return "Поршень на месте • следующий цилиндр %d" % (inserted+1)
		bolts[3] = 0
		paired = false
		inserted = 0
	var name_text: String = PARTS[held][0]
	bolts[held] = 0
	held = -1
	refresh()
	return name_text + " на месте. Возьмите ключ и затяните болты"

func tighten(i: int) -> String:
	if held != -2 or bolts[i] < 0:
		return "Нужен гаечный ключ"
	bolts[i] = mini(bolts[i] + 1, PARTS[i][2])
	if i == 2 and bolts[2] == PARTS[2][2] and bolts[3] == 0:
		bolts[3] = PARTS[3][2]
	refresh()
	return "%s   %d/%d" % [PARTS[i][0], bolts[i], PARTS[i][2]]

func remove(i: int) -> String:
	if held != -2:
		return "Чтобы снять деталь, возьмите ключ"
	for j in PARTS.size():
		if bolts[j] >= 0 and i in PARTS[j][1]:
			return "Сначала снимите: " + PARTS[j][0]
	bolts[i] -= 1
	if bolts[i] < 0:
		bench[i].position = item_homes[bench[i]]
	refresh()
	return "%s: %s" % [PARTS[i][0], "на верстаке" if bolts[i] < 0 else "болт ослаблен"]

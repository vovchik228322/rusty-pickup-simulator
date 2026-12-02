extends Node3D

const PARTS := [
	["Блок цилиндров", [], 4, "#52646b"],
	["Коленвал", [0], 3, "#a6a296"],
	["Шатуны", [1], 2, "#98795f"],
	["Поршни", [2], 2, "#c2b8a4"],
	["Распредвал", [1], 2, "#a69583"],
	["Поддон", [3, 4], 3, "#555d58"],
	["Головка блока", [3, 4], 4, "#82918d"],
	["Свечи", [6], 2, "#ded4a9"],
	["Впускной коллектор", [6], 2, "#8c8672"],
	["Выпускной коллектор", [6], 2, "#a36a4e"],
	["Стартер", [0], 2, "#575e62"],
	["Генератор", [0], 2, "#a3a29a"],
	["Радиатор", [0], 2, "#535f59"],
	["Аккумулятор", [], 1, "#48564d"],
	["Воздушный фильтр", [8], 1, "#c08a50"]
]
const FLUIDS := ["Масло", "Антифриз", "Топливо"]
const UPGRADES := [
	["Спортивный впуск", 620, "Разгон +35%, предельная скорость выше"],
	["Грязевые шины", 730, "Лучше держат поворот и тянут на грунте"],
	["Усиленные тормоза", 540, "Тормозное усилие +55%"],
	["Большой радиатор", 480, "Медленнее греется под нагрузкой"],
	["Турбокомпрессор", 1050, "Разгон +55%, выше расход топлива"],
	["Окраска «Хвойная»", 320, "Меняет цвет кузова"]
]

var world
var truck
var bench: Array[Node3D] = []
var fitted: Array[Node3D] = []
var carried: Array[Node3D] = []
var fluids: Array[Node3D] = []
var slots: Array[Vector3] = []
var wrench: Node3D
var bench_marker: Vector3
var bolts: Array[int] = []
var liquid: Array[bool] = [false, false, false]
var held := -1

func build(map, vehicle, camera: Camera3D) -> void:
	world = map
	truck = vehicle
	for i in PARTS.size():
		bolts.append(-1)
		var p: Vector3 = world.GARAGE + Vector3(4.53 + (i % 3 - 1) * 0.39, 1.07, -2.95 + (i / 3) * 1.25)
		var a := component(self, p, i)
		bench.append(a)
		var caption: Label3D = world.placard(a, Vector3(0, 0.23 + (i % 3) * 0.11, 0), str(i + 1), 0.003)
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		var mount := Vector3((i % 3 - 1) * 0.40, 1.13 + (i % 2) * 0.095, -1.02 - (i / 3) * 0.246)
		slots.append(mount)
		fitted.append(component(vehicle, mount, i))
		carried.append(component(camera, Vector3(0.43, -0.32, -0.71), i))
	for i in 3:
		var color: Color = [Color("#8b6636"), Color("#459b9b"), Color("#ab523e")][i]
		var item := Node3D.new()
		item.position = world.GARAGE + Vector3(4.6, 1.18, 3.95 + i * 0.50)
		add_child(item)
		world.box(item, Vector3.ZERO, Vector3(0.23, 0.34, 0.32), color)
		world.box(item, Vector3(0, 0.195, -0.08), Vector3(0.12, 0.075, 0.10), Color("#363b36"))
		fluids.append(item)
	wrench = Node3D.new()
	wrench.position = world.GARAGE + Vector3(4.55, 1.07, 3.32)
	add_child(wrench)
	world.box(wrench, Vector3.ZERO, Vector3(0.29, 0.045, 0.07), Color("#bbb9ad"))
	world.cylinder(wrench, Vector3(0.15, 0.005, 0), 0.08, 0.08, 0.045, Color("#c4c0af"), 7)
	bench_marker = world.GARAGE + Vector3(-2.95, 1.25, 5.5)
	world.box(self, bench_marker - Vector3(0, 0.62, 0), Vector3(1.7, 1.21, 0.67), Color("#655644"))
	world.box(self, bench_marker, Vector3(1.8, 0.09, 0.72), Color("#a18157"))
	world.placard(self, bench_marker + Vector3(0, 0.29, -0.39), "ТЮНИНГ", 0.011, PI)
	refresh()

func component(parent: Node3D, at: Vector3, id: int) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	var tint := Color(PARTS[id][3])
	if id in [1, 4, 10, 11]:
		var shaft: MeshInstance3D = world.cylinder(node, Vector3.ZERO, 0.073, 0.073, 0.31, tint, 9)
		shaft.rotation.z = PI / 2
		for i in 3:
			var disc: MeshInstance3D = world.cylinder(node, Vector3((i - 1) * 0.08, 0, 0), 0.10, 0.10, 0.028, tint.lightened(0.19), 9)
			disc.rotation.z = PI / 2
	elif id in [2, 3, 7, 8, 9]:
		for i in 3:
			world.cylinder(node, Vector3((i - 1) * 0.094, 0, 0), 0.044, 0.044, 0.14, tint, 8)
		if id in [2, 8, 9]:
			world.box(node, Vector3(0, 0.055, 0.045), Vector3(0.27, 0.05, 0.09), tint)
	else:
		world.box(node, Vector3.ZERO, Vector3(0.29, 0.15, 0.18), tint)
		for i in 5:
			world.box(node, Vector3((i - 2) * 0.052, 0.081, 0), Vector3(0.015, 0.028, 0.155), tint.lightened(0.26))
	return node

func refresh() -> void:
	for i in PARTS.size():
		bench[i].visible = bolts[i] < 0 and held != i
		fitted[i].visible = bolts[i] >= 0
		carried[i].visible = held == i

func assembled() -> bool:
	for i in PARTS.size():
		if bolts[i] < PARTS[i][2]:
			return false
	return liquid.all(func(filled): return filled)

func fastened() -> int:
	var count := 0
	for i in PARTS.size():
		count += int(bolts[i] == PARTS[i][2])
	return count

func missing() -> String:
	for i in PARTS.size():
		if bolts[i] < PARTS[i][2]:
			return PARTS[i][0]
	for i in 3:
		if not liquid[i]:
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
	var name_text: String = PARTS[held][0]
	bolts[held] = 0
	held = -1
	refresh()
	return name_text + " на месте. Возьмите ключ и затяните болты"

func tighten(i: int) -> String:
	if held != -2 or bolts[i] < 0:
		return "Нужен гаечный ключ"
	bolts[i] = mini(bolts[i] + 1, PARTS[i][2])
	return "%s   %d/%d" % [PARTS[i][0], bolts[i], PARTS[i][2]]

func remove(i: int) -> String:
	if held != -2:
		return "Чтобы снять деталь, возьмите ключ"
	for j in PARTS.size():
		if bolts[j] >= 0 and i in PARTS[j][1]:
			return "Сначала снимите: " + PARTS[j][0]
	bolts[i] -= 1
	refresh()
	return "%s: %s" % [PARTS[i][0], "на верстаке" if bolts[i] < 0 else "болт ослаблен"]

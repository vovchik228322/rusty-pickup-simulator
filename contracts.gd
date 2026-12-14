extends RefCounted

const World := preload("res://world.gd")
# Route entries give the destination, action text, interaction mode and cargo state en route.
const Sites := preload("res://district_sites.gd")
const LIST := [
	{"name": "Мешки для фермы", "reward": 680, "route": [
		[World.STOPS[0], "Ферма • сдать мешки", false, true]]},
	{"name": "Запчасти для лесопилки", "reward": 910, "route": [
		[World.STOPS[1], "Лесопилка • передать запчасти", false, true]]},
	{"name": "Доски для причала", "reward": 1190, "route": [
		[World.STOPS[2], "Причал • выгрузить доски", false, true]]},
	{"name": "Обратный рейс за пиломатериалами", "reward": 1650, "route": [
		[World.STOPS[1], "Лесопилка • загрузить брус", false, false],
		[World.STOPS[0], "Ферма • разгрузить брус", false, true]]},
	{"name": "Курьер • подпись механика", "reward": 790, "route": [
		[World.SHOP + Vector3(3,0,-2), "Сервис • забрать акт пешком", true, false],
		[World.DEPOT + Vector3(-3,0,-2), "Склад • передать акт пешком", true, false]]},
	{"name": "Срочно • фильтры для АЗС", "reward": 980, "seconds": 90, "route": [
		[World.GAS + Vector3(-4,0,1), "АЗС «Север» • доставить фильтры", false, true]]},
	{"name": "Попутчица • последняя электричка", "kind": "taxi", "reward": 1250, "route": [
		[World.GAS + Vector3(5,0,4), "АЗС • посадить попутчицу", false, false],
		[World.STOPS[2], "Причал • высадить пассажирку", false, false]]},
	{"name": "Грунтовый спринт • Сосновый гребень", "kind": "rally", "seconds": 115, "reward": 1850, "route": [
		[Vector3(2.45,0,-225), "Створ 1/4 • шоссе", false, false],
		[Vector3(2.45,0,-340), "Створ 2/4 • поворот к озеру", false, false],
		[Vector3(85,0,-347), "Створ 3/4 • первый гребень", false, false],
		[Vector3(225,0,-347), "Створ 4/4 • финиш на спуске", false, false]]},
	{"name": "Техпомощь • мотор заглох", "kind": "rescue", "reward": 1450, "route": [
		[World.SHOP + Vector3(3,0,-2), "Сервис • взять пусковой комплект", true, false],
		[Vector3(-8,0,-311.9), "Обочина • запустить универсал", true, false]]},
	{"name": "Стекло для лодочной станции", "kind": "glass", "reward": 1600, "route": [
		[World.STOPS[2], "Причал • сдать оконные стёкла", false, false]]},
	{"name": "Заказные письма", "kind": "mail", "office": "post", "foot": true, "reward": 470, "route": [
		[Sites.PRESS, "Почта • поставить штемпель на письма", true, false, "stamp"],
		[World.SHOP+Vector3(3,0,-2), "Сервис • вручить механику письмо", true, false],
		[World.STOPS[0]+Vector3(0,0,-2), "Ферма • получить подпись хозяйки", true, false]]},
	{"name": "Проверка резервного насоса", "kind": "pump", "office": "water", "foot": true, "reward": 540, "route": [
		[Sites.VALVE, "Машинный зал • открыть впускной вентиль", true, false, "prime"],
		[Sites.SWITCH, "Щит управления • включить насос", true, false, "start"],
		[Sites.OUTLET, "Наружный выпуск • проверить напор", true, false, "sample"]]},
	{"name": "Фланцы для водокачки", "kind": "flanges", "office": "water", "reward": 1390, "route": [
		[World.STOPS[2], "Причал • загрузить ящик фланцев", false, false],
		[Sites.DOCK, "Насосная • выгрузить фланцы во дворе", false, true],
		[Sites.PRESS, "Почта • заверить накладную", true, false, "stamp"]]},
	{"name": "Кольцевой рейс • шины и фильтры", "reward": 2450, "route": [
		[World.Hills.WEST_SERVICE+Vector3(4,0,2), "Сервис «Запад» • сдать шины", false, true],
		[World.Hills.EAST_GAS+Vector3(-4,0,1), "АЗС «Восток» • выгрузить фильтры", false, true],
		[World.DEPOT, "Склад • сдать накладную", false, false]]}
]

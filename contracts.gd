extends RefCounted

const World := preload("res://world.gd")
# Route entries give the destination, action text, interaction mode and cargo state en route.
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
		[World.GAS + Vector3(-4,0,1), "АЗС «Север» • доставить фильтры", false, true]]}
]

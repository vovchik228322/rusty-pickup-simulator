extends RefCounted

const MINT:=Color("#89dfbf")
const GOLD:=Color("#ffbd71")
const WHITE:=Color("#fff3da")
const FADED:=Color("#b7c8c0")

static func metric(hud,row,caption:String,value:String,tint:Color) -> void:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#243733")
	style.border_color=tint
	style.border_width_left=3
	style.content_margin_top=8
	style.content_margin_bottom=8
	style.content_margin_left=15
	panel.add_theme_stylebox_override("panel",style)
	row.add_child(panel)
	var col:=VBoxContainer.new()
	panel.add_child(col)
	col.add_child(hud.label(caption,14,FADED))
	col.add_child(hud.label(value,24,tint))

static func show_page(game,which:String) -> void:
	var hud=game.hud
	var work=game.work
	var cash=game.wallet
	var day:int=cash.day
	var count:int=work.basket.size()
	var row:HBoxContainer=hud.action_row()
	if which in ["wallet","ledger"]:
		metric(hud,row,"НА РУКАХ","$%d"%cash.balance,WHITE)
		metric(hud,row,"ДОХОД ЗА ДЕНЬ","+$%d"%cash.income,MINT)
		metric(hud,row,"РАСХОДЫ","−$%d"%cash.expenses,GOLD)
		metric(hud,row,"ИТОГ ДНЯ","$%+d"%(cash.income-cash.expenses),MINT if cash.income>=cash.expenses else GOLD)
		if which=="ledger":
			hud.button("← К подработкам",game.menu.bind("wallet"))
			cash.statement(hud)
			return
		var tabs:HBoxContainer=hud.action_row()
		hud.button("История операций",game.menu.bind("ledger"),false,tabs)
		hud.button("Карта округа",game.menu.bind("map"),false,tabs)
		var heading:Label=hud.label("День %d   /   %s     •     Спрос +35%%   %s"%[day,cash.time_of_day(game.clock),work.MARKETS[work.demand(day)]],18,GOLD)
		tabs.add_child(heading)
		hud.content.add_child(hud.label("ПОДРАБОТКИ     /     Нажмите на место, чтобы поставить метку",16,FADED))
		var lot: String="свободен" if work.batch<0 else ("готов к розливу" if work.remaining==0 else "ещё %d с"%ceili(work.remaining))
		var idx:int=work.nearest(game)
		var value:int=work.sale_value(day,0)+work.sale_value(day,1)+work.sale_value(day,2)
		for pair in [
			["bank","Рыбалка   /   Причал","садок %d из %d   •   на ферме $%d/кг"%[count,work.capacity(),work.rate(day,0)]],
			["still","Самогон   /   За гаражом","%s   •   в рюкзаке %d бут."%[lot,work.bottles[0]+work.bottles[1]]],
			["vendor","Лавка   /   Ферма","$%d и $%d за бутылку   •   к продаже $%d"%[work.rate(day,1),work.rate(day,2),value]],
			["scrap","Ближайший лом","%d кг   •   заберите бесплатно"%work.SCRAP[idx][1] if idx>=0 else "всё собрано до полуночи"],
			["salvage","Приём лома   /   Склад","с собой %d кг   •   $%d/кг   •   к продаже $%d"%[work.scrap_kg,work.rate(day,3),work.sale_value(day,3)]]
		]:
			hud.button("%s     →     %s"%[pair[1],pair[2]],work.locate.bind(game,pair[0]),pair[0]=="scrap" and idx<0)
		var best:int=cash.special()
		hud.paragraph("Заказ дня    •    %s    /    $%d    •    %s"%[game.JOBS[best].name,cash.quote(best),"первый рейс +25%" if cash.multiplier(best)>100 else "бонус получен"])
		hud.paragraph("Повторные рейсы оплачиваются по 80% и 60% базовой ставки. Скупщики берут по полной цене первые 6 рыб, 8 бутылок каждого вида и 50 кг лома за день, затем по 65%. Спрос и лимиты меняются в полночь.")
		return
	metric(hud,row,"БАЛАНС","$%d"%cash.balance,WHITE)
	metric(hud,row,"ДЕНЬ %d"%day,cash.time_of_day(game.clock),GOLD)
	metric(hud,row,"СПРОС +35%",work.MARKETS[work.demand(day)],MINT)
	match which:
		"bank":
			hud.paragraph("Удочка и наживка бесплатны. Дождитесь поклёвки и нажмите E. Подтягивайте леску, чередуя нажатие и отпускание E. Держите натяжение в зелёной зоне. Q сматывает удочку.")
			hud.button("Забросить   •   садок %d из %d"%[count,work.capacity()],work.catch_game.cast.bind(game),count>=work.capacity())
			hud.button("Сдать весь улов на причале   •   $%d"%work.sale_value(day,0,true),work.sell.bind(game,0,true),count==0)
			hud.button("Отметить ферму   •   за тот же улов $%d"%work.sale_value(day,0),work.locate.bind(game,"vendor"))
			hud.button("Спиннинг и садок на 8 рыб   •   "+("куплено" if work.tackle else "$190"),work.buy_tackle.bind(game),work.tackle or cash.balance<190)
			hud.paragraph("Со спиннингом клюёт быстрее. Повышается шанс вытащить судака или щуку.")
		"still":
			if work.batch>=0:
				hud.paragraph("В работе • %s. До розлива %d с. Когда загорится зелёная лампа, подойдите к аппарату и нажмите E в зелёной зоне шкалы."%[work.RECIPES[work.batch][0],ceili(work.remaining)])
			else:
				hud.paragraph("В цену входят сырьё и тара. Запустите партию и возвращайтесь на розлив, когда загорится зелёная лампа. Нажмите E в зелёной зоне для пяти бутылок. При промахе получится три.")
				var full:bool=work.bottles[0]+work.bottles[1]>work.BOTTLE_LIMIT-5
				for i in work.RECIPES.size():
					var recipe:Array=work.RECIPES[i]
					hud.button("%s    •    $%d    /    %d с    /    сегодня до $%d за бутылку"%[recipe[0],recipe[1],recipe[2],work.rate(day,i+1)],work.begin_batch.bind(game,i),full or cash.balance<recipe[1])
				if full: hud.paragraph("Освободите место в рюкзаке для пяти бутылок.")
			hud.button("Отметить лавку на ферме",work.locate.bind(game,"vendor"))
		"vendor","salvage":
			for id in ([3] if which=="salvage" else [0,1,2]):
				var quantity:int=[count,work.bottles[0],work.bottles[1],work.scrap_kg][id]
				var desc:String="%d шт."%quantity if id!=3 else "%d кг"%quantity
				hud.button("%s   •   %s   /   Сдать за $%d"%[work.BUYERS[id],desc,work.sale_value(day,id)],work.sell.bind(game,id),quantity==0)
			if which=="salvage":
				hud.paragraph("Собирайте оранжевые ящики у дорог и построек клавишей E. Каждую полночь появляются новые партии.")
				hud.button("Показать ближайший ящик",work.locate.bind(game,"scrap"),work.nearest(game)<0)
			else:
				hud.paragraph("Лавка принимает рыбу по весу и оба вида самогона. Расценки и остатки в рюкзаке — в кошельке (N).")
	if which in ["bank","vendor"] and count>0:
		var lines:=PackedStringArray()
		for item in work.basket: lines.append("%s %d г"%[work.FISH[item[0]],item[1]])
		hud.paragraph("В садке    •    "+"   /   ".join(lines))

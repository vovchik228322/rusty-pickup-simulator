extends Node3D

const World:=preload("res://world.gd")
const Models:=preload("res://work_models.gd")
const STATION:=Vector3(17,0,18.55)
const BANK:=Vector3(284,0,-365)
const FARM:=Vector3(14,0,-268.9)
const YARD:=Vector3(24.4,0,-51.1)
const SITES:={"bank":BANK,"still":STATION,"vendor":FARM,"salvage":YARD}
const TITLES:={"bank":"Рыбалка","still":"Самогонный аппарат","vendor":"Лавка на ферме","salvage":"Приёмный двор"}
const SCRAP:=[
	[Vector3(9,0,5),4],[Vector3(12,0,-53),6],[Vector3(-25,0,-120),5],
	[Vector3(21,0,-187),4],[Vector3(26,0,-264),7],[Vector3(-25,0,-447),8],
	[Vector3(275,0,-355),7],[Vector3(-743,0,16),10],[Vector3(741,0,6),10]
]
const RECIPES:=[["Классический",38,65],["Ягодный",72,100]]
const MARKETS:=["рыба","самогон","металлолом"]
const FISH:=["Окунь","Судак","Щука"]
const BUYERS:=["Улов","Классический","Ягодный","Металлолом"]
const BOTTLE_LIMIT:=15
var catch_game:=preload("res://angling.gd").new()
var models:=Models.new()
var basket: Array=[]
var bottles: Array[int]=[0,0]
var batch:=-1
var remaining:=0.0
var phase:=0.0
var scrap_kg:=0
var collected:=0
var sold: Array[int]=[0,0,0,0]
var tackle:=false
var meter:Control
var bar:ColorRect
var safe:ColorRect
var pointer:ColorRect
var info:Label

func build(game) -> void:
	add_child(models)
	models.build(game.world,self)
	add_child(catch_game)
	catch_game.build(game.world)
	meter=Control.new()
	game.hud.hud.add_child(meter)
	meter.position=Vector2(424,462)
	for box in [ColorRect.new(),ColorRect.new(),ColorRect.new()]:
		meter.add_child(box)
		box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar=meter.get_child(0)
	safe=meter.get_child(1)
	pointer=meter.get_child(2)
	bar.size=Vector2(432,13)
	bar.color=Color("#142d30")
	safe.color=Color("#57d7a4")
	pointer.size=Vector2(5,25)
	pointer.color=Color("#ffce6d")
	info=game.hud.label("",18)
	info.position=Vector2(-144,20)
	info.size.x=720
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	meter.add_child(info)
	meter.hide()

func snapshot() -> Dictionary:
	return {"fish":basket,"bottles":bottles,"batch":batch,"remaining":remaining,"phase":phase,
		"kg":scrap_kg,"collected":collected,"sold":sold,"tackle":tackle}

func restore(game,data:Dictionary) -> void:
	stop_fishing(game,"")
	tackle=bool(data.get("tackle",false))
	basket=[]
	if data.get("fish") is Array:
		for item in data.fish:
			if item is Array and item.size()==2 and str(item[0]).is_valid_float() and int(item[0]) in [0,1,2] and str(item[1]).is_valid_float():
				basket.append([int(item[0]),clampi(int(item[1]),200,3500)])
			if basket.size()>=capacity(): break
	bottles=[0,0]
	sold=[0,0,0,0]
	for key in ["bottles","sold"]:
		var values: Array=bottles if key=="bottles" else sold
		if data.get(key) is Array:
			for i in mini(data[key].size(),values.size()):
				values[i]=clampi(int(data[key][i]),0,BOTTLE_LIMIT if key=="bottles" else 99999)
	bottles[1]=mini(bottles[1],BOTTLE_LIMIT-bottles[0])
	batch=clampi(int(data.get("batch",-1)),-1,RECIPES.size()-1)
	remaining=clampf(float(data.get("remaining",0)),0,RECIPES[batch][2]) if batch>=0 else 0.0
	phase=fposmod(float(data.get("phase",0)),2.0)
	scrap_kg=clampi(int(data.get("kg",0)),0,9999)
	collected=int(data.get("collected",0))&((1<<SCRAP.size())-1)
	models.refresh(self)

func new_day() -> void:
	collected=0
	sold.fill(0)
	models.refresh(self)

func capacity() -> int:
	return 8 if tackle else 4

func demand(day:int) -> int:
	return (day-1)%3

func rate(day:int,id:int) -> int:
	var price: int=[44,36,52,7][id]
	if demand(day)==[0,1,1,2][id]: price=roundi(price*1.35)
	return price

# High price applies to the first units sold today, wherever the sale takes place.
func sale_value(day:int,id:int,local:=false) -> int:
	var count: int=[basket.size(),bottles[0],bottles[1],scrap_kg][id]
	var price:=rate(day,id)
	var total:=0
	for i in count:
		var factor:=1.0 if sold[id]+i<[6,8,8,50][id] else 0.65
		if id==0: factor*=basket[i][1]/1000.0
		if local: factor*=0.68
		total+=maxi(1,roundi(price*factor))
	return total

func sell(game,id:int,local:=false) -> bool:
	if id<0 or id>3 or (local and id!=0): return false
	var site: String="bank" if local else ("salvage" if id==3 else "vendor")
	if not here(game,site): return false
	var amount:=sale_value(game.wallet.day,id,local)
	if amount<=0: return false
	var count: int=[basket.size(),bottles[0],bottles[1],scrap_kg][id]
	if id==0: basket.clear()
	elif id==3: scrap_kg=0
	else: bottles[id-1]=0
	sold[id]+=count
	game.wallet.record(amount,BUYERS[id]+" • "+TITLES[site],game.clock)
	game.hud.hide_menu()
	game.hud.toast("%s • продано %d %s • +$%d"%[BUYERS[id],count,"кг" if id==3 else "шт.",amount])
	game.save_game()
	return true

func hands_free(game) -> bool:
	return not game.driving and not game.riding and game.shop.held==-1 and not game.relay.equipped and game.life.active.is_empty()

func here(game,site:String) -> bool:
	return hands_free(game) and game.hunter.position.distance_to(SITES[site])<2.25 and not fishing()

func nearest(game) -> int:
	var at: Vector3=game.truck.position if game.driving else (game.moped.position if game.riding else game.hunter.position)
	var best:=INF
	var found:=-1
	for i in SCRAP.size():
		if collected&(1<<i): continue
		var d:=at.distance_squared_to(models.piles[i].position)
		if d<best:
			best=d
			found=i
	return found

func locate(game,site:String) -> void:
	if site=="scrap":
		var index:=nearest(game)
		if index<0: return
		game.waypoint=models.piles[index].position
		game.waypoint_name="Лом"
	else:
		game.waypoint=SITES[site]
		game.waypoint_name=TITLES[site]
	game.save_game()
	game.hud.hide_menu()
	game.hud.toast("Метка на карте • "+game.waypoint_name)

func choose(game) -> void:
	if fishing(): return
	for site in SITES:
		if game.hunter.position.distance_to(SITES[site])<2.25:
			var title: String=TITLES[site]
			if site=="still" and batch>=0: title="Розлив • нажмите в зелёной зоне" if remaining<=0 else "Партия готовится • %d с"%ceili(remaining)
			game.set_target(site,-1,title)
			return
	var idx:=nearest(game)
	if idx>=0 and game.hunter.position.distance_to(models.piles[idx].position)<1.9:
		game.set_target("scrap",idx,"Забрать лом • %d кг"%SCRAP[idx][1])

func interact(game) -> void:
	if not hands_free(game):
		game.hud.toast("Сначала освободите руки")
		return
	if game.target=="scrap":
		var idx: int=game.target_id
		if idx<0 or idx>=SCRAP.size() or collected&(1<<idx) or game.hunter.position.distance_to(models.piles[idx].position)>=1.9: return
		collected|=1<<idx
		scrap_kg+=SCRAP[idx][1]
		models.refresh(self)
		if game.waypoint_name.begins_with("Лом") and game.waypoint.distance_to(models.piles[idx].position)<0.1:
			game.waypoint=Vector3.INF
			game.waypoint_name=""
		game.hud.toast("Лом +%d кг • всего %d кг. Сдать у склада • N"%[SCRAP[idx][1],scrap_kg])
		game.save_game()
	elif game.target=="still" and batch>=0 and remaining<=0:
		bottle(game)
	elif here(game,game.target):
		game.menu(game.target)

func begin_batch(game,id:int) -> bool:
	if id<0 or id>1 or not here(game,"still") or batch!=-1 or bottles[0]+bottles[1]>BOTTLE_LIMIT-5: return false
	if not game.wallet.record(-RECIPES[id][1],"Сырьё • "+RECIPES[id][0],game.clock): return false
	batch=id
	remaining=RECIPES[id][2]
	phase=0
	models.refresh(self)
	game.save_game()
	game.hud.hide_menu()
	game.hud.toast("Партия запущена • %d с. Можно уехать по делам."%remaining)
	return true

func bottle(game) -> bool:
	if not here(game,"still") or batch<0 or remaining>0: return false
	var amount:=5 if absf(phase-1.0)<=0.20 else 3
	if bottles[0]+bottles[1]+amount>BOTTLE_LIMIT: return false
	bottles[batch]+=amount
	game.hud.toast("%s • %d бут.   /   Продажа на ферме (N)"%[RECIPES[batch][0],amount])
	batch=-1
	models.refresh(self)
	meter.hide()
	game.save_game()
	return true

func advance(game,dt:float,pressed:bool) -> void:
	if batch>=0:
		if remaining>0:
			remaining=maxf(0,remaining-dt)
			models.steam.rotation.y+=dt
			if remaining==0:
				models.refresh(self)
				game.hud.toast("Самогон готов к розливу • вернитесь к гаражу")
				game.save_game()
		elif here(game,"still"):
			phase=fposmod(phase+dt*0.82,2.0)
	if fishing(): catch_game.advance(game,dt,pressed)

func fishing() -> bool:
	return catch_game.state!=0

func stop_fishing(game,text:String) -> void:
	catch_game.stop(game,text)
	catch_game.card.hide()
	catch_game.flash=0.0
	meter.hide()

func buy_tackle(game) -> bool:
	if not here(game,"bank") or tackle or not game.wallet.record(-190,"Спиннинг и большой садок",game.clock): return false
	tackle=true
	game.save_game()
	game.menu("bank")
	return true

func gauge(value:float,lo:float,hi:float,text:String) -> void:
	meter.show()
	safe.position.x=lo*432
	safe.size=Vector2((hi-lo)*432,13)
	pointer.position=Vector2(430*clampf(value,0,1),-6)
	info.text=text

func display(game) -> void:
	meter.hide()
	if fishing():
		catch_game.display(game)
	elif game.target=="still" and batch>=0 and remaining<=0 and hands_free(game):
		gauge(1.0-absf(phase-1.0),0.80,1.0,"В зелёной зоне 5 бутылок, за её пределами 3")

func page(game,which:String) -> void:
	preload("res://work_pages.gd").show_page(game,which)

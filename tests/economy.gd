extends SceneTree

const Game:=preload("res://game.gd")
var g:=Game.new()
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

func approach(at:Vector3,offset:=1.52) -> void:
	g.hud.hide_menu()
	g.hunter.position=at+Vector3.BACK*offset
	g.pitch=-0.16
	g.yaw=0
	g.update_camera()
	g.choose_target()

func click(words:String) -> void:
	for node in g.hud.content.find_children("*","Button",true,false):
		if node.text.begins_with(words) and not node.disabled:
			node.pressed.emit()
			return
	check(false,"Missing button in "+g.hud.mode+" • "+words)

func run() -> void:
	root.add_child(g)
	g.set_physics_process(false)
	g.save_path="user://economy-test.json"
	g.new_game()
	var w:=g.work
	var cash:=g.wallet
	var hook:=w.catch_game
	hook.rng.seed=451
	check(g.money==220 and cash.income==0 and cash.expenses==0,"Opening balance")
	g.key(KEY_M)
	var map=g.hud.content.get_child(0).get_child(0)
	map.toggle_work()
	check(map.spots.size()==13,"Map should show four workplaces and nine scrap piles")
	map.select_at(map.project(w.BANK))
	check(g.waypoint==w.BANK,"Fishing waypoint selected wrong location")
	map.toggle_work()
	check(map.spots.size()==11,"Could not restore usual map")
	g.key(KEY_M)
	g.key(KEY_N)
	check(g.hud.mode=="wallet","Wallet hotkey")
	click("Ближайший лом")
	check(g.waypoint==w.models.piles[0].position,"Route to closest pile")
	check(not w.begin_batch(g,0) and not w.sell(g,0) and not hook.cast(g),"Remote interaction")
	for key in w.SITES:
		approach(w.SITES[key],0.0 if key=="bank" else 1.52)
		check(g.can_walk(g.hunter.position) and g.target==key,"Worksite inaccessible: "+key)
		g.interact()
		check(g.hud.mode==key,"Did not open: "+key)
	g.hud.hide_menu()
	for i in w.SCRAP.size():
		var p:Vector3=w.models.piles[i].position
		approach(p,0.82)
		check(g.can_walk(g.hunter.position) and g.target=="scrap","Scrap inaccessible: "+str(i))
		var kg:=w.scrap_kg
		g.interact()
		g.interact()
		check(w.scrap_kg==kg+w.SCRAP[i][1] and not w.models.piles[i].visible,"Duplicate or missing scrap")
	check(g.load_game() and w.nearest(g)==-1 and w.scrap_kg==61 and w.models.piles.all(func(p):return not p.visible),"Save lost scrap")
	approach(w.YARD)
	g.interact()
	click("Металлолом")
	check(g.money==220+50*7+11*5 and not w.sell(g,3),"Scrap quote, reduced rate or double sale")
	approach(w.STATION)
	g.interact()
	var before:=g.money
	click("Ягодный")
	check(w.batch==1 and not w.begin_batch(g,0) and g.money==before-72,"Batch paid twice")
	w.advance(g,37,false)
	g.save_game()
	w.advance(g,5,false)
	check(g.load_game() and w.remaining==63 and not w.bottle(g),"Batch timer lost on load")
	approach(w.BANK,0)
	g.interact()
	click("Забросить")
	check(w.fishing() and hook.rod.is_visible_in_tree(),"Cast without a truck")
	w.advance(g,5.1,false)
	check(hook.state==hook.BITE,"No bite")
	w.advance(g,2,false)
	check(not w.fishing() and w.basket.is_empty(),"Missed strike paid")
	check(hook.cast(g),"Second cast failed")
	w.advance(g,5.1,false)
	w.advance(g,0.1,true)
	for i in 180: w.advance(g,1.0/60,true)
	check(not w.fishing() and w.basket.is_empty(),"Cannot break line")
	check(hook.cast(g),"Third cast failed")
	w.advance(g,5.1,false)
	w.advance(g,0.07,true)
	for i in 450:
		if not w.fishing(): break
		w.advance(g,1.0/60,hook.tension<0.6)
	check(w.basket.size()==1 and not w.fishing(),"Reeling did not land fish")
	var price:=w.sale_value(1,0)
	check(g.load_game() and w.basket.size()==1 and w.sale_value(1,0)==price,"Fish lost on reload")
	check(price>w.sale_value(1,0,true),"Pier must pay less than farm")
	check(not w.sell(g,0),"Sale from wrong market")
	check(w.buy_tackle(g) and not w.buy_tackle(g) and w.capacity()==8,"Tackle purchase")
	w.advance(g,65,false)
	approach(w.STATION)
	w.advance(g,1.20,false)
	g.update_hud()
	check(w.meter.visible and w.models.product.visible,"Bottling cues")
	g.interact()
	check(w.bottles[1]==5 and w.batch==-1 and not w.bottle(g),"Perfect pour")
	check(w.begin_batch(g,0),"Second batch locked")
	w.advance(g,70,false)
	g.interact()
	check(w.bottles[0]==3 and g.load_game() and w.bottles[1]==5 and w.bottles[0]==3 and w.tackle,"Bottle counts lost")
	approach(w.FARM)
	before=g.money
	g.interact()
	click("Улов")
	check(w.sell(g,1) and w.sell(g,2) and not w.sell(g,2) and not w.sell(g,0),"Market consumed items twice")
	check(g.money==before+price+3*36+5*52 and g.money==220+cash.income-cash.expenses,"Unbalanced ledger")
	g.key(KEY_N)
	click("История операций")
	check(g.hud.mode=="ledger" and cash.logbook[0][4]==g.money,"Ledger is stale")
	g.hud.hide_menu()
	check(g.load_game() and cash.logbook.size()==7 and w.sold[2]==5,"Log restore")
	var old_total:=cash.all_income
	for i in g.shop.PARTS.size(): g.shop.bolts[i]=g.shop.PARTS[i][2]
	g.shop.reservoirs.fill(100)
	g.truck.position=g.World.DEPOT
	check(g.accept(1) and g.reward_due()==625,"Daily bonus not quoted")
	g.clock=0.74999
	g.advance_clock(0.001)
	check(g.load_game() and cash.day==2 and cash.income==0 and cash.expenses==0 and cash.all_income==old_total and w.nearest(g)>=0 and w.sold.max()==0,"Midnight reset")
	check(w.rate(2,2)>w.rate(1,2) and g.reward_due()==625,"Demand or locked rate")
	g.truck.position=g.destination()
	before=g.money
	check(g.deliver() and g.money==before+625 and cash.quote(1)==400,"Featured contract repeat price")
	g.truck.position=g.World.DEPOT
	check(g.accept(1) and g.reward_due()==400,"Repeat quote")
	g.end_contract()
	check(cash.quote(1)==400,"Cancellation counted as payment")
	g.new_game()
	check(cash.day==1 and cash.logbook.is_empty() and not w.tackle and w.basket.is_empty() and w.batch==-1,"Reset did not clear activity")
	approach(w.STATION)
	g.money=0
	check(not w.begin_batch(g,0) and cash.logbook.is_empty(),"Brewed without funds")
	approach(w.BANK,0)
	check(hook.cast(g),"No free way to earn with zero cash")
	g.key(KEY_Q)
	check(not w.fishing(),"Cancel fishing")
	var legacy:=FileAccess.open(g.save_path,FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version":9,"money":938,"job":13,"stage":1}))
	legacy.close()
	check(g.load_game() and g.money==938 and g.reward_due()==2450 and cash.income==0,"Legacy contract or money changed")
	DirAccess.remove_absolute(g.save_path)
	g.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("ECONOMY: PASS" if failures==0 else "ECONOMY: %d failures"%failures)
	quit(0 if failures==0 else 1)

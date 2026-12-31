extends SceneTree

const Run=preload('res://run.gd')
const Snapshots=preload('res://snapshots.gd')

class MaxDamageRun extends Run:
	func roll_damage(maximum): return maximum

func combat_room(role):
	var game=MaxDamageRun.new(18)
	game.online=true
	var hero=game.join(role)
	game.command(hero,{seq=1,bots=0,ready=true})
	hero.vote=1
	game.tick()
	for tick in 45: game.tick()
	return game

func check_dodge(stamp_delta):
	var game=combat_room('Ranger')
	var hero=game.state.heroes[0]
	game.hazard(hero.pos,80,1,14)
	game.tick()
	var stamp=game.state.tick+stamp_delta
	for step in 2: game.tick()
	var msg={seq=2,dx=1,dy=0,evade=true,view_tick=stamp-3,lead=3}
	game.command(hero,Snapshots.read_input(Snapshots.input_packet(msg)))
	for step in 5: game.tick()
	return hero.max-hero.hp

func check_history(role):
	var game=combat_room(role)
	var hero=game.state.heroes[0]
	var enemy=game.state.enemies[0]
	game.state.enemies=[enemy]
	enemy.pos=hero.pos+Vector2(0,260)
	for frame in game.history: frame[enemy.id]=hero.pos+Vector2(65,0)
	var msg={seq=2,dx=0,dy=0,manual=true,attack=true,x=hero.pos.x+150,y=hero.pos.y,view_tick=1}
	game.command(hero,Snapshots.read_input(Snapshots.input_packet(msg)))
	if hero.input.rewind!=9 or game.history.size()!=9: return false
	game.tick()
	return enemy.hp<enemy.max

func profile(compensate):
	var game=Run.new(45)
	game.online=compensate
	for role in Run.ROLES: game.join(role)
	for hero in game.state.heroes:
		game.command(hero,{seq=1,ready=true})
		hero.immune=10000
	for hero in game.state.heroes: hero.vote=1
	game.tick()
	for hero in game.state.heroes: hero.immune=10000
	var samples=[]
	var previous={}
	var payload=0
	for step in 3600:
		var start=Time.get_ticks_usec()
		for hero in game.state.heroes:
			var msg={seq=step+2,dx=0,dy=0,attack=true,skill=true,view_tick=maxi(1,game.state.tick-6),lead=3}
			var packet=Snapshots.input_packet(msg)
			payload+=packet.size()
			game.command(hero,Snapshots.read_input(packet))
		game.tick()
		if game.state.tick%2==0:
			var state=Snapshots.capture(game.state)
			var packet=Snapshots.encode(state) if not previous or state.tick%120==0 else Snapshots.delta(previous,state)
			previous=state
			payload+=packet.size()*4
		samples.append(Time.get_ticks_usec()-start)
	samples.sort()
	print('Compensation: ',compensate,' mean us ',samples.reduce(func(total,value): return total+value,0)/3600.0,' p95 us ',samples[3420],' payload bytes ',payload,' history logical bytes ',var_to_bytes(game.history).size())

func check_cancel():
	var game=combat_room('Warden')
	var hero=game.state.heroes[0]
	var enemy=game.state.enemies[0]
	var other=game.state.enemies[1]
	enemy.type='Bomber'
	game.special_attack(enemy,hero)
	if game.state.zones.back().attacker!=enemy.id: return false
	game.hazard(hero.pos,45,1,20,enemy.id)
	game.hazard(hero.pos,45,2,20,enemy.id)
	game.hazard(Vector2.ZERO,45,60,20,other.id)
	game.hazard(Vector2.ZERO,45,60,20)
	game.tick()
	if not game.delayed_hits.has(hero.id): return false
	enemy.hp=0
	game.tick()
	return game.delayed_hits.is_empty() and game.state.zones.size()==2 and hero.hp==hero.max

func check_warden_movement():
	var game=combat_room('Warden')
	var hero=game.state.heroes[0]
	for attack in [1,3]:
		hero.attacks=attack
		Run.hammer_pose(hero,0)
		var start=hero.pos
		Run.move_hero(hero,Vector2.RIGHT,false,1)
		if abs(hero.pos.x-start.x-(1.08 if attack==3 else 1.62))>0.001: return false
	var origin=hero.pos
	Run.move_hero(hero,Vector2.RIGHT,true,1)
	return abs(hero.pos.x-origin.x-9.5)<0.001

func check_knockback():
	var game=combat_room('Warden')
	var hero=game.state.heroes[0]
	if Run.attack_ticks(hero,[])!=40: return false
	for kind in ['Imp','Wisp','Charger','Blinker','Bastion','Golem','King','Oracle']:
		var boss=kind in ['Golem','King','Oracle']
		for attack in [1,3]:
			game.state.enemies=[]
			var start=hero.pos+Vector2.RIGHT*60
			game.add_enemy(kind,start,1000,16,500,boss,kind=='Bastion')
			var foe=game.state.enemies[0]
			if kind in ['Charger','Blinker']: game.special_attack(foe,hero)
			hero.fire=0
			hero.attacks=attack-1
			hero.input={until=game.state.tick,attack=true}
			game.act(0)
			if foe.hp>=1000 or game.state.zones: return false
			for step in Run.KNOCKBACK_TICKS: game.enemy_step(foe,[hero])
			var expected=0 if boss else (72 if attack==3 else 36)
			if abs(foe.pos.x-start.x-expected)>0.01 or foe.has('recoil'): return false
	game.state.enemies=[]
	hero.pos=Vector2(1200,350)
	game.add_enemy('Imp',Vector2(1260,350),1000,16,500)
	var imp=game.state.enemies[0]
	game.pulse(0,hero.pos,false)
	for step in Run.KNOCKBACK_TICKS: game.enemy_step(imp,[hero])
	return imp.pos.x==1278

func check_slam():
	var game=combat_room('Warden')
	var hero=game.state.heroes[0]
	game.state.enemies=[]
	for distance in [70,-70,-140,-180]: game.add_enemy('Imp',hero.pos+Vector2(distance,0),1000,15,500)
	for swing in range(1,7):
		if swing==6: hero.items.append('Aftershock')
		hero.fire=0
		var before=game.state.enemies.map(func(foe): return foe.hp)
		var hits=hero.hits
		game.command(hero,{seq=swing+1,dx=0,dy=0,manual=true,x=hero.pos.x+100,y=hero.pos.y,attack=true})
		game.act(0)
		var slam=swing%3==0
		if bool(hero.swing)==slam or bool(hero.slam)!=slam: return false
		if hero.hits-hits!=(3 if slam else 1): return false
		for index in 4:
			var expected=36.0 if index==0 else 0.0
			if slam and index<3: expected=36.0*1.4+(36 if swing==6 else 0)
			if not is_equal_approx(float(before[index]-game.state.enemies[index].hp),expected): return false
	return true

func check_thorns():
	var game=combat_room('Druid')
	var hero=game.state.heroes[0]
	hero.pos.y=100
	game.state.enemies=[]
	for distance in [50,285,521]: game.add_enemy('Imp',hero.pos+Vector2(distance,0),10000,15,500)
	var foes=game.state.enemies
	game.shoot(0,0,12,42)
	var shot=game.state.shots[0]
	for step in 5: game.shots()
	if shot.get('tracking')!=foes[1].id or not is_equal_approx(shot.amount,7.2): return false
	foes[1].pos.y+=110
	game.shots()
	if shot.velocity.y<=0: return false
	for step in 35: game.shots()
	if hero.hits!=2 or game.state.shots or foes[2].hp!=10000: return false
	if game.chain_thorn({source=0,struck=[]},foes[1],{}): return false
	foes[1].pos.y-=110
	if game.chain_thorn({source=0,struck=[foes[0].id]},foes[1],{}): return false
	game.reward()
	if hero.offer[0] not in Run.THORN_TALENTS or hero.offer.count(hero.offer[0])!=1: return false
	for odds in [0.5,0.7]:
		if odds==0.7:
			hero.items.append_array(Run.THORN_TALENTS)
			foes[1].pos.x=foes[0].pos.x+340
		var totals=[0,0,0,0]
		for depth in 4:
			for trial in 10000:
				var probe={source=0,struck=range(-depth,0),amount=12,pos=foes[0].pos}
				if game.chain_thorn(probe,foes[0],{}):
					if not is_equal_approx(probe.amount,9.6 if odds==0.7 else 7.2): return false
					totals[depth]+=1
			if abs(totals[depth]-10000*pow(odds,depth))>200: return false
		print('Thorn hops per 10,000 eligible rolls: ',totals)
		if totals[0]!=10000: return false
	return true

func check_ridges():
	for room in range(1,10):
		for cliff in Run.Terrain.LAYOUTS[room].cliffs:
			for side in [-1,1]:
				var start=Vector2(cliff[0]-side*55,300)
				var end=start+Vector2(side*110,0)
				if Run.Terrain.clip(start,end,16,room).distance_to(end)<70: return false
				for index in range(1,cliff.size()):
					start.y=cliff[index]
					end.y=start.y
					if Run.Terrain.clip(start,end,16,room)!=end: return false
	var game=combat_room('Ranger')
	var hero=game.state.heroes[0]
	var base=Vector2(1250,300)
	hero.pos=base
	for frame in 10: Run.move_hero(hero,Vector2.RIGHT,frame==0,1)
	if hero.pos.x!=1278: return false
	var mage=combat_room('Mage').state.heroes[0]
	mage.pos=base
	Run.move_hero(mage,Vector2.RIGHT,true,1)
	if mage.pos.x<=1322: return false
	game.state.enemies=[]
	game.add_enemy('Imp',base,100,15,900)
	var imp=game.state.enemies[0]
	hero.pos=Vector2(1350,300)
	game.shoot(0,PI,10,100)
	for step in 12: game.shots()
	if not is_equal_approx(float(imp.hp),88.0): return false
	for step in 400: game.enemy_step(imp,[hero])
	if imp.pos.distance_to(hero.pos)>45: return false
	var stone=Run.RUINS[1][0]
	hero.pos=stone-Vector2(90,0)
	imp.pos=stone+Vector2(90,0)
	game.shoot(0,0,10,101,false,true)
	for step in 12: game.shots()
	game.burst(hero,hero.pos,'Test',240,40)
	if game.state.shots or not is_equal_approx(float(imp.hp),88.0): return false
	var lane=game.hazard(hero.pos,50,1,15,imp.id)
	lane.origin=imp.pos
	hero.immune=0
	game.tick()
	return not game.delayed_hits and hero.hp==hero.max

func check_terrain():
	var game=combat_room('Mage')
	var hero=game.state.heroes[0]
	var stone=Run.RUINS[1][0]
	hero.pos=stone-Vector2(90,0)
	Run.move_hero(hero,Vector2.RIGHT,true,1)
	if hero.pos!=stone-Vector2(76,0): return false
	game.state.enemies=[]
	for kind in ['Imp','Wisp','Eye','Oracle']:
		game.add_enemy(kind,stone,100,15,500)
		if (game.state.enemies.back().pos==stone)!=(kind!='Imp'): return false
	var imp=game.state.enemies[0]
	imp.pos=stone+Vector2(160,0)
	hero.pos=stone-Vector2(160,0)
	for step in 300:
		game.enemy_step(imp,[hero])
		if imp.pos.distance_to(stone)<74.99: return false
	return imp.pos.distance_to(hero.pos)<40

func check_charge():
	var game=combat_room('Ranger')
	var hero=game.state.heroes[0]
	var stone=Run.RUINS[1][0]
	var start=stone-Vector2(300,0)
	hero.pos=start+Vector2(170,0)
	game.state.enemies=[]
	game.state.zones=[]
	game.add_enemy('Charger',start,1000,19,0)
	var foe=game.state.enemies[0]
	game.tick()
	if foe.charge_end!=stone-Vector2(79,0): return false
	for step in 45: game.tick()
	if foe.pos!=start or game.state.zones or game.delayed_hits: return false
	for step in 19:
		var previous=foe.pos
		game.tick()
		if foe.pos.x<=previous.x or foe.pos.x-previous.x>12: return false
		if step==0 and not Snapshots.capture(game.state).enemies[0].has('charging'): return false
		if step<11 and (game.delayed_hits or hero.hp!=hero.max): return false
		if step==11 and not game.delayed_hits.has(hero.id): return false
	return foe.pos==stone-Vector2(79,0) and hero.hp==hero.max-20 and not foe.has('charge_end')

func check_chest_odds():
	var game=Run.new(234)
	game.join()
	for gold in [false,true]:
		var expected=[0,4,1] if gold else [80,20,1]
		var counts=[0,0,0]
		for roll in (5 if gold else 101): counts[Run.chest_tier(gold,roll)]+=1
		if counts!=expected: return false
		var totals=[0,0,0]
		for trial in 20000: totals[Run.TREASURE[game.roll_item(gold)].tier]+=1
		print('Gold' if gold else 'Purple',' chest drops: ',totals)
		for tier in 3:
			var mean=20000.0*expected[tier]/(5 if gold else 101)
			if abs(totals[tier]-mean)>5*sqrt(mean): return false
	return true

func check_trials():
	for route in Run.TRIALS:
		var game=combat_room('Ranger')
		var hero=game.state.heroes[0]
		game.start_trial(route)
		var task=game.state.trial
		if route=='Hollow':
			for count in 5: game.add_enemy('Imp',task.points[0],0,15,30)
		if route=='Rift': game.bounty.hp=0
		for step in 725:
			hero.pos=task.points[1 if route=='Quarry' and step>=300 else 0]
			game.trial_step([hero])
			if not game.state.trial: break
		if game.state.completed!=1 or not game.state.chests.back().has('gold'): return false
		for roll in 100:
			if Run.TREASURE[game.roll_item(true)].tier<1: return false
		game.start_trial(route)
		game.state.clock=game.state.trial.expires
		game.state.enemies=[]
		game.trial_step([hero])
		if game.state.trial or game.state.completed!=1: return false
	return true

func check_combos():
	var game=combat_room('Ranger')
	var hero=game.state.heroes[0]
	hero.items=['Trailblazer','Deadeye']
	var ally=hero.duplicate(true)
	ally.id=game.uid()
	ally.items=[]
	ally.gear={'Snowglass':1,'Echo Stone':1}
	game.state.heroes.append(ally)
	game.state.enemies=[]
	game.add_enemy('Imp',Run.CENTER,1000,15,40)
	var foe=game.state.enemies[0]
	game.hit(0,foe,10,11,{fan=true})
	game.state.walls=[{grove=true,pos=foe.pos,r=120}]
	foe.root=60
	game.hit(1,foe,20,12)
	if foe.hp!=929 or ally.assists!=1: return false
	game.hit(0,foe,20,13,{piercing=true,struck=[1,2]})
	if foe.hp!=889: return false
	for kind in ['King','Golem','Oracle']:
		game.state.zones=[]
		game.add_enemy(kind,Run.CENTER,1000,31,30,true)
		var boss=game.state.enemies.back()
		boss.hp=450
		game.enemy_step(boss,[hero])
		if game.state.zones.size()<3 or not game.state.zones.all(func(zone): return zone.attacker==boss.id): return false
	return true

func check_stages():
	var game=combat_room('Ranger')
	var hero=game.state.heroes[0]
	var ally=hero.duplicate(true)
	ally.id=game.uid()
	game.state.heroes.append(ally)
	game.state.room=2
	game.reward()
	game.pick(hero,0)
	game.pick(ally,0)
	if game.state.phase!='route': return false
	game.state.clock=60
	hero.hp=hero.max-10
	hero.pos=Run.STAGES[1].sites[0]
	game.stage_step(Run.STAGES[1],[hero])
	if hero.hp!=hero.max-6: return false
	for room in [3,6,7]:
		game.state.zones=[]
		game.state.clock=210
		game.stage_step(Run.STAGES[room-1],[hero])
		if game.state.zones.size()!={3:3,6:4,7:5}[room]: return false
	var start=Run.STAGES[3].sites[0]
	hero.pos=start
	Run.move_hero(hero,Vector2.RIGHT,false,4)
	if not is_equal_approx(hero.pos.x-start.x,2.625): return false
	hero.pos=Run.STAGES[4].sites[0]
	hero.cd=20
	Run.move_hero(hero,Vector2.ZERO,false,5)
	if hero.cd!=19: return false
	hero.pos=Run.STAGES[7].sites[0]
	Run.move_hero(hero,Vector2.RIGHT,true,8)
	if hero.pos.distance_to(Run.STAGES[7].sites[1])>10: return false
	game.state.room=9
	game.state.enemies=[]
	game.spawn(true)
	return game.state.enemies.size()==2 and game.state.enemies[0].boss and game.state.enemies[1].elite

func check_maps():
	var widths={}
	var counts={}
	var blocked=false
	for seed_value in 500:
		var game=Run.new(seed_value)
		var state=game.state
		var same=Run.new(seed_value).state
		if state.map!=same.map or state.exits!=same.exits: return false
		var hero=game.join()
		for col in state.map.size():
			var routes=state.map[col]
			widths[routes.size()]=true
			for route in routes:
				if routes.count(route)!=1: return false
			if not col:
				if routes.size()>3: return false
				continue
			var incoming={}
			var last_destination=-1
			if state.exits[col-1].size()!=state.map[col-1].size(): return false
			for branch in state.exits[col-1]:
				if branch.size()<1 or branch.size()>3: return false
				counts[branch.size()]=true
				for row in branch:
					if row<0 or row>=routes.size(): return false
					if row<last_destination or branch.count(row)!=1: return false
					last_destination=row
					incoming[row]=true
			if incoming.size()!=routes.size(): return false
			state.room=col
			state.path.append(0)
			game.travel()
			if state.default_route not in state.options: return false
			for row in routes.size():
				if row in state.options: continue
				game.command(hero,{seq=hero.seq+1,vote=row,deadline=state.deadline})
				if hero.vote!=-1: return false
				blocked=true
	return widths.size()==4 and counts.size()==3 and blocked

func check_rush():
	var party=Run.new(7)
	var host=party.join()
	var guest=party.join()
	party.command(guest,{seq=1,rush=true,ready=true})
	if party.state.pace!=1: return false
	party.command(host,{seq=1,rush=true})
	if guest.ready or party.state.pace!=5: return false
	for pace in [1,5]:
		for route in ['Quarry','Vault']:
			var game=Run.new(9)
			var hero=game.join()
			game.command(hero,{seq=1,rush=pace==5,bots=0,ready=true})
			game.state.route=route
			game.begin()
			var interval=roundi((600.0 if route=='Vault' else 900.0)/pace)
			var end=roundi(7200.0/pace)
			if game.state.next_chest!=interval or Snapshots.capture(game.state).pace!=pace: return false
			var initial=game.state.chests.size()
			game.state.clock=interval-1
			game.tick()
			if game.state.chests.size()!=initial+1 or game.state.next_chest!=interval*2: return false
			game.state.clock=end-2
			game.tick()
			if game.state.finale: return false
			game.tick()
			if not game.state.finale: return false
	return true

func check_secondary():
	for role in Run.ROLES:
		var game=combat_room(role)
		var hero=game.state.heroes[0]
		var base=Run.skill_ticks(hero,[])
		hero.gear={'Swift Charm':2,'Hourglass':1,'Rune Fang':2}
		game.state.enemies=[]
		game.add_enemy('Imp',hero.pos+Vector2(65,0),1000,15,500)
		var enemy=game.state.enemies[0]
		hero.input={until=game.state.tick,skill=true}
		game.act(0)
		if hero.cd!=roundi(base/1.31): return false
		if role=='Ranger':
			if not is_equal_approx(game.state.shots[0].amount,16.8): return false
		elif role=='Mage':
			game.state.tick=60
			game.enemy_step(enemy,[hero])
			if enemy.hp!=994: return false
		elif not is_equal_approx(1000.0-enemy.hp,57.6 if role=='Druid' else 74.4): return false
	return true

func check_density():
	var game=combat_room('Ranger')
	for room in range(1,10):
		game.state.room=room
		game.state.clock=0
		game.state.enemies=[]
		game.spawn()
		if game.state.enemies.size()!=room+2 or game.state.next_pack!=840-30*(room-1): return false
		for pack in 6: game.spawn()
		if game.state.enemies.size()!=15+room: return false
	return true

func check_shared():
	var archer=combat_room('Ranger')
	archer.shoot(0,0,14,1)
	archer.shoot(0,0,14,2,true)
	archer.shoot(0,0,14,3,false,true)
	if archer.state.shots.map(func(shot): return shot.velocity.x)!=[15.0,15.0,20.0]: return false
	for role in Run.ROLES:
		var game=combat_room(role)
		var hero=game.state.heroes[0]
		var ally=hero.duplicate(true)
		ally.id=game.uid()
		game.state.heroes.append(ally)
		game.state.enemies=[]
		game.add_enemy('Imp',hero.pos+Vector2(100,0),1000,15,500)
		var foe=game.state.enemies[0]
		game.state.walls=[{pos=hero.pos+Vector2(50,0),dir=0,source=1}]
		if role=='Warden': game.hit(0,foe,20,15)
		else:
			game.shoot(0,0,20,15)
			for step in 16: game.shots()
		if not is_equal_approx(float(foe.hp),973.0) or not foe.burn.has(1) or ally.assists!=1: return false
		game.state.walls[0].pos=hero.pos
		game.act(0)
		if hero.get('fire_owner')!=1: return false
		game.state.walls=[]
		game.state.tick+=120
		game.act(0)
		if hero.has('fire_owner'): return false
		game.reward('team')
		if hero.offer.size()!=3 or hero.offer[0] not in Run.REACTIONS or hero.offer[2] not in Run.REACTIONS: return false
		game.state.team=['Shatter','Renewal']
		hero.hp-=30
		game.shared_skill(0)
		game.shared_skill(1)
		if hero.hp!=hero.max-18: return false
		foe.bloom_until=game.state.tick+240
		foe.druid=1
		game.hit(0,foe,10,20)
		game.hit(0,foe,10,20)
		game.hit(1,foe,10,21)
		if hero.hp!=hero.max-16 or not is_equal_approx(float(foe.hp),908.0): return false
	return true

func check_reaction():
	var game=combat_room('Ranger')
	var hero=game.state.heroes[0]
	hero.auto=true
	var target=game.state.enemies[0]
	var observed=target.pos
	var first=game.state.tick
	if game.bot_input(hero,target): return false
	target.pos+=Vector2(100,0)
	var due=game.minds[hero.id].queue.front().due
	if due-first<6 or due-first>9 or game.minds[hero.id].next-first not in [3,4]: return false
	while game.state.tick<due:
		game.state.tick+=1
		var control=game.bot_input(hero,target)
		if game.state.tick<due and control: return false
		if game.state.tick==due and control.get('aim')!=observed: return false
	var origin=hero.pos
	hero.auto=false
	hero.input={move=Vector2.RIGHT,until=game.state.tick+1}
	game.act(0)
	return hero.pos.x>origin.x and not game.minds.has(hero.id)

func check_gifts():
	var game=Run.new(47)
	var sender=game.join('Ranger')
	var recipient=game.join('Warden')
	sender.gear={'Ironbark':1,'Needle':2}
	sender.max+=12
	sender.hp=sender.max
	recipient.hp=0
	game.state.room=1
	game.reward()
	var offer=sender.offer.duplicate()
	var request={phase='reward',deadline=game.state.deadline,recipient=recipient.id,give='Ironbark',seq=1}
	for change in [{recipient=sender.id},{recipient=876},{give='Spark'},{deadline=0},{phase='team'}]:
		game.command(sender,request.merged(change,true))
		request.seq+=1
		if sender.has('gift') or recipient.gear: return false
	game.command(sender,JSON.parse_string(JSON.stringify(request)))
	if sender.gear.has('Ironbark') or sender.max!=95 or sender.hp!=95: return false
	if recipient.gear.get('Ironbark')!=1 or recipient.max!=167 or recipient.hp!=0: return false
	if sender.offer!=offer or sender.gift.recipient!=recipient.id: return false
	request.give='Needle'
	request.seq+=1
	game.command(sender,request)
	if sender.gear.Needle!=2 or recipient.gear.has('Needle'): return false
	game.state.tick+=100
	game.state.room=2
	game.reward()
	request.seq+=1
	game.command(sender,request)
	if sender.has('gift'): return false
	request.seq+=1
	request.deadline=game.state.deadline
	var before=Snapshots.capture(game.state)
	game.command(sender,request)
	var after=Snapshots.capture(game.state)
	var client=Snapshots.decode(Snapshots.delta(before,after),before)
	return client.heroes[0].gear.Needle==1 and client.heroes[1].gear.Needle==1

func check_free_fire():
	for role in Run.ROLES:
		var game=Run.new(124)
		var hero=game.join(role)
		game.state.route='Hollow'
		game.begin()
		game.state.enemies=[]
		hero.dir=PI/2
		hero.input={attack=true,until=game.state.tick+1}
		game.act(0)
		if hero.attacks!=1 or not is_equal_approx(hero.dir,PI/2): return false
		if role=='Warden':
			if not hero.swing: return false
		elif game.state.shots.size()!=1 or game.state.shots[0].velocity.y<=0: return false
		hero.fire=0
		hero.input={attack=true,move=Vector2.LEFT,until=game.state.tick+1}
		game.act(0)
		if not is_equal_approx(abs(hero.dir),PI): return false
		hero.fire=0
		hero.input={attack=true,aim=hero.pos+Vector2.RIGHT*100,until=game.state.tick+1}
		game.act(0)
		if not is_zero_approx(hero.dir): return false
	return true

func check_damage_rolls():
	var game=Run.new(77)
	var values={}
	for trial in 1000:
		var amount=game.roll_damage(100)
		if amount<85 or amount>100: return false
		values[amount]=true
	if values.size()!=16: return false
	var hero=game.join('Warden')
	game.state.route='Hollow'
	game.begin()
	game.state.enemies=[]
	for side in [-1,1]: game.add_enemy('Imp',hero.pos+Vector2(75*side,0),1000,15,500)
	for trial in 12:
		hero.attacks=2
		hero.fire=0
		hero.input={attack=true,until=game.state.tick+1}
		var before=game.state.enemies[0].hp
		game.act(0)
		var dealt=before-game.state.enemies[0].hp
		if dealt<42.839 or dealt>50.401 or game.state.enemies[0].hp!=game.state.enemies[1].hp: return false
	return true

func check_victory():
	for room in [1,9]:
		var game=combat_room('Mage')
		game.state.room=room
		game.state.finale=true
		game.state.enemies=[]
		game.tick()
		for step in Run.VICTORY_TICKS:
			if game.state.phase!='victory' or game.state.heroes[0].offer: return false
			game.tick()
		if room==1 and (game.state.phase!='reward' or game.state.deadline-game.state.tick!=1200): return false
		if room==9 and (game.state.phase!='result' or not game.state.won): return false
	return true

func _init():
	if not check_gifts():
		push_error('Gear transfer failed')
		quit(1)
		return
	if not check_free_fire() or not check_damage_rolls() or not check_victory():
		push_error('Free fire, damage roll or victory timing failed')
		quit(1)
		return
	if not check_ridges():
		push_error('Cliff movement or wall cover failed')
		quit(1)
		return
	if not check_chest_odds():
		push_error('Chest odds failed')
		quit(1)
		return
	if not check_stages():
		push_error('Stage effects or reward transition failed')
		quit(1)
		return
	if not check_maps():
		push_error('Map generation or route validation failed')
		quit(1)
		return
	if not check_rush():
		push_error('Game mode timing or ownership failed')
		quit(1)
		return
	if not check_secondary():
		push_error('Secondary gear failed')
		quit(1)
		return
	if not check_density():
		push_error('Stage density scaling failed')
		quit(1)
		return
	if not check_shared():
		push_error('Shared reactions failed')
		quit(1)
		return
	if not check_reaction():
		push_error('AI reaction or manual takeover failed')
		quit(1)
		return
	if not check_trials() or not check_combos():
		push_error('Trial or combo failed')
		quit(1)
		return
	if not check_terrain() or not check_charge():
		push_error('Terrain or moving charge failed')
		quit(1)
		return
	if not check_thorns():
		push_error('Thorn chain failed')
		quit(1)
		return
	if not check_warden_movement() or not check_slam() or not check_knockback():
		push_error('Slam must replace cleave')
		quit(1)
		return
	if not check_cancel():
		push_error('Attack cancellation failed')
		quit(1)
		return
	if check_dodge(0)!=0 or check_dodge(1)!=14 or not check_history('Warden') or not check_history('Ranger'):
		push_error('Compensation check failed')
		quit(1)
		return
	for enabled in [false,true,true,false]: profile(enabled)
	quit()

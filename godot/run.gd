extends "res://content.gd"

const CENTER = Vector2(900,450)
const ASSAULT = 7200
const GENERAL = ['Power','Tempo','Heart','Blink','Haste','Focus','Execution','Spark','Reprisal','Siphon','Frost']
var rng = RandomNumberGenerator.new()
var loot = RandomNumberGenerator.new()
var combat = RandomNumberGenerator.new()
var drops = RandomNumberGenerator.new()
var state = {}
var serial = 0

func _init(run_seed = randi()):
	rng.seed = run_seed
	loot.seed = run_seed ^ 347
	combat.seed = run_seed ^ 983
	drops.seed = run_seed ^ 8841
	state = {phase='lobby',tick=0,room=0,clock=0,heroes=[],bots=1,team=[],chorus='',links=0,chains=0,kills=0,opened=0,claimed=0,relics=0,path=[],map=[],times=[],deadline=0,route='',won=false,events=[],enemies=[],walls=[],shots=[],zones=[],chests=[]}
	for stage in STAGES:
		var pool = ROUTES.keys()
		state.map.append([draw_one(pool),draw_one(pool),draw_one(pool)])

func draw_one(pool):
	return pool.pop_at(loot.randi_range(0,pool.size()-1))

func uid():
	serial += 1
	return serial

func join(role='Ranger',bot=false):
	if state.phase!='lobby' or state.heroes.size()>=4: return {}
	var hero = {id=uid(),role=role,bot=bot,ready=bot,hp=ROLES[role].hp,max=ROLES[role].hp,items=[],damage=0.0,assists=0,procs=0,seq=0,auto=false,offline=false,offer=[],vote=-1,input={},pos=CENTER,r=16,dir=0.0}
	hero.gear={}
	hero.pickups=0
	state.heroes.append(hero)
	state.bots = mini(state.bots,4-state.heroes.size())
	return hero

func leader():
	for hero in state.heroes:
		if not hero.bot and not hero.offline: return hero
	return state.heroes[0]

func travel():
	state.phase='route'
	state.deadline=state.tick+1500
	for hero in state.heroes: hero.vote=-1

func lanes():
	var last = 1 if state.path.is_empty() else state.path.back()
	return [0,1,2].filter(func(lane): return abs(lane-last)<=1)

func decide():
	var votes=[]
	for hero in state.heroes:
		if hero.bot or hero.offline: continue
		if hero.vote<0 and hero.auto and state.deadline-state.tick<1320: hero.vote=1
		if hero.vote<0 and state.tick<state.deadline: return
		if hero.vote>=0: votes.append(hero.vote)
	var winning=1
	var highest=0
	for lane in votes:
		if votes.count(lane)>highest:
			winning=lane
			highest=votes.count(lane)
	state.path.append(winning)
	state.route=state.map[state.room][winning]
	begin()

func command(hero,msg):
	for key in ['seq','vote','pick','deadline','bots']:
		if not msg.has(key): continue
		var number=msg[key]
		if not (number is int or number is float) or not is_finite(number) or abs(number)>2147483647 or number!=int(number): return
		msg[key]=int(number)
	if msg.get('seq',0)<=hero.seq: return
	hero.seq=int(msg.seq)
	match state.phase:
		'lobby':
			if msg.get('role') in ROLES and not hero.ready:
				hero.role=msg.role
				hero.max=ROLES[hero.role].hp
				hero.hp=hero.max
			if hero.id==leader().id and msg.get('bots') in [0,1,2,3]: state.bots=mini(int(msg.bots),4-state.heroes.size())
			if msg.get('ready') is bool: hero.ready=msg.ready
			if state.heroes.all(func(member): return member.ready):
				var count=state.bots
				for role in ROLES:
					if count>0 and not state.heroes.any(func(member): return member.role==role):
						join(role,true)
						count-=1
				travel()
		'route':
			if msg.get('deadline')==state.deadline and msg.get('vote') in lanes(): hero.vote=int(msg.vote)
		'result':
			if hero.id!=leader().id or msg.get('reset')!=true: return
			var roster=state.heroes
			var previous_tick=state.tick
			_init()
			state.tick=previous_tick
			state.bots=roster.filter(func(member): return member.bot).size()
			for member in roster:
				if member.bot: continue
				var fresh=join(member.role)
				fresh.id=member.id
				fresh.seq=member.seq
				fresh.offline=member.offline
				member.clear()
				member.merge(fresh)
				state.heroes[-1]=member
		'fight':
			for key in ['dx','dy','x','y']:
				var value=msg.get(key)
				if not (value is float or value is int) or not is_finite(value) or abs(value)>5000: return
			var prior=hero.input if hero.input.get('until',0)>state.tick else {}
			hero.auto=msg.get('auto')==true
			hero.input={move=Vector2(msg.dx,msg.dy).normalized(),aim=Vector2(msg.x,msg.y) if msg.get('manual')==true else null,attack=msg.get('attack')==true or prior.get('tap',false),tap=msg.get('tap')==true or prior.get('tap',false),skill=msg.get('skill')==true or prior.get('skill',false),evade=msg.get('evade')==true or prior.get('evade',false),until=state.tick+16}
			if prior.get('skill',false): hero.input.aim=prior.aim
		_:
			if msg.get('phase')==state.phase and msg.get('deadline')==state.deadline and msg.get('pick') in [0,1,2]: pick(hero,int(msg.pick))

func reward(phase='reward'):
	state.phase=phase
	state.deadline=state.tick+1200
	for hero in state.heroes:
		hero.offer=[]
		if phase!='reward' and hero.id!=leader().id: continue
		if phase=='chorus':
			hero.offer=CHORUSES.duplicate()
			continue
		var party=phase=='team'
		var owned=state.team if party else hero.items
		var pool=(['Rally','Sanctuary','Fury','Concord'] if party else GENERAL).filter(func(item): return item not in owned)
		var special=[]
		if party:
			var roster=state.heroes.map(func(member): return member.role)
			for item in PAIRS:
				if item not in owned and PAIRS[item][0] in roster and PAIRS[item][1] in roster: special.append(item)
		else: special=ROLES[hero.role].talents.filter(func(item): return item not in owned)
		if special: hero.offer.append(draw_one(special))
		hero.offer.append(draw_one(pool))
		if special and (party or loot.randf()<0.6): hero.offer.append(draw_one(special))
		while hero.offer.size()<3: hero.offer.append(draw_one(pool))

func pick(hero,index):
	if index>=hero.offer.size(): return
	var item=hero.offer[index]
	hero.offer=[]
	if state.phase=='team': state.team.append(item)
	elif state.phase=='chorus': state.chorus=item
	else: hero.items.append(item)
	if item=='Heart':
		hero.max+=40
		hero.hp+=40
	if item=='Sanctuary':
		for member in state.heroes:
			member.max+=35
			member.hp=member.max
	if state.heroes.any(func(member): return not member.offer.is_empty()): return
	if state.phase=='reward' and state.room==2 and state.heroes.size()>1: reward('chorus')
	elif state.phase=='reward' and state.room%3==0: reward('team')
	else: travel()

func begin():
	state.room+=1
	state.merge({phase='fight',clock=0,batch=0,finale=false,rescue=state.route=='Shrine',chorus_ready=0,boost=0,renewal=0,last_chest=0,interval=600 if state.route=='Vault' else 900},true)
	state.next_chest=state.interval
	for key in ['events','enemies','walls','shots','zones','chests']: state[key]=[]
	for index in state.heroes.size():
		var hero=state.heroes[index]
		hero.merge({pos=CENTER+Vector2((index-(state.heroes.size()-1)*0.5)*60,35),immune=40,input={},last_hit=-200,queued=null,walk=false,travel=Vector2.ZERO},true)
		for key in ['fire','cd','dash','dodge','hits','attacks','pose','swing','hurt','combo','buffer']: hero[key]=0
		hero.hp=min(hero.max,max(hero.hp,15)+28)
	for count in (5 if state.route=='Vault' else 3): place_chest()
	spawn()

static func bound(point:Vector2,margin=0):
	var inset=Vector2.ONE*(25+margin)
	return point.clamp(inset,CENTER*2-inset)

func alive():
	return state.heroes.filter(func(hero): return hero.hp>0)

func spawn(final=false):
	var stage=STAGES[state.room-1]
	var boss=final and stage.has('boss')
	var tier=mini(3,int(state.clock/1800.0))
	var size=stage.get('count',5)+state.heroes.size()-1
	var count=mini(16-state.enemies.size(),size-1+int(tier/2.0))
	if final: count=1 if boss else size+2
	elif state.finale: count=state.heroes.size()+1
	var pack=stage.pack.duplicate()
	pack.append(ROUTES[state.route].foe)
	if tier>=1: pack.append('Eye')
	if tier>=2: pack.append('Brute' if state.room>3 else 'Wisp')
	if tier>=3: pack.append('Wisp')
	var living=alive()
	var origin=living[state.batch%living.size()].pos
	var start=rng.randf()*TAU
	for index in count:
		var direction=Vector2.from_angle(start+TAU*index/count)
		var kind=stage.boss if boss else pack[(index+state.batch)%pack.size()]
		var elite=final and not boss and index==0
		var stats=MONSTERS.get(kind,{})
		var health=(35+state.room*7)*(1+0.34*(state.heroes.size()-1))*stats.get('hp',{'Brute':1.8,'Wisp':0.7}.get(kind,1))*(4 if elite else 1)
		if boss: health=stage.hp*(1+0.8*(state.heroes.size()-1))
		var spot=CENTER-Vector2(0,145) if boss else bound(origin+direction*rng.randf_range(310,465),30)
		if origin.distance_to(spot)<210: spot=bound(origin-direction*340,30)
		var radius=31 if boss else (27 if elite else stats.get('r',23 if kind=='Brute' else 15))
		add_enemy(kind,spot,health,radius,56+index*8,boss,elite)
	state.batch+=1
	state.next_pack=state.clock+(14-tier)*60

func add_enemy(kind,spot,health,radius,delay,boss=false,elite=false):
	state.enemies.append({id=uid(),type=kind,pos=spot,hp=health,max=health,r=radius,boss=boss,elite=elite,burn={},cd=delay,windup=0,root=0,slow=0,flash=0,dir=0.0,walk=false,mark_until=0,bloom_until=0})

func tick():
	state.tick+=1
	match state.phase:
		'fight':
			state.clock+=1
			battle()
		'route': decide()
		'reward','team','chorus':
			var phase=state.phase
			for hero in state.heroes:
				if state.phase!=phase: break
				if hero.bot or state.tick>=state.deadline or (hero.auto and state.deadline-state.tick<1020): pick(hero,0)

func event(point,label,radius=0,kind='friendly'):
	state.events.append({id=uid(),pos=point,label=label,r=radius,kind=kind,time=32})

func heal(hero,amount):
	if hero.hp>0: hero.hp=min(hero.max,hero.hp+amount)

func hurt(hero,enemy,amount):
	if enemy.hp<=0: return
	hero.damage+=min(amount,enemy.hp)
	enemy.hp=max(0,enemy.hp-amount)
	enemy.flash=6

func burst(hero,point,label,radius,amount,ignore_id=-1,source=null):
	for enemy in state.enemies:
		if enemy.id==ignore_id or point.distance_to(enemy.pos)>radius: continue
		hurt(hero,enemy,amount)
		if label=='Forge': enemy.burn[source]=150
	if label in PAIRS:
		state.links+=1
		state.heroes[source].assists+=1
	event(point,label,radius)

func link(hero,enemy,label,source,amount):
	if label not in state.team or enemy.get(label,0)>state.tick: return
	enemy[label]=state.tick+60
	burst(hero,enemy.pos,label,115,amount,-1,source)
	if label=='Briarshot' and not enemy.boss: enemy.root=max(enemy.root,90)

func hit(index,enemy,amount,cast,shot={}):
	var hero=state.heroes[index]
	if enemy.type=='Bastion' and not enemy.windup and cos(enemy.dir-enemy.pos.angle_to_point(hero.pos))>0.45:
		amount*=0.4
	if hero.hp>0: hero.last_hit=state.tick
	if shot.get('charged',false):
		burst(hero,enemy.pos,'Sunburst',124,26)
		for foe in state.enemies:
			if foe.pos.distance_to(enemy.pos)<124: foe.burn[index]=120
	if hero.gear.has('Sun Lens') and combat.randf()<0.08*hero.gear['Sun Lens']:
		amount*=2
		event(enemy.pos,'CRIT',24)
	if 'Execution' in hero.items and enemy.hp<enemy.max*0.35: amount*=1.6
	if 'Longshot' in hero.items and shot.start.distance_to(shot.pos)>=240: amount*=1.65
	if 'Barbs' in hero.items and enemy.bloom_until>state.tick: amount*=1.6
	hurt(hero,enemy,amount)
	hero.hits+=1
	if hero.hits%8==0: heal(hero,3*hero.gear.get('Tide Bell',0))
	if hero.hits%5==0 and hero.gear.has('Nova Core'):
		burst(hero,enemy.pos,'Nova',135,42*hero.gear['Nova Core'])
	if hero.hits%4==0 and hero.gear.has('Static Loop'):
		var chain=nearest(enemy.pos,state.enemies.filter(func(other): return other.id!=enemy.id))
		if chain and chain.pos.distance_to(enemy.pos)<285:
			hurt(hero,chain,18*hero.gear['Static Loop'])
			event(chain.pos,'Arc',32,'shield')
			state.events.back().origin=enemy.pos
	if 'Siphon' in hero.items and hero.hits%6==0: heal(hero,2)
	if 'Frost' in hero.items and not enemy.boss: enemy.slow=90
	if 'Pinning' in hero.items and shot.get('fan',false) and not enemy.boss: enemy.root=max(enemy.root,90)
	if 'Kindle' in hero.items: enemy.burn[index]=max(enemy.burn.get(index,0),120)
	if 'Supernova' in hero.items and enemy.burn: burst(hero,enemy.pos,'Supernova',100,14,enemy.id)
	if 'Bramble' in hero.items: burst(hero,enemy.pos,'Bramble',100,10,enemy.id)
	if 'Regrowth' in hero.items and hero.hits%5==0:
		var injured=alive()
		injured.sort_custom(func(first,second): return float(first.hp)/first.max<float(second.hp)/second.max)
		if injured: heal(injured[0],6)
	if hero.role=='Warden':
		if 'Shatter' in state.team:
			enemy.mark=index
			enemy.mark_until=state.tick+180
		if enemy.burn: link(hero,enemy,'Forge',enemy.burn.keys()[0],30)
	if hero.role=='Ranger':
		if enemy.mark_until>state.tick:
			burst(hero,enemy.pos,'Shatter',115,35,-1,enemy.mark)
			enemy.mark_until=0
		if enemy.bloom_until>state.tick: link(hero,enemy,'Briarshot',enemy.druid,28)
		if shot.has('igniter'):
			enemy.burn[shot.igniter]=140
			state.links+=1
			state.heroes[shot.igniter].assists+=1
	if hero.role=='Mage' and enemy.bloom_until>state.tick: link(hero,enemy,'Wildfire',enemy.druid,45)
	if enemy.get('last_cast',-1)==cast: return
	enemy.last_cast=cast
	for source in enemy.burn:
		var mage=state.heroes[source]
		if mage.combo or 'Combustion' not in mage.items: continue
		if combat.randf()<(0.2 if source==index else 0.6):
			mage.combo=60
			mage.procs+=1
			if source!=index:
				state.links+=1
				hero.assists+=1
			burst(mage,enemy.pos,'Combustion',96,44)

func pulse(index,point,bloom):
	var hero=state.heroes[index]
	var radius=(220 if 'Canopy' in hero.items else 145) if bloom else (260 if 'Bastion' in hero.items else 185)
	event(point,'Bloom' if bloom else 'Aegis',radius,'heal' if bloom else 'shield')
	for enemy in state.enemies:
		if point.distance_to(enemy.pos)>radius+enemy.r: continue
		hurt(hero,enemy,48 if bloom else 62)
		if bloom:
			enemy.druid=index
			enemy.bloom_until=state.tick+240
			if not enemy.boss: enemy.root=180 if 'Grove' in hero.items else 96
			if enemy.burn: link(hero,enemy,'Wildfire',enemy.burn.keys()[0],45)
	for member in alive():
		if member.id!=hero.id and member.pos.distance_to(point)>radius: continue
		if bloom: heal(member,18 if 'Grove' in hero.items else 9)
		else:
			member.immune=max(member.immune,108 if 'Bastion' in hero.items else 54)
			if 'Bulwark' in hero.items: heal(member,12)
		if 'Renewal' in state.team and state.tick>=state.renewal and member.role==('Warden' if bloom else 'Druid'):
			state.renewal=state.tick+240
			member.assists+=1
			state.links+=1
			for ally in alive(): heal(ally,12)
			event(point,'Renewal',radius,'heal')

static func nearest(point,units):
	var best=INF
	var target=null
	for unit in units:
		var distance=point.distance_squared_to(unit.pos)
		if distance<best and unit.hp>0:
			best=distance
			target=unit
	return target

func reserve_loot(living):
	var humans=living.filter(func(member): return not member.bot and not member.auto and not member.offline)
	var seekers=living.filter(func(member): return (member.bot or member.auto) and not member.offline)
	seekers.sort_custom(func(first,second): return first.pickups<second.pickups)
	var available=[]
	for chest in state.chests:
		chest.seeker=0
		var point=chest.get('drop',chest.pos)
		if humans.any(func(member): return member.pos.distance_to(point)<185): continue
		if chest.get('reserved_until',0)>state.tick: continue
		available.append(chest)
	for bot in seekers:
		var best=null
		var cost=INF
		for chest in available:
			var score=bot.pos.distance_to(chest.get('drop',chest.pos))
			if chest.opened: score-=175+TREASURE[chest.item].tier*80
			if chest.get('item')=='Revive': score-=2400
			if chest.get('opener')==bot.id: score-=600
			if score<cost:
				best=chest
				cost=score
		if best:
			best.seeker=bot.id
			available.erase(best)

func ai(hero,target):
	var melee=hero.role=='Warden'
	var distance=hero.pos.distance_to(target.pos)
	var direction=target.pos.direction_to(hero.pos)
	var move=-direction if distance>67 else Vector2.ZERO
	if not melee: move=direction.rotated(0.55 if distance<130 else (2.9 if distance>255 else PI/2))
	var dodge=false
	var danger=false
	for chest in state.chests:
		if chest.get('seeker')!=hero.id: continue
		var point=chest.get('drop',chest.pos)
		move=hero.pos.direction_to(point) if hero.pos.distance_to(point)>8 else Vector2.ZERO
		break
	for zone in state.zones:
		if zone.time>(16 if hero.bot else 24) or not exposed(zone,hero.pos,12): continue
		move=zone_center(zone,hero.pos).direction_to(hero.pos)
		if zone.has('inner') and hero.pos.distance_to(zone.pos)<(zone.inner+zone.r)*0.5: move=-move
		if move==Vector2.ZERO and zone.has('end'): move=zone.pos.direction_to(zone.end).orthogonal()
		if move==Vector2.ZERO: move=Vector2.RIGHT
		if bound(hero.pos+move*60).distance_to(hero.pos)<28: move=-move
		dodge=zone.time<18 and not hero.immune
		danger=true
		break
	return {move=move,aim=target.pos,evade=dodge,attack=melee or not hero.bot or state.clock%120<90,skill=not melee or distance<155 or danger}

static func move_hero(hero,move,dodge):
	if dodge and hero.dodge<=6: hero.buffer=8
	if hero.buffer: hero.buffer-=1
	if hero.buffer and not hero.dodge:
		hero.buffer=0
		hero.dodge=48 if 'Blink' in hero.items else 96
		hero.immune=max(24,hero.immune)
		hero.dash=10
		hero.travel=move if move!=Vector2.ZERO else Vector2.from_angle(hero.dir)
		if hero.role=='Ranger':

			hero.fire=0
			hero.dodge=roundi(hero.dodge*0.75)
		if hero.role=='Mage':
			hero.pos=bound(hero.pos+hero.travel*134)
			hero.dash=1
		if 'Quiver' in hero.items: hero.cd=max(0,hero.cd-60)

	hero.walk=move!=Vector2.ZERO
	if hero.dash:
		hero.pos=bound(hero.pos+hero.travel*9.5)
		hero.dash-=1
	else:
		var pace={'Warden':2.7,'Ranger':3.5,'Mage':2.85,'Druid':3.1}[hero.role]
		hero.pos=bound(hero.pos+move*pace*(1.22 if 'Haste' in hero.items else 1.0)*(1+0.07*hero.gear.get('Windstep',0)))

static func chance(hero):
	return ROLES[hero.role].chance+(15 if 'Momentum' in hero.items else 0)

func shoot(index,direction,amount,cast,fan=false,special=false):
	var hero=state.heroes[index]
	var axis=Vector2.from_angle(direction)
	var pierce=special and hero.role=='Ranger'
	var shot={id=uid(),start=hero.pos,pos=hero.pos+axis*5,velocity=axis*{'Mage':7.5,'Druid':8.5,'Ranger':14.0 if pierce else 10.5}[hero.role],role=hero.role,source=index,amount=amount,cast=cast,fan=fan,time=108}
	if pierce:
		shot.piercing=true
		shot.amount*=1.5
		shot.struck=[]
	if hero.role=='Mage' and special: shot.charged=true
	if hero.role=='Druid' and special: shot.bounce=true
	state.shots.append(shot)

func act(index):
	var hero=state.heroes[index]
	if hero.hp<=0: return
	for key in ['fire','cd','combo','dodge','immune','pose','swing','hurt']: hero[key]=max(0,hero[key]-1)
	var target=nearest(hero.pos,state.enemies)
	if not target: return
	var control=hero.input if hero.input.get('until',0)>=state.tick else {}
	if hero.bot or hero.auto: control=ai(hero,target)
	var manual=control.get('aim')!=null and not (hero.bot or hero.auto)
	var aim=control.aim if manual else target.pos
	hero.dir=hero.pos.angle_to_point(aim)
	var origin=hero.pos
	move_hero(hero,control.get('move',Vector2.ZERO),control.get('evade',false))
	var blink=hero.role=='Mage' and origin.distance_to(hero.pos)>30
	if blink: event(origin,'Blink',50,'shield')
	if (hero.dash==9 or blink) and 'Reprisal' in hero.items: burst(hero,origin,'Reprisal',125,28)
	var kit=ROLES[hero.role]
	var damage=kit.hit*(1.35 if 'Power' in hero.items else 1.0)*(1.25 if 'Fury' in state.team else 1.0)*(1+state.relics*0.03)*(1.5 if state.boost>state.tick else 1.0)
	damage*=1+0.05*hero.gear.get('Needle',0)
	var melee=hero.role=='Warden'
	var reach=140 if 'Titan' in hero.items else 100
	if control.get('attack',false) and not hero.fire and (not melee or manual or hero.pos.distance_to(target.pos)<=reach+target.r):
		var interval=2*roundi(kit.rate/(1.25 if 'Tempo' in hero.items else 1.0)/(1.25 if 'Rally' in state.team else 1.0))
		hero.fire=maxi(2,roundi(interval/(1+0.1*hero.gear.get('Flywheel',0))))
		hero.attacks+=1
		hero.pose=12
		var power=damage*(2 if 'Spark' in hero.items and hero.attacks%4==0 else 1)
		var special=combat.randf()<chance(hero)*0.01
		var cast=uid()
		if melee:
			hero.swing=16
			if special:
				reach+=45
				power*=1.4
				event(hero.pos,'Slam',reach,'shield')
			hero.swing_dir=hero.dir if manual else hero.pos.angle_to_point(target.pos)
			for enemy in state.enemies:
				var delta=enemy.pos-hero.pos
				if enemy.hp<=0 or delta.length()>reach+enemy.r: continue
				if special or delta.length()<=enemy.r or abs(angle_difference(delta.angle(),hero.swing_dir))<=kit.halfArc: hit(index,enemy,power,cast)
			if 'Aftershock' in hero.items and hero.attacks%3==0: burst(hero,hero.pos,'Aftershock',165,36)
		else:
			shoot(index,hero.dir,power,cast,false,special)
			if 'Twinshot' in hero.items and hero.attacks%3==0: shoot(index,hero.dir+0.035,power*0.8,uid(),false,special)
	if control.get('skill',false) and hero.cd<=6: hero.queued=aim
	if hero.queued!=null and not hero.cd:
		var point=bound(hero.pos.move_toward(hero.queued,320))
		hero.dir=hero.pos.angle_to_point(hero.queued)
		hero.queued=null
		hero.pose=20
		hero.cd=2*roundi(kit.cd*(0.7 if 'Focus' in hero.items else 1.0)/(1.2 if 'Concord' in state.team else 1.0))
		hero.cd=roundi(hero.cd/(1+0.15*hero.gear.get('Hourglass',0)))
		if hero.gear.has('Aurora'):
			for member in alive(): member.immune=max(member.immune,60*hero.gear.Aurora)
			event(hero.pos,'Aurora',120,'shield')
		match hero.role:
			'Mage':
				state.walls.append({id=uid(),pos=point,dir=hero.dir,source=index,time=360 if 'Inferno' in hero.items else 180})
				if 'Flashover' in hero.items: burst(hero,point,'Flashover',125,45)
			'Warden': pulse(index,hero.pos,false)
			'Druid':
				pulse(index,point,true)
				state.walls.append({id=uid(),grove=true,pos=point,r=145 if 'Canopy' in hero.items else 100,time=181})
			'Ranger':
				var spread=4 if 'Volley' in hero.items else 3
				var volley=uid()
				for step in range(-spread,spread+1): shoot(index,hero.dir+step*0.135,damage,volley,true)
	for key in ['tap','skill','evade']: hero.input[key]=false

func place_chest():
	for attempt in 32:
		var spot=Vector2(loot.randf_range(95,1705),loot.randf_range(95,805))
		if alive().any(func(hero): return hero.pos.distance_to(spot)<125): continue
		if state.chests.any(func(chest): return chest.pos.distance_to(spot)<95 or chest.get('drop',chest.pos).distance_to(spot)<85): continue
		if state.zones.any(func(zone): return zone.pos.distance_to(spot)<zone.r+25): continue
		state.chests.append({id=uid(),pos=spot,opened=0,born=state.tick})
		return true
	return false

func roll_item():
	if state.heroes.any(func(hero): return hero.hp<=0) and drops.randf()<0.3: return 'Revive'
	var roll=drops.randf()
	var tier=2 if roll<0.05 else (1 if roll<0.35 else 0)
	var pool=TREASURE.keys().filter(func(item): return item!='Revive' and TREASURE[item].tier==tier)
	return pool[drops.randi_range(0,pool.size()-1)]

func collect(living):
	var players=living.filter(func(member): return not member.offline)
	var humans=players.filter(func(member): return not member.bot and not member.auto)
	for chest in state.chests.duplicate():
		var point=chest.get('drop',chest.pos)
		var player=nearest(point,humans)
		if not player or player.pos.distance_to(point)>=185:
			player=nearest(point,players.filter(func(member): return member.id==chest.get('seeker',0)))
		if not player: continue
		if not chest.opened:
			if player.pos.distance_to(chest.pos)>=47: continue
			chest.item=roll_item()
			chest.opener=player.id
			if not player.bot and not player.auto:
				chest.reserved_until=state.tick+300
				chest.seeker=0
			chest.opened=state.tick
			state.opened+=1
			for step in 8:
				chest.drop=bound(chest.pos+Vector2.from_angle(player.pos.angle_to_point(chest.pos)+step*PI/4)*68)
				if living.all(func(member): return member.pos.distance_to(chest.drop)>21): break
			continue
		if state.tick-chest.opened<18 or player.pos.distance_to(chest.drop)>21: continue
		state.claimed+=1
		player.pickups+=1
		if chest.item=='Revive':
			var fallen=state.heroes.filter(func(member): return member.hp<=0)
			if fallen:
				for member in fallen:
					member.hp=ceili(member.max*0.5)
					member.immune=120
					member.hurt=0
					event(member.pos,'Revived',85,'heal')
				banner('Phoenix · Fallen allies revived')
				state.chests.erase(chest)
				continue
			chest.item='Phoenix Egg'
		player.gear[chest.item]=player.gear.get(chest.item,0)+1
		if chest.item=='Ironbark':
			player.max+=12
			heal(player,12)
		event(chest.drop,chest.item,60,'loot')
		player.found=chest.item
		player.found_until=state.tick+150
		state.chests.erase(chest)

func banner(label):
	state.banner=label
	state.banner_until=state.tick+125

func chorus(living):
	if not state.chorus or living.size()<2 or state.tick<state.chorus_ready: return
	if living.any(func(hero): return state.tick-hero.last_hit>=180): return
	state.chains+=1
	state.chorus_ready=state.tick+720
	if state.chorus=='Overdrive': state.boost=state.tick+240
	if state.chorus=='Thunderclap':
		for enemy in state.enemies:
			for hero in living: hurt(hero,enemy,36.0/living.size())
			if not enemy.boss: enemy.root=max(enemy.root,120)
	for hero in living:
		if state.chorus=='Lifeline':
			heal(hero,12)
			hero.immune=max(hero.immune,60)
		event(hero.pos,state.chorus,85,'shield')
	if state.get('banner_until',0)<state.tick: banner('Team burst · '+state.chorus)

func hazard(point,radius,duration,amount):
	state.zones.append({id=uid(),pos=point,r=radius,time=duration,total=duration,damage=amount})
	return state.zones.back()

static func zone_center(zone,point):
	if zone.has('end'): return Geometry2D.get_closest_point_to_segment(point,zone.pos,zone.end)
	return zone.pos

static func exposed(zone,point,margin=0):
	var distance=zone_center(zone,point).distance_to(point)
	return distance<=zone.r+margin and distance>=zone.get('inner',0)-margin

func special_attack(enemy,target):
	var axis=Vector2.from_angle(enemy.dir)
	match enemy.type:
		'Charger','Sniper':
			var charge=enemy.type=='Charger'
			enemy.windup=46 if charge else 62
			enemy.cd=148 if charge else 168
			var track=hazard(enemy.pos,36 if charge else 22,enemy.windup,20 if charge else 24)
			track.end=bound(enemy.pos+axis*(340 if charge else 860),enemy.r)
			if charge: enemy.destination=track.end
		'Mender':
			enemy.cd=168
			enemy.windup=30
			var wounded=state.enemies.filter(func(other): return other.hp>0 and other.id!=enemy.id and other.hp<other.max and other.pos.distance_to(enemy.pos)<325)
			var ally=nearest(enemy.pos,wounded)
			if ally:
				heal(ally,18+2*state.room)
				event(ally.pos,'Mend',28,'danger')
				state.events.back().origin=enemy.pos
			else: hazard(target.pos,54,44,11)
		'Blinker':
			enemy.cd=155
			enemy.windup=42
			enemy.destination=bound(target.pos+axis*22,enemy.r)
			hazard(enemy.destination,83,enemy.windup,19)
		'Bell':
			enemy.cd=153
			enemy.windup=59
			var ring=hazard(enemy.pos,208,enemy.windup,21)
			ring.inner=83
		'Bomber':
			enemy.cd=112
			enemy.windup=48
			hazard(enemy.pos,108,48,21)
		_:
			return false
	return true

func lane(point,direction):
	for step in range(-5,6): hazard(point+Vector2.from_angle(direction)*step*100,61,58,18)

func inside(point,wall):
	if wall.has('grove'): return false
	var delta=point-wall.pos
	return abs(delta.rotated(-wall.dir).x)<20 and delta.length()<98

func enemy_step(enemy,living):
	var target=nearest(enemy.pos,living)
	var distance=target.pos.distance_to(enemy.pos)
	var eye=enemy.type=='Eye'
	var brute=enemy.type=='Brute'
	var stats=MONSTERS.get(enemy.type,{})
	if not enemy.windup: enemy.dir=enemy.pos.angle_to_point(target.pos)
	var speed=2.8 if enemy.boss else stats.get('speed',{'Eye':2.4,'Brute':3.0,'Wisp':6.4}.get(enemy.type,3.2+0.22*state.room))
	var retreat=enemy.type=='Sniper' and distance<170
	enemy.walk=not enemy.root and not enemy.windup and (retreat or distance>stats.get('reach',70 if enemy.boss else (220 if eye else 32)))
	if enemy.walk:
		var direction=Vector2.from_angle(enemy.dir)*(-1 if retreat else 1)
		enemy.pos=bound(enemy.pos+direction*speed*(0.325 if enemy.slow else 0.5),enemy.r)
	if enemy.has('destination') and enemy.windup<=1:
		if not enemy.root: enemy.pos=enemy.destination
		enemy.erase('destination')
	for key in ['root','slow','windup','flash','cd']: enemy[key]=max(0,enemy[key]-1)
	var ready=enemy.boss or eye or distance<max(110 if brute else 55,stats.get('reach',0)+25)
	if not enemy.cd and ready and not special_attack(enemy,target):
		enemy.cd=72 if enemy.type=='King' else (130 if eye else 96)
		enemy.windup=48 if enemy.boss else (52 if brute else 38)
		var radius=84+state.room*4 if enemy.boss else (112 if brute else (76 if eye else 54))
		for victim in (living if enemy.boss else [target]): hazard(victim.pos,radius,enemy.windup,26 if enemy.boss or brute else 13)
		if enemy.boss:
			hazard(enemy.pos,110,48,25)
			if enemy.type=='Golem':
				for step in 8: hazard(target.pos+Vector2.from_angle(step*PI/4)*178,52,64,16)
			if enemy.type=='Oracle' or (enemy.type=='King' and enemy.hp<enemy.max*0.65): lane(target.pos,rng.randf()*PI)
			if enemy.type=='King' and enemy.hp<enemy.max*0.4:
				for victim in living: hazard(victim.pos,175,84,22)
	for wall in state.walls:
		if inside(enemy.pos,wall): enemy.burn[wall.source]=150
	for source in enemy.burn.keys():
		var mage=state.heroes[source]
		if state.tick%20==0: hurt(mage,enemy,9 if 'Embers' in mage.items else 5)
		enemy.burn[source]-=1
		if enemy.burn[source]<=0: enemy.burn.erase(source)

func shots():
	for shot in state.shots.duplicate():
		var end=shot.pos+shot.velocity
		if shot.role=='Ranger' and not shot.has('igniter') and 'Firelink' in state.team:
			for wall in state.walls:
				if inside(end,wall) or inside(shot.pos,wall):
					shot.igniter=wall.source
					event(end,'Firelink',19)
					break
		var closest=2.0
		var target=null
		for enemy in state.enemies:
			if enemy.hp<=0: continue
			if enemy.id in shot.get('struck',[]): continue
			var fraction=Geometry2D.segment_intersects_circle(shot.pos,end,enemy.pos,enemy.r+5)
			if shot.pos.distance_to(enemy.pos)<enemy.r+5: fraction=0.0
			if fraction>=0 and fraction<closest:
				closest=fraction
				target=enemy
		shot.pos=end
		shot.time-=1
		if target:
			hit(shot.source,target,shot.amount*(2 if shot.has('igniter') else 1),shot.cast,shot)
			if shot.has('piercing'):
				shot.struck.append(target.id)
				if shot.struck.size()<3: target=null
			elif shot.has('bounce') and not shot.has('struck'):
				var next=nearest(end,state.enemies.filter(func(other): return other.id!=target.id))
				if next and next.pos.distance_to(end)<235:
					shot.struck=[target.id]
					shot.amount*=0.6
					shot.velocity=end.direction_to(next.pos)*11
					target=null
		if target or not shot.time or not Rect2(Vector2.ZERO,CENTER*2).has_point(end): state.shots.erase(shot)

static func mass(unit):
	if unit.get('boss',false): return 5.0
	return 2.0 if unit.get('role')=='Warden' or unit.get('type')=='Brute' else 1.0

static func separate(first,second,predict=false):
	var delta=second.pos-first.pos
	var reach=first.r+second.r
	if delta.length_squared()>=reach*reach: return false
	var force=(delta.normalized() if delta!=Vector2.ZERO else Vector2.RIGHT)*(reach-delta.length())
	var weight=mass(second)/(mass(first)+mass(second))
	first.pos=bound(first.pos-force*weight,0 if first.has('role') else first.r)
	if not predict: second.pos=bound(second.pos+force*(1-weight),0 if second.has('role') else second.r)
	return force.length()>0.01

func collide(units):
	for iteration in 10:
		var moved=false
		for index in units.size():
			for other in range(index+1,units.size()):
				if separate(units[index],units[other]): moved=true
		if not moved: break

func battle():
	var living=alive()
	var stage=STAGES[state.room-1]
	var danger=ROUTES[state.route].get('hazard',stage.get('hazard',''))
	for group in [state.events,state.walls]:
		for item in group.duplicate():
			item.time-=1
			if item.time<=0: group.erase(item)
	if danger and state.clock%300==0:
		var point=living[rng.randi_range(0,living.size()-1)].pos
		if danger=='cross':
			lane(point,0)
			lane(point,PI/2)
		else:
			for step in 6: hazard(point+Vector2.from_angle(step*1.26)*(155 if step else 0),66,56,16)
	var units=living+state.enemies
	if state.clock%12==1: reserve_loot(living)
	for unit in units: unit.before=unit.hp
	for wall in state.walls:
		if wall.has('grove') and wall.time%60==1:
			for member in living:
				if member.pos.distance_to(wall.pos)<=wall.r: heal(member,3)
	for index in state.heroes.size(): act(index)
	for enemy in state.enemies:
		if enemy.hp>0: enemy_step(enemy,living)
	collide(units.filter(func(unit): return unit.hp>0 and not unit.get('dash',0)))
	shots()
	chorus(living)
	collect(living)
	for zone in state.zones.duplicate():
		zone.time-=1
		if zone.time>0: continue
		state.zones.erase(zone)
		event(zone.pos,'',zone.r,'danger')
		for hero in living:
			if not exposed(zone,hero.pos): continue
			if hero.immune:

				if not hero.hurt: event(hero.pos,'BLOCK',0,'shield')
				continue
			var damage=maxi(1,roundi(zone.damage*(0.75 if hero.role=='Warden' else 1.0))-2*hero.gear.get('Moonplate',0))
			hero.hp=max(0,hero.hp-damage)
			if hero.hp==0 and hero.gear.get('Phoenix Egg',0)>0:
				hero.gear['Phoenix Egg']-=1
				if hero.gear['Phoenix Egg']==0: hero.gear.erase('Phoenix Egg')
				hero.hp=ceili(hero.max*0.5)
				hero.immune=120
				event(hero.pos,'Reborn',80,'heal')
				continue
			hero.immune=32
			hero.hurt=24
	for unit in units:
		var amount=unit.before-unit.hp
		unit.erase('before')
		if amount<0: event(unit.pos,'+'+str(ceili(-amount)),0,'heal' if unit.has('role') else 'danger')
		if amount>0:
			if unit.has('role'): event(unit.pos,'-'+str(amount),0,'danger')
			else: event(unit.pos,str(ceili(amount)))
		if unit.hp<=0 and not unit.has('role'):
			if unit.type=='Bomber' and not unit.windup: hazard(unit.pos,120,54,20)
			if unit.type=='Brood' and state.enemies.size()<21:
				for side in [-1,1]: add_enemy('Skitter',bound(unit.pos+Vector2(25*side,0),11),18+state.room*3,11,32)
			state.kills+=1
			state.next_chest=max(state.last_chest+360,state.next_chest-30)
			state.enemies.erase(unit)
	if alive().is_empty():
		if not state.rescue:
			state.phase='result'
			return
		state.rescue=false
		for hero in state.heroes:
			hero.hp=ceili(hero.max*0.5)
			hero.immune=180
		banner('Shrine · Party revived')
	if state.clock>=state.next_chest and place_chest():
		state.last_chest=state.clock
		state.next_chest=state.clock+state.interval
	if not state.finale:
		if state.clock==ASSAULT:
			state.finale=true
			spawn(true)
			banner(stage.name if stage.has('boss') else 'Final wave')
		elif not state.enemies or (state.clock>=state.next_pack and state.enemies.size()<9): spawn()
		if state.clock%1800==0:
			for hero in alive(): heal(hero,22 if state.route=='Hollow' else 12)
			if state.clock==3600 and state.route in ['Quarry','Spire','Rift']:
				if state.route=='Quarry':
					for hero in state.heroes:
						hero.max+=8
						heal(hero,8)
				else: state.relics+=2 if state.route=='Spire' else 3
				banner(ROUTES[state.route].prize)
	elif not state.enemies or (stage.has('boss') and not state.enemies.any(func(enemy): return enemy.boss)):
		state.times.append(ceili(state.clock/60.0))
		if state.room==STAGES.size():
			state.phase='result'
			state.won=true
		else: reward()
	elif stage.has('boss') and state.clock%600==0 and state.enemies.size()<8: spawn()

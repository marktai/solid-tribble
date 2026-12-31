extends "res://content.gd"

const CENTER = Vector2(900,450)
const Terrain=preload('res://terrain.gd')
const FLIERS=['Wisp','Eye','Oracle']
const RUIN_RADIUS=60
const RUINS=[
	[],
	[Vector2(365,450),Vector2(640,300),Vector2(1160,300),Vector2(640,630),Vector2(1160,630),Vector2(1435,450)],
	[Vector2(315,240),Vector2(315,660),Vector2(620,450),Vector2(1180,450),Vector2(1485,240),Vector2(1485,660)],
	[Vector2(280,450),Vector2(545,235),Vector2(705,660),Vector2(1095,240),Vector2(1255,665),Vector2(1520,450)],
	[Vector2(300,300),Vector2(300,600),Vector2(660,450),Vector2(900,705),Vector2(1140,450),Vector2(1500,300),Vector2(1500,600)],
	[Vector2(215,450),Vector2(530,200),Vector2(530,700),Vector2(700,420),Vector2(1100,480),Vector2(1270,200),Vector2(1270,700),Vector2(1585,450)],
	[Vector2(400,230),Vector2(400,670),Vector2(650,280),Vector2(900,660),Vector2(1150,280),Vector2(1400,230),Vector2(1400,670)],
	[Vector2(300,245),Vector2(445,485),Vector2(750,725),Vector2(735,250),Vector2(1065,650),Vector2(1050,175),Vector2(1355,415),Vector2(1500,655)],
	[Vector2(265,450),Vector2(480,230),Vector2(480,670),Vector2(765,450),Vector2(1035,450),Vector2(1320,230),Vector2(1320,670),Vector2(1535,450)],
	[Vector2(335,245),Vector2(335,655),Vector2(580,450),Vector2(710,200),Vector2(710,700),Vector2(1090,200),Vector2(1090,700),Vector2(1220,450),Vector2(1465,245),Vector2(1465,655)]
]
const ASSAULT = 7200
const VICTORY_TICKS=84
const SWING_TICKS=18
const KNOCKBACK_TICKS=8
const RUSH=5
const SHOT_SPEED={'Mage':7.5,'Druid':8.5,'Ranger':15.0}
const PIERCE_SPEED=20.0
const GENERAL = ['Power','Tempo','Heart','Blink','Haste','Focus','Execution','Spark','Reprisal','Siphon','Frost']
var rng = RandomNumberGenerator.new()
var loot = RandomNumberGenerator.new()
var combat = RandomNumberGenerator.new()
var damage_rng=RandomNumberGenerator.new()
var drops = RandomNumberGenerator.new()
var trials=RandomNumberGenerator.new()
var trial_order=[]
var bounty={}
var assignments={}
var reactions=RandomNumberGenerator.new()
var minds={}
var reflexes={}
var state = {}
var online=false
var history=[]
var delayed_hits={}
var position_budgets={}
var hit_positions={}
const POSITION_TOLERANCE=10.0
const MAX_REWIND=9
const DODGE_WINDOW=4
var serial = 0

func _init(run_seed = randi()):
	rng.seed = run_seed
	loot.seed = run_seed ^ 347
	combat.seed = run_seed ^ 983
	damage_rng.seed=run_seed ^ 7193
	drops.seed = run_seed ^ 8841
	trials.seed=run_seed ^ 1347
	reactions.seed=run_seed ^ 2179
	reflexes.clear()
	trial_order.clear()
	state = {phase='lobby',tick=0,room=0,clock=0,heroes=[],bots=1,team=[],links=0,kills=0,opened=0,claimed=0,relics=0,path=[],map=[],times=[],deadline=0,route='',won=false,events=[],enemies=[],walls=[],shots=[],zones=[],chests=[]}
	state.completed=0
	state.pace=1
	build_map(run_seed)

func build_map(run_seed):
	var layout=RandomNumberGenerator.new()
	layout.seed=run_seed ^ 5137
	state.exits=[]
	for col in STAGES.size():
		var widths=[2,3] if col==0 or STAGES[col].has('boss') else [3,4,5]
		if col: widths.erase(state.map.back().size())
		var width=widths[layout.randi_range(0,widths.size()-1)]
		var pool=ROUTES.keys()
		var routes=[]
		for row in width: routes.append(pool.pop_at(layout.randi_range(0,pool.size()-1)))
		state.map.append(routes)
		state.exits.append([])
		if not col: continue
		var previous=state.map[col-1].size()
		var exits=state.exits[col-1]
		var first=0
		for row in previous:
			var remaining=previous-row-1
			var minimum=maxi(first,width-1-3*remaining)
			var maximum=mini(first+2,width-1)
			var boundary=float(row+1)*width/previous
			var last=clampi(floori(boundary+layout.randf_range(-0.65,0.65)),minimum,maximum)
			exits.append(range(first,last+1))
			var must_advance=last+3*remaining==width-1
			first=last+1 if must_advance or (last<width-1 and layout.randf()<0.35) else last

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
	state.options=range(state.map[0].size()) if not state.path else state.exits[state.room-1][state.path.back()]
	if state.options.size()==1: state.deadline=state.tick+180
	state.default_route=state.options[0]
	for row in state.options:
		if state.map[state.room][row]!=state.route:
			state.default_route=row
			break
	for hero in state.heroes: hero.vote=-1

func decide():
	var votes=[]
	for hero in state.heroes:
		if hero.bot or hero.offline: continue
		if hero.vote<0 and hero.auto and state.deadline-state.tick<1320: hero.vote=state.default_route
		if hero.vote<0 and state.tick<state.deadline: return
		if hero.vote>=0: votes.append(hero.vote)
	var winning=state.default_route
	var highest=0
	for lane in votes:
		if votes.count(lane)>highest:
			winning=lane
			highest=votes.count(lane)
	state.path.append(winning)
	state.route=state.map[state.room][winning]
	begin()

func command(hero,msg):
	for key in ['seq','vote','pick','deadline','bots','recipient']:
		if not msg.has(key): continue
		var number=msg[key]
		if not (number is int or number is float) or not is_finite(number) or abs(number)>2147483647 or number!=int(number): return
		msg[key]=int(number)
	if msg.get('seq',0)<=hero.seq: return
	hero.seq=int(msg.seq)
	match state.phase:
		'lobby':
			if hero.id==leader().id and msg.get('rush') is bool and not hero.ready:
				var pace=RUSH if msg.rush else 1
				if pace!=state.pace:
					state.pace=pace
					for member in state.heroes:
						if not member.bot: member.ready=false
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
			if msg.get('deadline')==state.deadline and msg.get('vote') in state.options: hero.vote=int(msg.vote)
		'result':
			if hero.id!=leader().id or msg.get('reset')!=true: return
			var roster=state.heroes
			var previous_tick=state.tick
			var previous_pace=state.pace
			_init()
			state.tick=previous_tick
			state.pace=previous_pace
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
			if online and not hero.auto:
				if msg.has('position') and msg.has('position_tick'):
					hero.input.position=msg.position
					hero.input.position_tick=msg.position_tick
				var view_tick=msg.get('view_tick',state.tick)
				hero.input.rewind=clampi(state.tick-view_tick,0,MAX_REWIND) if view_tick>0 else 0
				if msg.get('evade',false): hero.input.dodge_tick=msg.get('action_tick',state.tick)
				elif prior.get('evade',false): hero.input.dodge_tick=prior.get('dodge_tick',state.tick)
		'reward','team':
			if msg.get('phase')!=state.phase or msg.get('deadline')!=state.deadline or state.tick>=state.deadline: return
			if state.phase=='reward' and msg.has('give'):
				give_item(hero,msg.give,msg.get('recipient',-1))
			elif state.phase=='reward' and msg.get('giving') is bool: hero.giving=msg.giving
			elif msg.get('pick') in [0,1,2]: pick(hero,int(msg.pick))

func give_item(sender,item,recipient):
	if sender.bot or sender.offline or sender.has('gift') or recipient==sender.id: return
	if not item is String or item not in TREASURE or item=='Revive' or sender.gear.get(item,0)<1: return
	for member in state.heroes:
		if member.id!=recipient or member.offline: continue
		sender.gear[item]-=1
		if sender.gear[item]==0: sender.gear.erase(item)
		member.gear[item]=member.gear.get(item,0)+1
		if item=='Ironbark':
			sender.max-=12
			sender.hp=mini(sender.hp,sender.max)
			member.max+=12
		sender.gift={item=item,recipient=recipient}
		sender.giving=false
		return

func reward(phase='reward'):
	state.phase=phase
	state.deadline=state.tick+1200
	for hero in state.heroes:
		hero.offer=[]
		if phase=='reward':
			hero.erase('gift')
			hero.giving=false
		if phase!='reward' and hero.id!=leader().id: continue
		var party=phase=='team'
		var owned=state.team if party else hero.items
		var pool=(['Rally','Sanctuary','Fury','Concord'] if party else GENERAL).filter(func(item): return item not in owned)
		var special=[]
		if party: special=REACTIONS.filter(func(item): return item not in owned)
		else: special=ROLES[hero.role].talents.filter(func(item): return item not in owned)
		if not party and hero.role=='Druid' and state.room==1:
			var chain_pick=draw_one(THORN_TALENTS.duplicate())
			hero.offer.append(chain_pick)
			special.erase(chain_pick)
		elif special: hero.offer.append(draw_one(special))
		hero.offer.append(draw_one(pool))
		if special and (party or loot.randf()<0.6): hero.offer.append(draw_one(special))
		while hero.offer.size()<3: hero.offer.append(draw_one(pool))

func pick(hero,index):
	if index>=hero.offer.size(): return
	var item=hero.offer[index]
	hero.offer=[]
	if state.phase=='team': state.team.append(item)
	else: hero.items.append(item)
	if item=='Heart':
		hero.max+=40
		hero.hp+=40
	if item=='Sanctuary':
		for member in state.heroes:
			member.max+=35
			member.hp=member.max
	if state.heroes.any(func(member): return not member.offer.is_empty()): return
	if state.phase=='reward' and state.room%3==0: reward('team')
	else: travel()

func begin():
	position_budgets.clear()
	hit_positions.clear()
	minds.clear()
	state.trial={}
	assignments.clear()
	bounty={}
	history.clear()
	delayed_hits.clear()
	state.room+=1
	state.merge({phase='fight',clock=0,batch=0,finale=false,rescue=state.route=='Shrine',renewal=0,last_chest=0,interval=600 if state.route=='Vault' else 900},true)
	state.interval=roundi(float(state.interval)/state.pace)
	state.next_chest=state.interval
	for key in ['events','enemies','walls','shots','zones','chests']: state[key]=[]
	for index in state.heroes.size():
		var hero=state.heroes[index]
		hero.merge({pos=CENTER+Vector2((index-(state.heroes.size()-1)*0.5)*60,35),immune=40,input={},queued=null,walk=false,travel=Vector2.ZERO},true)
		for key in ['fire','cd','dash','dodge','hits','attacks','pose','swing','slam','hurt','combo','buffer']: hero[key]=0
		hero.hp=min(hero.max,max(hero.hp,15)+28)
		hero.erase('fire_until')
		hero.erase('fire_owner')
		hero.erase('sap_ready')
		hero.erase('gift')
		hero.erase('giving')
	for count in (5 if state.route=='Vault' else 3): place_chest()
	spawn()

static func bound(point:Vector2,margin=0):
	var inset=Vector2.ONE*(25+margin)
	return point.clamp(inset,CENTER*2-inset)

static func clear_ground(point,radius,room,start=null):
	point=Terrain.ground(point,radius,room,start)
	var reach=RUIN_RADIUS+radius
	for stone in RUINS[room]:
		if point.distance_squared_to(stone)<reach*reach:
			var normal=stone.direction_to(point)
			return stone+(normal if normal!=Vector2.ZERO else Vector2.RIGHT)*reach
	return point

static func clip_path(start,finish,radius,room,teleport=false):
	finish=Terrain.perimeter(finish,radius,room) if teleport else Terrain.clip(start,finish,radius,room)
	return stone_stop(start,finish,radius,room)

static func stone_stop(start,finish,radius,room):
	var axis=start.direction_to(finish)
	var length=start.distance_to(finish)
	var reach=RUIN_RADIUS+radius
	for stone in RUINS[room]:
		var offset=stone-start
		var along=axis.dot(offset)
		if along<=0 or along>length+reach: continue
		var chord=reach*reach-offset.length_squared()+along*along
		if chord>0: length=minf(length,maxf(0,along-sqrt(chord)))
	return start+axis*length

static func obstructed(start,finish,room):
	for stone in RUINS[room]:
		var closest=Geometry2D.get_closest_point_to_segment(stone,start,finish)
		if closest.distance_squared_to(stone)<RUIN_RADIUS*RUIN_RADIUS: return true
	return false

static func cast_point(start,aim,room):
	return stone_stop(start,Terrain.perimeter(bound(start.move_toward(aim,320)),0,room),2,room)

func steer(unit,goal):
	goal=Terrain.waypoint(unit.pos,goal,unit.r,state.room)
	var axis=unit.pos.direction_to(goal)
	var reach=RUIN_RADIUS+unit.r+3
	for stone in RUINS[state.room]:
		var offset=stone-unit.pos
		if offset.length_squared()>pow(reach+48,2) or axis.dot(offset)<=0: continue
		if Geometry2D.get_closest_point_to_segment(stone,unit.pos,goal).distance_to(stone)>=reach: continue
		var side=1 if axis.cross(offset)>=0 else -1
		return offset.normalized().rotated(-side*asin(minf(1.0,reach/offset.length())))
	return axis

func alive():
	return state.heroes.filter(func(hero): return hero.hp>0)

func spawn(final=false):
	var stage=STAGES[state.room-1]
	var boss=final and stage.has('boss')
	var tier=mini(3,int(state.clock*state.pace/1800.0))
	var depth=state.room-1
	var size=3+state.heroes.size()+depth
	var capacity=16+depth-state.enemies.size()
	var count=mini(capacity,size-1+int(tier/2.0))
	if final: count=1 if boss else maxi(1,mini(capacity,size+2))
	elif state.finale: count=mini(capacity,state.heroes.size()+1+floori(depth/3.0))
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
		if stage.effect=='pincer': direction=Vector2.from_angle(start+PI*(index%2)+0.24*(index-count*0.5))
		var kind=stage.boss if boss else pack[(index+state.batch)%pack.size()]
		var elite=final and not boss and index==0
		if stage.effect=='guard' and not boss and index==0 and state.batch%3==2:
			kind='Bastion'
			elite=true
		var stats=MONSTERS.get(kind,{})
		var health=(35+state.room*7)*(1+0.34*(state.heroes.size()-1))*stats.get('hp',{'Brute':1.8,'Wisp':0.7}.get(kind,1))*(4 if elite else 1)
		if boss: health=stage.hp*(1+0.8*(state.heroes.size()-1))
		var spot=CENTER-Vector2(0,145) if boss else bound(origin+direction*rng.randf_range(310,465),30)
		if origin.distance_to(spot)<210: spot=bound(origin-direction*340,30)
		var radius=31 if boss else (27 if elite else stats.get('r',23 if kind=='Brute' else 15))
		add_enemy(kind,spot,health,radius,56+index*8,boss,elite)
		if boss and stage.effect=='guard': add_enemy('Bastion',bound(spot+Vector2(100 if spot.x<CENTER.x else -100,0),27),health*0.12,27,70,false,true)
	state.batch+=1
	state.next_pack=state.clock+(14-tier)*60-depth*30

func add_enemy(kind,spot,health,radius,delay,boss=false,elite=false):
	spot=Terrain.perimeter(spot,radius,state.room) if kind in FLIERS else clear_ground(spot,radius,state.room)
	state.enemies.append({id=uid(),type=kind,pos=spot,hp=health,max=health,r=radius,boss=boss,elite=elite,burn={},cd=delay,windup=0,root=0,slow=0,flash=0,dir=0.0,walk=false,mark_until=0,bloom_until=0})

func tick():
	state.tick+=1
	match state.phase:
		'fight':
			state.clock+=1
			battle()
			if online:
				var poses={}
				for enemy in state.enemies: poses[enemy.id]=enemy.pos
				history.append(poses)
				if history.size()>MAX_REWIND: history.pop_front()
		'route': decide()
		'victory':
			if state.tick>=state.deadline:
				if state.won: state.phase='result'
				else: reward()
		'reward','team':
			var phase=state.phase
			for hero in state.heroes:
				if state.phase!=phase: break
				if hero.bot or state.tick>=state.deadline or (hero.auto and not hero.get('giving',false) and state.deadline-state.tick<1020): pick(hero,0)

func event(point,label,radius=0,kind='friendly'):
	state.events.append({id=uid(),pos=point,label=label,r=radius,kind=kind,time=32})

func heal(hero,amount):
	if hero.hp>0: hero.hp=min(hero.max,hero.hp+amount)

func roll_damage(maximum):
	return maximum*damage_rng.randi_range(85,100)/100.0

func hurt(hero,enemy,amount):
	if enemy.hp<=0: return
	hero.damage+=min(amount,enemy.hp)
	enemy.hp=max(0,enemy.hp-amount)
	enemy.flash=6

func burst(hero,point,label,radius,amount,ignore_id=-1):
	amount=roll_damage(amount)
	for enemy in state.enemies:
		if enemy.id==ignore_id or point.distance_to(enemy.pos)>radius: continue
		if obstructed(point,enemy.pos,state.room): continue
		hurt(hero,enemy,amount)
	event(point,label,radius)

func assist(index,source):
	if index==source: return
	state.links+=1
	state.heroes[source].assists+=1

func imbue(hero,source):
	if hero.get('fire_until',0)<=state.tick: event(hero.pos,'Ignite',26)
	hero.fire_until=state.tick+120
	hero.fire_owner=source

func fire_source(start,finish):
	for wall in state.walls:
		if wall.has('grove'): continue
		if inside(start,wall) or inside(finish,wall): return wall.source
		var axis=Vector2.from_angle(wall.dir+PI/2)*97
		if Geometry2D.segment_intersects_segment(start,finish,wall.pos-axis,wall.pos+axis)!=null: return wall.source
	return -1

func shared_hit(index,enemy,cast):
	var hero=state.heroes[index]
	if enemy.bloom_until>state.tick and hero.get('sap_ready',0)<=state.tick and hero.hp<hero.max and hero.hp>0:
		heal(hero,2)
		hero.sap_ready=state.tick+60
		assist(index,enemy.druid)
	if 'Shatter' in state.team and enemy.get('shatter_ready',0)<=state.tick:
		if enemy.mark_until<=state.tick:
			enemy.mark=index
			enemy.mark_cast=cast
			enemy.mark_until=state.tick+180
		elif enemy.mark_cast!=cast:
			enemy.mark_until=0
			enemy.shatter_ready=state.tick+60
			assist(index,enemy.mark)
			burst(hero,enemy.pos,'Shatter',115,20 if index==enemy.mark else 35)
	if 'Briarbind' in state.team:
		if hero.hits%5==0 and not enemy.boss: enemy.root=maxi(enemy.root,90)
		if (enemy.root or enemy.slow) and enemy.get('briar_ready',0)<=state.tick:
			enemy.briar_ready=state.tick+60
			burst(hero,enemy.pos,'Briarbind',115,28)
	if 'Wildfire' in state.team and hero.hits%5==0: enemy.burn[index]=150

func shared_skill(index):
	var hero=state.heroes[index]
	var nearby=alive().filter(func(member): return member.pos.distance_to(hero.pos)<=210)
	if 'Forge' in state.team:
		for member in nearby: imbue(member,index)
	if 'Renewal' in state.team and state.tick>=state.renewal:
		state.renewal=state.tick+240
		for member in alive(): heal(member,12 if nearby.size()>1 else 6)
		event(hero.pos,'Renewal',210,'heal')

func hit(index,enemy,amount,cast,shot={}):
	var hero=state.heroes[index]
	if Terrain.high(shot.get('start',hero.pos),state.room) and not Terrain.high(enemy.pos,state.room): amount*=1.2
	var source=shot.get('igniter',-1) if shot else fire_source(hero.pos,enemy.pos)
	if not shot and source<0: source=hero.get('fire_owner',-1)
	if source<0 and 'Firelink' in state.team and (hero.hits+1)%4==0: source=index
	if source>=0:
		amount*=2.0 if 'Firelink' in state.team else 1.35
		enemy.burn[source]=maxi(enemy.burn.get(source,0),140)
		assist(index,source)
		if not shot: event(enemy.pos,'',25)
	if hero.gear.has('Venom Crown'): enemy.venom=index
	if enemy.root or enemy.slow: amount*=1+0.25*hero.gear.get('Snowglass',0)
	if enemy.slow and 'Winter Bell' in hero.items: amount*=1.4
	if 'Deadeye' in hero.items and shot.has('piercing'): amount*=1+0.5*shot.struck.size()
	if shot.has('tracking') and 'Sporefall' in hero.items:
		enemy.bloom_until=state.tick+240
		enemy.druid=index
	if enemy.type=='Bastion' and not enemy.windup and cos(enemy.dir-enemy.pos.angle_to_point(hero.pos))>0.45:
		amount*=0.4
	if shot.get('charged',false):
		burst(hero,enemy.pos,'Sunburst',124,26)
		for foe in state.enemies:
			if foe.pos.distance_to(enemy.pos)<124 and not obstructed(enemy.pos,foe.pos,state.room): foe.burn[index]=120
	if hero.gear.has('Sun Lens') and combat.randf()<0.08*hero.gear['Sun Lens']:
		amount*=2
		event(enemy.pos,'CRIT',24)
	if 'Execution' in hero.items and enemy.hp<enemy.max*0.35: amount*=1.6
	if 'Longshot' in hero.items and shot.start.distance_to(shot.pos)>=240: amount*=1.65
	if 'Barbs' in hero.items and enemy.bloom_until>state.tick: amount*=1.6
	hurt(hero,enemy,amount)
	hero.dodge=maxi(0,hero.dodge-hero.gear.get('Quicklace',0))
	if enemy.get('trail_until',0)>state.tick and (enemy.trail_owner!=index or not shot.get('fan',false)):
		enemy.trail_until=0
		burst(state.heroes[enemy.trail_owner],enemy.pos,'Trail',105,24)
		if index!=enemy.trail_owner: hero.assists+=1
	if 'Trailblazer' in hero.items and shot.get('fan',false):
		enemy.trail_owner=index
		enemy.trail_until=state.tick+180
	if hero.gear.has('Echo Stone') and enemy.get('echo_until',0)<=state.tick:
		for wall in state.walls:
			if inside(enemy.pos,wall) or (wall.has('grove') and enemy.pos.distance_to(wall.pos)<=wall.r):
				enemy.echo_until=state.tick+30
				burst(hero,enemy.pos,'Echo',100,12*hero.gear['Echo Stone'])
				break
	if 'Fault Line' in hero.items and hero.slam and not enemy.boss: enemy.root=maxi(enemy.root,120)
	hero.hits+=1
	if hero.hits%8==0: heal(hero,3*hero.gear.get('Tide Bell',0))
	if hero.hits%5==0 and hero.gear.has('Nova Core'):
		burst(hero,enemy.pos,'Nova',135,42*hero.gear['Nova Core'])
	if hero.hits%4==0 and hero.gear.has('Static Loop'):
		var chain=nearest(enemy.pos,state.enemies.filter(func(other): return other.id!=enemy.id and not obstructed(enemy.pos,other.pos,state.room)))
		if chain and chain.pos.distance_to(enemy.pos)<285:
			hurt(hero,chain,roll_damage(18*hero.gear['Static Loop']))
			event(chain.pos,'Arc',32,'shield')
			state.events.back().origin=enemy.pos
	if 'Siphon' in hero.items and hero.hits%6==0: heal(hero,2)
	if 'Frost' in hero.items and not enemy.boss: enemy.slow=90
	if 'Pinning' in hero.items and shot.get('fan',false) and not enemy.boss: enemy.root=max(enemy.root,90)
	if 'Kindle' in hero.items: enemy.burn[index]=max(enemy.burn.get(index,0),120)
	if 'Supernova' in hero.items and enemy.burn: burst(hero,enemy.pos,'Supernova',100,14,enemy.id)
	if 'Bramble' in hero.items: burst(hero,enemy.pos,'Bramble',100,10,enemy.id)
	var healing=6 if 'Regrowth' in hero.items and hero.hits%5==0 else 0
	if 'Sap Flow' in hero.items and shot.has('tracking'): healing+=3
	if healing:
		var injured=alive()
		injured.sort_custom(func(first,second): return float(first.hp)/first.max<float(second.hp)/second.max)
		if injured: heal(injured[0],healing)
	shared_hit(index,enemy,cast)
	if enemy.get('last_cast',-1)==cast: return
	enemy.last_cast=cast
	for burner in enemy.burn:
		var mage=state.heroes[burner]
		if mage.combo or 'Combustion' not in mage.items: continue
		if combat.randf()<(0.2 if burner==index else 0.6):
			mage.combo=60
			mage.procs+=1
			if burner!=index:
				state.links+=1
				hero.assists+=1
			burst(mage,enemy.pos,'Combustion',96,44)

func knockback(hero,enemy,distance):
	if enemy.boss or enemy.hp<=0: return
	if enemy.has('charge_end') or enemy.has('destination'):
		for key in ['charge_end','charge_damage','charging','struck','destination']: enemy.erase(key)
		enemy.windup=0
		state.zones=state.zones.filter(func(zone): return zone.attacker!=enemy.id)
	var direction=hero.pos.direction_to(enemy.pos)
	if direction==Vector2.ZERO: direction=Vector2.from_angle(hero.dir)
	if enemy.has('impulse') and enemy.impulse.length()>distance: return
	enemy.impulse=direction*distance
	enemy.recoil=KNOCKBACK_TICKS

func pulse(index,point,bloom):
	var hero=state.heroes[index]
	var radius=(220 if 'Canopy' in hero.items else 145) if bloom else (260 if 'Bastion' in hero.items else 185)
	event(point,'Bloom' if bloom else 'Aegis',radius,'heal' if bloom else 'shield')
	var amount=roll_damage((48 if bloom else 62)*skill_power(hero))
	for enemy in state.enemies:
		if point.distance_to(enemy.pos)>radius+enemy.r: continue
		if obstructed(point,enemy.pos,state.room): continue
		hurt(hero,enemy,amount)
		if not bloom: knockback(hero,enemy,48)
		if not bloom and 'Winter Bell' in hero.items: enemy.slow=maxi(enemy.slow,240)
		if bloom:
			enemy.druid=index
			enemy.bloom_until=state.tick+240
			if not enemy.boss: enemy.root=180 if 'Grove' in hero.items else 96
	for member in alive():
		if member.id!=hero.id and member.pos.distance_to(point)>radius: continue
		if bloom: heal(member,18 if 'Grove' in hero.items else 9)
		else:
			member.immune=max(member.immune,108 if 'Bastion' in hero.items else 54)
			if 'Bulwark' in hero.items: heal(member,12)

static func nearest(point,units,room=0):
	var best=INF
	var target=null
	for unit in units:
		var distance=point.distance_squared_to(unit.pos)
		if room and distance<best and obstructed(point,unit.pos,room): distance+=5000000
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
		if assignments.has(bot.id): continue
		var best=null
		var cost=INF
		for chest in available:
			var score=bot.pos.distance_to(chest.get('drop',chest.pos))
			if chest.has('gold'): score-=400
			if chest.opened: score-=175+TREASURE[chest.item].tier*80
			if chest.get('item')=='Revive': score-=2400
			if chest.get('opener')==bot.id: score-=600
			if score<cost:
				best=chest
				cost=score
		if best:
			best.seeker=bot.id
			available.erase(best)

func bot_input(hero,target):
	if not minds.has(hero.id):
		if not reflexes.has(hero.id): reflexes[hero.id]=reactions.randi_range(7,8)
		minds[hero.id]={next=0,queue=[],active={}}
	var mind=minds[hero.id]
	if state.tick>=mind.next:
		var delay=reflexes[hero.id]+reactions.randi_range(-1,1)
		mind.queue.append({due=state.tick+delay,control=ai(hero,target)})
		mind.next=state.tick+reactions.randi_range(3,4)
	if mind.queue and mind.queue[0].due<=state.tick:
		mind.active=mind.queue.pop_front().control
	return mind.active

func ai(hero,target):
	var melee=hero.role=='Warden'
	var distance=hero.pos.distance_to(target.pos)
	var direction=target.pos.direction_to(hero.pos)
	var move=steer(hero,target.pos) if melee and distance>67 else Vector2.ZERO
	if not melee: move=direction.rotated(0.55 if distance<130 else (2.9 if distance>255 else PI/2))
	if hero.role=='Ranger' and distance>=130 and distance<=360: move=Vector2.ZERO
	if obstructed(hero.pos,target.pos,state.room): move=steer(hero,target.pos)
	var dodge=false
	var danger=false
	if assignments.has(hero.id):
		var goal=assignments[hero.id]
		move=steer(hero,goal) if hero.pos.distance_to(goal)>32 else Vector2.ZERO
	for chest in state.chests:
		if chest.get('seeker')!=hero.id: continue
		var point=chest.get('drop',chest.pos)
		move=steer(hero,point) if hero.pos.distance_to(point)>8 else Vector2.ZERO
		break
	for zone in state.zones:
		if zone.time>28 or not exposed(zone,hero.pos,12): continue
		move=zone_center(zone,hero.pos).direction_to(hero.pos)
		if zone.has('inner') and hero.pos.distance_to(zone.pos)<(zone.inner+zone.r)*0.5: move=-move
		if move==Vector2.ZERO and zone.has('end'): move=zone.pos.direction_to(zone.end).orthogonal()
		if move==Vector2.ZERO: move=Vector2.RIGHT
		if bound(hero.pos+move*60).distance_to(hero.pos)<28: move=-move
		dodge=zone.time<=24 and not hero.immune
		danger=true
		break
	return {move=move,aim=target.pos,evade=dodge,attack=melee or not hero.bot or state.clock%120<90,skill=not melee or distance<155 or danger}

static func site_index(room,point):
	var stage=STAGES[room-1]
	if not stage.has('sites'): return -1
	for index in stage.sites.size():
		if point.distance_squared_to(stage.sites[index])<=stage.radius*stage.radius: return index
	return -1

static func move_hero(hero,move,dodge,room):
	var effect=STAGES[room-1].effect
	var site=site_index(room,hero.pos)
	if effect=='well' and site>=0: hero.cd=maxi(0,hero.cd-1)
	if dodge and hero.dodge<=6: hero.buffer=8
	if hero.buffer: hero.buffer-=1
	if hero.buffer and not hero.dodge:
		hero.buffer=0
		hero.dodge=48 if 'Blink' in hero.items else 96
		hero.immune=max(24,hero.immune)
		hero.dash=10
		hero.travel=move if move!=Vector2.ZERO else Vector2.from_angle(hero.dir)
		if effect=='gate' and site>=0: hero.pos=STAGES[room-1].sites[1-site]
		if hero.role=='Ranger':
			hero.fire=0
			hero.dodge=roundi(hero.dodge*0.75)
		if hero.role=='Mage':
			var landing=clip_path(hero.pos,bound(hero.pos+hero.travel*134),hero.r,room,true)
			hero.pos=clear_ground(landing,hero.r,room)
			hero.dash=1
		if 'Quiver' in hero.items: hero.cd=max(0,hero.cd-60)

	hero.walk=move!=Vector2.ZERO or hero.dash>0
	var start=hero.pos
	if hero.dash:
		hero.pos=bound(hero.pos+hero.travel*9.5)
		hero.dash-=1
	else:
		var pace={'Warden':2.7,'Ranger':3.5,'Mage':2.85,'Druid':3.1}[hero.role]
		if hero.role=='Warden':
			if hero.slam: pace*=0.4
			elif hero.swing: pace*=0.6
		if effect=='marsh' and site>=0: pace*=0.75
		hero.pos=bound(hero.pos+move*pace*(1.22 if 'Haste' in hero.items else 1.0)*(1+0.07*hero.gear.get('Windstep',0)))
	hero.pos=clear_ground(hero.pos,hero.r,room,start)

func shoot(index,direction,amount,cast,fan=false,special=false,rewind=0):
	var hero=state.heroes[index]
	var axis=Vector2.from_angle(direction)
	var pierce=special and hero.role=='Ranger'
	var speed=PIERCE_SPEED if pierce else SHOT_SPEED[hero.role]
	var shot={id=uid(),start=hero.pos,pos=hero.pos+axis*5,velocity=axis*speed,role=hero.role,source=index,amount=amount,cast=cast,fan=fan,time=76 if hero.role=='Ranger' else 108}
	if pierce:
		shot.piercing=true
		shot.amount*=1.5
		shot.struck=[]
	if hero.role=='Mage' and special: shot.charged=true
	if hero.role=='Druid': shot.struck=[]
	if hero.has('fire_owner'): shot.igniter=hero.fire_owner
	if rewind>0: shot.rewind=rewind
	state.shots.append(shot)

static func hammer_pose(hero,direction):
	if hero.attacks%3==0:
		hero.pose=0
		hero.swing=0
		hero.slam=20
		hero.slam_origin=hero.pos
	else:
		hero.slam=0
		hero.swing=SWING_TICKS
		hero.swing_dir=direction

static func attack_ticks(hero,team):
	var interval=2*roundi(ROLES[hero.role].rate/(1.25 if 'Tempo' in hero.items else 1.0)/(1.25 if 'Rally' in team else 1.0))
	return maxi(2,roundi(interval/(1+0.1*hero.gear.get('Flywheel',0))))

static func skill_power(hero):
	return 1.0+0.10*hero.gear.get('Rune Fang',0)

static func skill_ticks(hero,team):
	var base=2*roundi(ROLES[hero.role].cd*(0.7 if 'Focus' in hero.items else 1.0)/(1.2 if 'Concord' in team else 1.0))
	return roundi(base/(1+0.15*hero.gear.get('Hourglass',0)+0.08*hero.gear.get('Swift Charm',0)))

func accept_position(hero,control):
	var point=control.position
	var stamp=control.position_tick
	control.erase('position')
	control.erase('position_tick')
	if not point is Vector2 or not point.is_finite() or not stamp is int: return
	if stamp<state.tick-MAX_REWIND or stamp>state.tick+1 or stamp<state.tick-state.clock: return
	var error=point-hero.pos
	if error.length()>POSITION_TOLERANCE or bound(point)!=point: return
	if clip_path(hero.pos,point,hero.r,state.room).distance_to(point)>0.1: return
	var budget=position_budgets.get(hero.id,{tick=state.tick-1,stamp=-1,credit=8.0})
	if stamp<=budget.stamp or budget.tick==state.tick: return
	budget.credit=minf(8.0,budget.credit+0.1*(state.tick-budget.tick))
	budget.tick=state.tick
	budget.stamp=stamp
	position_budgets[hero.id]=budget
	if error.length_squared()>0.01 and control.move!=Vector2.ZERO and not hero.dash:
		var adjustment=error.limit_length(minf(3.0,budget.credit))
		hero.pos+=adjustment
		budget.credit-=adjustment.length()
	hit_positions[hero.id]=point

func hit_position(hero):
	var point=hit_positions.get(hero.id,hero.pos)
	if point==hero.pos or point.distance_to(hero.pos)>POSITION_TOLERANCE: return hero.pos
	return point if clip_path(hero.pos,point,hero.r,state.room).distance_to(point)<=0.1 else hero.pos

static func aim_point(hero,target,manual,move):
	if manual!=null and manual!=hero.pos: return manual
	if target and target.pos!=hero.pos: return target.pos
	var facing=move.normalized() if move!=Vector2.ZERO else Vector2.from_angle(hero.dir)
	return hero.pos+facing*320

func act(index):
	var hero=state.heroes[index]
	var automated=hero.bot or hero.auto
	if not automated or hero.hp<=0: minds.erase(hero.id)
	if hero.hp<=0: return
	for key in ['fire','cd','combo','dodge','immune','pose','swing','slam','hurt']: hero[key]=max(0,hero[key]-1)
	var target=nearest(hero.pos,state.enemies,state.room)
	if automated and not target:
		minds.erase(hero.id)
		return
	if not automated and target and obstructed(hero.pos,target.pos,state.room): target=null
	var control=hero.input if hero.input.get('until',0)>=state.tick else {}
	if automated: control=bot_input(hero,target)
	var rewind=mini(control.get('rewind',0),history.size())
	var past=history[-rewind] if rewind>0 else {}
	var manual=control.get('aim')!=null and not automated
	var aim=aim_point(hero,target,control.get('aim'),control.get('move',Vector2.ZERO))
	if automated and not control: aim=hero.pos+Vector2.from_angle(hero.dir)
	hero.dir=hero.pos.angle_to_point(aim)
	var origin=hero.pos
	move_hero(hero,control.get('move',Vector2.ZERO),control.get('evade',false),state.room)
	if online and not automated and control.has('position'): accept_position(hero,control)
	if hero.get('fire_until',0)<=state.tick:
		hero.erase('fire_owner')
		hero.erase('fire_until')
	var warped=origin.distance_squared_to(hero.pos)>40000
	if warped: event(hero.pos,'Warp',65,'shield')
	var fire=fire_source(hero.pos if warped else origin,hero.pos)
	if fire>=0: imbue(hero,fire)
	var blink=hero.role=='Mage' and origin.distance_to(hero.pos)>30
	if (hero.dash==9 or blink) and delayed_hits.has(hero.id) and control.get('evade',false):
		var stamp=control.get('dodge_tick',state.tick)
		if stamp>=state.tick-MAX_REWIND and stamp<=delayed_hits[hero.id].tick:
			delayed_hits.erase(hero.id)
			event(hero.pos,'DODGE',0,'shield')
	if blink:
		event(origin,'Blink',50,'shield')
		if 'Cinder Step' in hero.items: state.walls.append({id=uid(),pos=origin,dir=hero.travel.angle(),source=index,time=180})
	if (hero.dash==9 or blink) and 'Reprisal' in hero.items: burst(hero,origin,'Reprisal',125,28)
	var kit=ROLES[hero.role]
	var damage=kit.hit*(1.35 if 'Power' in hero.items else 1.0)*(1.25 if 'Fury' in state.team else 1.0)*(1+state.relics*0.03)
	damage*=1+0.05*hero.gear.get('Needle',0)
	var melee=hero.role=='Warden'
	var reach=140 if 'Titan' in hero.items else 100
	var slam=melee and hero.attacks%3==2
	if slam: reach+=45
	var target_pos=past.get(target.id,target.pos) if target and melee and not automated else aim
	if control.get('attack',false) and not hero.fire and (not melee or manual or not target or hero.pos.distance_to(target_pos)<=reach+target.r):
		hero.fire=attack_ticks(hero,state.team)
		hero.attacks+=1
		hero.pose=12
		var power=damage*(2 if 'Spark' in hero.items and hero.attacks%4==0 else 1)
		var cast=uid()
		if melee:
			hammer_pose(hero,hero.dir if manual or not target else hero.pos.angle_to_point(target_pos))
			if slam:
				power*=1.8 if 'Momentum' in hero.items else 1.4
				if 'Aftershock' in hero.items: power+=36
			power=roll_damage(power)
			for enemy in state.enemies:
				var delta=past.get(enemy.id,enemy.pos)-hero.pos
				if enemy.hp<=0 or delta.length()>reach+enemy.r: continue
				if obstructed(hero.pos,hero.pos+delta,state.room): continue
				if slam or delta.length()<=enemy.r or abs(angle_difference(delta.angle(),hero.swing_dir))<=kit.halfArc:
					hit(index,enemy,power,cast)
					knockback(hero,enemy,72 if slam else 36)
		else:
			var special=(hero.role=='Ranger' and not hero.walk) or (hero.role=='Mage' and combat.randf()<kit.chance*0.01)
			shoot(index,hero.dir,roll_damage(power),cast,false,special,rewind)
			if 'Twinshot' in hero.items and hero.attacks%3==0: shoot(index,hero.dir+0.035,roll_damage(power*0.8),uid(),false,special,rewind)
	if control.get('skill',false) and hero.cd<=6: hero.queued=aim
	if hero.queued!=null and not hero.cd:
		var point=cast_point(hero.pos,hero.queued,state.room)
		hero.dir=hero.pos.angle_to_point(hero.queued)
		hero.queued=null
		hero.pose=20
		hero.cd=skill_ticks(hero,state.team)
		shared_skill(index)
		if hero.gear.has('Aurora'):
			for member in alive(): member.immune=max(member.immune,60*hero.gear.Aurora)
			event(hero.pos,'Aurora',120,'shield')
		match hero.role:
			'Mage':
				state.walls.append({id=uid(),pos=point,dir=hero.dir,source=index,time=360 if 'Inferno' in hero.items else 180})
				if 'Crossfire' in hero.items: state.walls.append({id=uid(),pos=point,dir=hero.dir+PI/2,source=index,time=state.walls.back().time})
				if 'Flashover' in hero.items: burst(hero,point,'Flashover',125,45*skill_power(hero))
			'Warden': pulse(index,hero.pos,false)
			'Druid':
				pulse(index,point,true)
				state.walls.append({id=uid(),grove=true,pos=point,r=145 if 'Canopy' in hero.items else 100,time=181})
			'Ranger':
				var spread=4 if 'Volley' in hero.items else 3
				var volley=uid()
				damage=roll_damage(damage*skill_power(hero))
				for step in range(-spread,spread+1): shoot(index,hero.dir+step*0.135,damage,volley,true,false,rewind)
	for key in ['tap','skill','evade']: hero.input[key]=false

func place_chest(gold=false):
	for attempt in 32:
		var spot=Vector2(loot.randf_range(95,1705),loot.randf_range(95,805))
		if clear_ground(spot,30,state.room)!=spot: continue
		if alive().any(func(hero): return hero.pos.distance_to(spot)<125): continue
		if state.chests.any(func(chest): return chest.pos.distance_to(spot)<95 or chest.get('drop',chest.pos).distance_to(spot)<85): continue
		if state.zones.any(func(zone): return zone.pos.distance_to(spot)<zone.r+25): continue
		state.chests.append({id=uid(),pos=spot,opened=0,born=state.tick})
		if gold: state.chests.back().gold=true
		return true
	return false

static func chest_tier(gold,roll):
	if gold: return 2 if roll==0 else 1
	return 2 if roll==0 else (1 if roll<=20 else 0)

func roll_item(gold=false):
	if state.heroes.any(func(hero): return hero.hp<=0) and drops.randf()<0.3: return 'Revive'
	var tier=chest_tier(gold,drops.randi_range(0,4 if gold else 100))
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
			chest.item=roll_item(chest.has('gold'))
			chest.opener=player.id
			if not player.bot and not player.auto:
				chest.reserved_until=state.tick+300
				chest.seeker=0
			chest.opened=state.tick
			state.opened+=1
			chest.drop=chest.pos
			for step in 8:
				var candidate=bound(chest.pos+Vector2.from_angle(player.pos.angle_to_point(chest.pos)+step*PI/4)*68)
				if Terrain.high(candidate,state.room)!=Terrain.high(chest.pos,state.room): continue
				chest.drop=clear_ground(candidate,22,state.room,chest.pos)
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

func hazard(point,radius,duration,amount,attacker=0):
	if attacker and amount: amount=roll_damage(amount)
	state.zones.append({attacker=attacker,id=uid(),pos=point,r=radius,time=duration,total=duration,damage=amount})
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
			var track=hazard(enemy.pos,enemy.r+target.r if charge else 22,enemy.windup,0 if charge else 24,enemy.id)
			track.end=bound(enemy.pos+axis*(340 if charge else 860),enemy.r)
			if not charge: track.end=stone_stop(enemy.pos,track.end,0,state.room)
			if charge:
				track.warning=true
				track.end=clip_path(enemy.pos,track.end,enemy.r,state.room)
				enemy.charge_end=track.end
				enemy.charge_damage=roll_damage(20)
				enemy.struck=[]
				enemy.walk=false
		'Mender':
			enemy.cd=168
			enemy.windup=30
			var wounded=state.enemies.filter(func(other): return other.hp>0 and other.id!=enemy.id and other.hp<other.max and other.pos.distance_to(enemy.pos)<325)
			var ally=nearest(enemy.pos,wounded)
			if ally:
				heal(ally,18+2*state.room)
				event(ally.pos,'Mend',28,'danger')
				state.events.back().origin=enemy.pos
			else: hazard(target.pos,54,44,11,enemy.id)
		'Blinker':
			enemy.cd=155
			enemy.windup=42
			var destination=bound(target.pos+axis*22,enemy.r)
			enemy.destination=clear_ground(destination,enemy.r,state.room)
			hazard(enemy.destination,83,enemy.windup,19,enemy.id)
		'Bell':
			enemy.cd=153
			enemy.windup=59
			var ring=hazard(enemy.pos,208,enemy.windup,21,enemy.id)
			ring.inner=83
		'Bomber':
			enemy.cd=112
			enemy.windup=48
			hazard(enemy.pos,108,48,21,enemy.id)
		_:
			return false
	return true

func lane(point,direction,attacker=0):
	for step in range(-5,6): hazard(point+Vector2.from_angle(direction)*step*100,61,58,18,attacker)

func inside(point,wall):
	if wall.has('grove'): return false
	var delta=point-wall.pos
	return abs(delta.rotated(-wall.dir).x)<20 and delta.length()<98 and not obstructed(wall.pos,point,state.room)

func queue_hit(hero,attacker,damage):
	if hero.immune:
		if not hero.hurt: event(hero.pos,'BLOCK',0,'shield')
		return
	if delayed_hits.has(hero.id): return
	var grace=DODGE_WINDOW if online and not hero.auto and not hero.bot and not hero.dodge else 0
	delayed_hits[hero.id]={attacker=attacker,tick=state.tick,due=state.tick+grace,damage=damage}

func charge_step(enemy,living):
	var start=enemy.pos
	if not enemy.root:
		enemy.pos=start.move_toward(enemy.charge_end,8 if enemy.slow else 12)
	if start!=enemy.pos:
		enemy.charging=true
		enemy.walk=true
		for hero in living:
			if hero.id in enemy.struck: continue
			var closest=Geometry2D.get_closest_point_to_segment(hero.pos,start,enemy.pos)
			if closest.distance_to(hero.pos)>enemy.r+hero.r: continue
			var point=hit_position(hero)
			if Geometry2D.get_closest_point_to_segment(point,start,enemy.pos).distance_to(point)>enemy.r+hero.r: continue
			enemy.struck.append(hero.id)
			queue_hit(hero,enemy.id,enemy.charge_damage)
	if enemy.root or enemy.pos==enemy.charge_end:
		enemy.erase('charge_end')
		enemy.erase('charge_damage')
		enemy.erase('struck')
		event(enemy.pos,'',enemy.r+8,'danger')

func boss_pattern(enemy,living):
	enemy.windup=48
	enemy.cd=108
	match enemy.type:
		'Golem':
			banner('Fault rings · Dodge inward')
			for step in 3:
				var ring=hazard(enemy.pos,160+140*step,48+step*23,22,enemy.id)
				ring.inner=75+140*step
		'Oracle':
			banner('Star wheel · Step between rays')
			for step in 6:
				var axis=Vector2.from_angle(enemy.dir+step*PI/6)
				var line=hazard(enemy.pos-axis*720,25,50+step*9,19,enemy.id)
				line.end=enemy.pos+axis*720
		'King':
			banner('Ash march · Leave the marked paths')
			for hero in living:
				var axis=enemy.pos.direction_to(hero.pos)
				for step in 4: hazard(hero.pos+axis*(step-1)*105,74,46+step*14,21,enemy.id)
			hazard(enemy.pos,140,70,24,enemy.id)

func enemy_step(enemy,living):
	var target=nearest(enemy.pos,living,state.room)
	var distance=target.pos.distance_to(enemy.pos)
	var eye=enemy.type=='Eye'
	var brute=enemy.type=='Brute'
	var stats=MONSTERS.get(enemy.type,{})
	enemy.erase('charging')
	if not enemy.windup and not enemy.has('charge_end'): enemy.dir=enemy.pos.angle_to_point(target.pos)
	var speed=2.8 if enemy.boss else stats.get('speed',{'Eye':2.4,'Brute':3.0,'Wisp':6.4}.get(enemy.type,3.2+0.22*state.room))
	var covered=obstructed(enemy.pos,target.pos,state.room)
	var retreat=enemy.type=='Sniper' and distance<170 and not covered
	var blocked=covered or (enemy.type=='Charger' and distance<270 and Terrain.clip(enemy.pos,target.pos,enemy.r,state.room).distance_to(target.pos)>1)
	enemy.walk=not enemy.root and not enemy.windup and (blocked or retreat or distance>stats.get('reach',70 if enemy.boss else (220 if eye else 32)))
	if enemy.has('recoil'):
		enemy.walk=false
		var weight=2.0*enemy.recoil/(KNOCKBACK_TICKS*(KNOCKBACK_TICKS+1))
		push_unit(enemy,enemy.impulse*weight,state.room)
		enemy.recoil-=1
		if enemy.recoil==0:
			enemy.erase('recoil')
			enemy.erase('impulse')
	elif enemy.has('charge_end'):
		if enemy.windup<=1: charge_step(enemy,living)
	elif enemy.walk:
		var direction=Vector2.from_angle(enemy.dir)*(-1 if retreat else 1)
		var grounded=enemy.type not in FLIERS
		if grounded and STAGES[state.room-1].effect=='marsh' and site_index(state.room,enemy.pos)>=0: speed*=0.45
		if grounded and not retreat: direction=steer(enemy,target.pos)
		var next=bound(enemy.pos+direction*speed*(0.325 if enemy.slow else 0.5),enemy.r)
		enemy.pos=clear_ground(next,enemy.r,state.room,enemy.pos) if grounded else Terrain.perimeter(next,enemy.r,state.room)
	if enemy.has('destination') and enemy.windup<=1:
		if not enemy.root: enemy.pos=enemy.destination
		enemy.erase('destination')
	for key in ['root','slow','windup','flash','cd']: enemy[key]=max(0,enemy[key]-1)
	var ready=enemy.boss or eye or distance<max(110 if brute else 55,stats.get('reach',0)+25)
	if covered and enemy.type!='Blinker': ready=false
	var prior_zones=state.zones.size()
	if enemy.type=='Charger' and not enemy.cd:
		ready=ready and not enemy.root and clip_path(enemy.pos,target.pos,enemy.r,state.room).distance_to(target.pos)<1
	if enemy.boss and enemy.hp<=enemy.max*0.5 and not enemy.has('enraged'):
		enemy.enraged=true
		enemy.pattern=true
		enemy.cd=enemy.windup
	if not enemy.cd and not covered and enemy.get('pattern',false):
		boss_pattern(enemy,living)
		enemy.pattern=false
	elif not enemy.cd and not enemy.has('recoil') and ready and not special_attack(enemy,target):
		enemy.cd=72 if enemy.type=='King' else (130 if eye else 96)
		enemy.windup=48 if enemy.boss else (52 if brute else 38)
		var radius=84+state.room*4 if enemy.boss else (112 if brute else (76 if eye else 54))
		for victim in (living if enemy.boss else [target]): hazard(victim.pos,radius,enemy.windup,26 if enemy.boss or brute else 13,enemy.id)
		if enemy.boss:
			enemy.pattern=enemy.has('enraged')
			hazard(enemy.pos,110,48,25,enemy.id)
			if enemy.type=='Golem':
				for step in 8: hazard(target.pos+Vector2.from_angle(step*PI/4)*178,52,64,16,enemy.id)
			if enemy.type=='Oracle' or (enemy.type=='King' and enemy.hp<enemy.max*0.65): lane(target.pos,rng.randf()*PI,enemy.id)
			if enemy.type=='King' and enemy.hp<enemy.max*0.4:
				for victim in living: hazard(victim.pos,175,84,22,enemy.id)
	for index in range(prior_zones,state.zones.size()):
		var zone=state.zones[index]
		zone.origin=enemy.destination if enemy.type=='Blinker' else enemy.pos
	for wall in state.walls:
		if inside(enemy.pos,wall):
			enemy.burn[wall.source]=150
			if not enemy.has('wall_until'): enemy.wall_until={}
			enemy.wall_until[wall.source]=state.tick+150
	for source in enemy.burn.keys():
		var mage=state.heroes[source]
		if state.tick%20==0:
			var power=skill_power(mage) if enemy.get('wall_until',{}).get(source,0)>state.tick else 1.0
			hurt(mage,enemy,roll_damage((9 if 'Embers' in mage.items else 5)*power))
		enemy.burn[source]-=1
		if enemy.burn[source]<=0: enemy.burn.erase(source)

func shots():
	for shot in state.shots.duplicate():
		var rewind=shot.get('rewind',0)
		if rewind: shot.erase('rewind')
		for age in range(rewind,-1,-1):
			if advance_shot(shot,history[-age] if age else {}):
				state.shots.erase(shot)
				break

static func thorn_radius(hero): return 340 if 'Far Roots' in hero.items else 235
static func thorn_chance(hero): return 0.7 if 'Wild Relay' in hero.items else 0.5
static func thorn_retention(hero): return 0.8 if 'Steel Briars' in hero.items else 0.6

func chain_thorn(shot,target,past):
	var hero=state.heroes[shot.source]
	shot.struck.append(target.id)
	var center=past.get(target.id,target.pos)
	var radius=thorn_radius(hero)
	var closest=radius*radius
	var candidate=null
	for foe in state.enemies:
		if foe.hp<=0 or foe.id in shot.struck or (past and not past.has(foe.id)): continue
		var distance=center.distance_squared_to(past.get(foe.id,foe.pos))
		if distance<=closest and not obstructed(center,past.get(foe.id,foe.pos),state.room):
			closest=distance
			candidate=foe
	if candidate==null: return false
	var previous_hops=shot.struck.size()-1
	if previous_hops>0 and combat.randf()>=pow(thorn_chance(hero),previous_hops): return false
	shot.tracking=candidate.id
	shot.amount*=thorn_retention(hero)
	shot.velocity=shot.pos.direction_to(past.get(candidate.id,candidate.pos))*11
	shot.time=90
	return true

func advance_shot(shot,past):
	var tracking=shot.get('tracking',0)
	if tracking:
		var found=false
		for foe in state.enemies:
			if foe.id!=tracking or foe.hp<=0: continue
			shot.velocity=shot.pos.direction_to(past.get(foe.id,foe.pos))*11
			found=true
			break
		if not found: return true
	var end=shot.pos+shot.velocity
	var wall_hit=stone_stop(shot.pos,end,3,state.room)
	var stopped=wall_hit.distance_squared_to(end)>0.0001
	var closest=shot.pos.distance_to(wall_hit)/shot.velocity.length() if stopped else 2.0
	var target=null
	for enemy in state.enemies:
		if tracking and enemy.id!=tracking: continue
		if enemy.hp<=0 or (past and not past.has(enemy.id)): continue
		var center=past.get(enemy.id,enemy.pos)
		if enemy.id in shot.get('struck',[]): continue
		var fraction=Geometry2D.segment_intersects_circle(shot.pos,end,center,enemy.r+5)
		if shot.pos.distance_to(center)<enemy.r+5: fraction=0.0
		if fraction>=0 and fraction<closest:
			closest=fraction
			target=enemy
	if not shot.has('igniter'):
		var source=fire_source(shot.pos,shot.pos.lerp(end,closest) if target else end)
		if source>=0:
			shot.igniter=source
			event(end,'Ignite',19)
	shot.pos=wall_hit if stopped else end
	shot.time-=1
	if target:
		hit(shot.source,target,shot.amount,shot.cast,shot)
		if shot.has('piercing'):
			shot.struck.append(target.id)
			if shot.struck.size()<3: target=null
		elif shot.role=='Druid' and chain_thorn(shot,target,past): target=null
	return stopped or target!=null or not shot.time or not Rect2(Vector2.ZERO,CENTER*2).has_point(end)

static func mass(unit):
	if unit.get('boss',false): return 5.0
	return 2.0 if unit.get('role')=='Warden' or unit.get('type')=='Brute' else 1.0

static func push_unit(unit,force,room):
	var next=bound(unit.pos+force,0 if unit.has('role') else unit.r)
	if unit.get('type') in FLIERS: unit.pos=Terrain.perimeter(next,unit.r,room)
	else: unit.pos=clear_ground(Terrain.clip(unit.pos,next,unit.r,room),unit.r,room,unit.pos)

static func separate(first,second,room,predict=false):
	if first.has('charging') or second.has('charging'): return false
	var delta=second.pos-first.pos
	var reach=first.r+second.r
	if delta.length_squared()>=reach*reach: return false
	var force=(delta.normalized() if delta!=Vector2.ZERO else Vector2.RIGHT)*(reach-delta.length())
	var weight=mass(second)/(mass(first)+mass(second))
	if first.get('type')=='Charger' and first.windup: weight=0.0
	if second.get('type')=='Charger' and second.windup: weight=1.0
	push_unit(first,-force*weight,room)
	if not predict: push_unit(second,force*(1-weight),room)
	return force.length()>0.01

func collide(units):
	for iteration in 10:
		var moved=false
		for index in units.size():
			for other in range(index+1,units.size()):
				if separate(units[index],units[other],state.room): moved=true
		if not moved: break

func start_trial(route):
	var left=Vector2(470,450)
	var right=Vector2(1330,450)
	var points=[left,right]
	if trials.randi()%2: points.reverse()
	match route:
		'Vault': points.insert(1,Vector2(900,190 if trials.randi()%2 else 710))
		'Spire': points=[Vector2(225,110)]
		'Quarry': pass
		'Rift':
			var kind=['Charger','Blinker','Brute','Bell'][trials.randi()%4]
			add_enemy(kind,points[0],(220+state.room*55)*state.heroes.size(),27,75,false,true)
			bounty=state.enemies.back()
			points=[bounty.pos]
		_: points=[CENTER+Vector2(0,100 if trials.randi()%2 else -100)]
	for index in points.size(): points[index]=clear_ground(points[index],40,state.room)
	state.trial={route=route,points=points,progress=0,seals=[0,0],started=state.clock,expires=state.clock+(1200 if state.pace==RUSH else 2520)}
	banner(TRIALS[route].title+' · Gold chest challenge')

func assign_trial(living):
	assignments.clear()
	var task=state.trial
	var bots=living.filter(func(hero): return (hero.bot or hero.auto) and not hero.offline)
	var humans=living.filter(func(hero): return not hero.bot and not hero.auto)
	for index in task.points.size():
		if task.route=='Vault' and index>0: break
		var point=task.points[index]
		if task.route=='Quarry' and task.seals[index]>=300: continue
		var needed=mini(2,living.size()) if task.route=='Shrine' else 1
		if task.route=='Hollow': needed=living.size()
		for hero in humans:
			if hero.pos.distance_to(point)<TRIALS[task.route].radius: needed-=1
		while needed>0 and bots:
			var bot=nearest(point,bots)
			assignments[bot.id]=point
			bots.erase(bot)
			needed-=1

func trial_step(living):
	if state.clock*state.pace==600: start_trial(state.route)
	if state.pace==1 and state.clock==3900:
		if not trial_order: trial_order=TRIALS.keys()
		var options=trial_order.filter(func(route): return route!=state.route)
		if not options: options=TRIALS.keys().filter(func(route): return route!=state.route)
		var route=options[trials.randi()%options.size()]
		trial_order.erase(route)
		start_trial(route)
	var task=state.trial
	if not task: return
	var info=TRIALS[task.route]
	var point=task.points[0]
	match task.route:
		'Hollow':
			for foe in state.enemies:
				if foe.hp<=0 and foe.pos.distance_to(point)<=info.radius: task.progress+=1
		'Vault':
			if living.any(func(hero): return hero.pos.distance_to(point)<=info.radius):
				task.points.pop_front()
				task.progress+=1
				event(point,'Rune',info.radius,'shield')
		'Quarry':
			for index in 2:
				if task.seals[index]>=300: continue
				if living.any(func(hero): return hero.pos.distance_to(task.points[index])<=info.radius):
					task.seals[index]+=1
					task.progress+=1
		'Spire':
			task.points[0].x=225+(state.clock-task.started)*(1.125 if state.pace==RUSH else 0.53)
			if living.any(func(hero): return hero.pos.distance_to(task.points[0])<=info.radius): task.progress+=1
		'Rift':
			task.points[0]=bounty.pos
			if bounty.hp<=0: task.progress=1
		'Shrine':
			if living.filter(func(hero): return hero.pos.distance_to(point)<=info.radius).size()>=mini(2,living.size()): task.progress+=1
	if task.progress>=info.goal or state.clock>=task.expires:
		if task.progress>=info.goal:
			state.completed+=1
			if place_chest(true): banner('Challenge complete · Gold chest on map')
		else: banner(info.title+' expired')
		state.trial={}
		assignments.clear()
		bounty={}
	elif state.clock%6==0: assign_trial(living)

func stage_step(stage,living):
	if stage.effect=='lantern' and state.clock%60==0:
		for hero in living:
			if site_index(state.room,hero.pos)>=0: heal(hero,4)
	if state.finale or state.clock%420!=210: return
	var cycle=floori(state.clock/420.0)
	var point=living[cycle%living.size()].pos
	match stage.effect:
		'quake':
			for step in 3:
				var ring=hazard(point,120+step*110,58+step*23,15)
				if step: ring.inner=ring.r-72
		'prism':
			for step in 4:
				var axis=Vector2.from_angle(cycle*0.4+step*PI/4)
				var ray=hazard(point-axis*600,22,55+step*14,16)
				ray.end=point+axis*600
		'furnace':
			for row in 6:
				if row==cycle%6: continue
				var vent=hazard(Vector2(0,75+150*row),54,55+12*(row if cycle%2==0 else 5-row),18)
				vent.end=vent.pos+Vector2(1800,0)

func battle():
	hit_positions.clear()
	var living=alive()
	var stage=STAGES[state.room-1]
	var danger=ROUTES[state.route].get('hazard','')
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
	if state.clock%6==1: reserve_loot(living)
	for unit in units: unit.before=unit.hp
	stage_step(stage,living)
	for wall in state.walls:
		if wall.has('grove') and wall.time%60==1:
			for member in living:
				if member.pos.distance_to(wall.pos)<=wall.r: heal(member,3)
	for index in state.heroes.size(): act(index)
	for enemy in state.enemies:
		if enemy.hp>0: enemy_step(enemy,living)
	collide(units.filter(func(unit): return unit.hp>0 and not unit.get('dash',0)))
	shots()
	collect(living)
	var poisoned=state.enemies.filter(func(foe): return foe.hp<=0 and foe.has('venom'))
	for foe in poisoned:
		var owner=state.heroes[foe.venom]
		burst(owner,foe.pos,'Venom',145,45*owner.gear['Venom Crown'])
	if 'Wildfire' in state.team:
		var fallen=state.enemies.filter(func(foe): return foe.hp<=0 and not foe.burn.is_empty())
		for foe in fallen:
			var source=foe.burn.keys()[0]
			burst(state.heroes[source],foe.pos,'Wildfire',115,30)
			for other in state.enemies:
				if other.hp>0 and other.pos.distance_to(foe.pos)<=115 and not obstructed(foe.pos,other.pos,state.room): other.burn[source]=150
	trial_step(living)
	var defeated={}
	for enemy in state.enemies:
		if enemy.hp<=0: defeated[enemy.id]=true
	if defeated:
		state.zones=state.zones.filter(func(zone): return not defeated.has(zone.attacker))
		for hero_id in delayed_hits.keys():
			if defeated.has(delayed_hits[hero_id].attacker): delayed_hits.erase(hero_id)
	for zone in state.zones.duplicate():
		zone.time-=1
		if zone.time>0: continue
		state.zones.erase(zone)
		if zone.has('warning'): continue
		event(zone.pos,'',zone.r,'danger')
		for hero in living:
			if not exposed(zone,hero.pos): continue
			var point=hit_position(hero)
			if point!=hero.pos and not exposed(zone,point): continue
			if obstructed(zone_center(zone,hero.pos),hero.pos,state.room): continue
			if zone.has('origin') and obstructed(zone.origin,hero.pos,state.room): continue
			queue_hit(hero,zone.attacker,zone.damage)
	for hero in living:
		var impact=delayed_hits.get(hero.id)
		if not impact or state.tick<impact.due: continue
		delayed_hits.erase(hero.id)
		var damage=maxi(1,roundi(impact.damage*(0.75 if hero.role=='Warden' else 1.0))-2*hero.gear.get('Moonplate',0))
		hero.hp=max(0,hero.hp-damage)
		if hero.hp==0 and hero.gear.get('Phoenix Egg',0)>0:
			hero.gear['Phoenix Egg']-=1
			if hero.gear['Phoenix Egg']==0: hero.gear.erase('Phoenix Egg')
			hero.hp=ceili(hero.max*0.5)
			hero.immune=120
			event(hero.pos,'Reborn',80,'heal')
			continue
		hero.immune=max(hero.immune,32)
		hero.hurt=24
	for unit in units:
		var amount=unit.before-unit.hp
		unit.erase('before')
		if amount<0: event(unit.pos,'+'+str(ceili(-amount)),0,'heal' if unit.has('role') else 'danger')
		if amount>0:
			if unit.has('role'): event(unit.pos,'-'+str(amount),0,'danger')
			else: event(unit.pos,str(ceili(amount)))
		if unit.hp<=0 and not unit.has('role'):
			if unit.type=='Brood' and state.enemies.size()<20+state.room:
				for side in [-1,1]: add_enemy('Skitter',bound(unit.pos+Vector2(25*side,0),11),18+state.room*3,11,32)
			state.kills+=1
			state.next_chest=maxi(state.last_chest+roundi(360.0/state.pace),state.next_chest-roundi(30.0/state.pace))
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
	var elapsed=state.clock*state.pace
	if not state.finale:
		if elapsed>=ASSAULT:
			state.finale=true
			spawn(true)
			banner(stage.name if stage.has('boss') else 'Final wave')
		elif not state.enemies or (state.clock>=state.next_pack and state.enemies.size()<8+state.room): spawn()
		if elapsed%1800==0:
			for hero in alive(): heal(hero,22 if state.route=='Hollow' else 12)
			if elapsed==3600 and state.route in ['Quarry','Spire','Rift']:
				if state.route=='Quarry':
					for hero in state.heroes:
						hero.max+=8
						heal(hero,8)
				else: state.relics+=2 if state.route=='Spire' else 3
				banner(ROUTES[state.route].prize)
	elif not state.enemies or (stage.has('boss') and not state.enemies.any(func(enemy): return enemy.boss)):
		if delayed_hits: return
		state.times.append(ceili(state.clock/60.0))
		state.won=state.room==STAGES.size()
		state.phase='victory'
		state.deadline=state.tick+VICTORY_TICKS
	elif stage.has('boss') and (state.clock-roundi(float(ASSAULT)/state.pace))%(600-30*(state.room-3))==0 and state.enemies.size()<5+state.room: spawn()

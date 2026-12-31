extends Node2D

const Run=preload('res://run.gd')
const GOLD=Color('#ffdf83')
const MINT=Color('#78f5ca')
const ICE=Color('#7cdafa')
const RED=Color('#ff506b')
const INK=Color('#101328')
const PAPER=Color('#fff0d3')
const VIOLET=Color('#cf9cff')
const TIERS=[PAPER,MINT,GOLD]
var gear_page=false
var giving=false
var gift_item=''
const SHADE=Color('#252443')
const SKILL=Vector2(886,212)
const DODGE=Vector2(886,324)
const FIRE=Vector2(886,436)
const ACTIONS={DODGE:'dodge',SKILL:'skill',FIRE:'fire'}
const ACTION_RADIUS=40
const MOVE_DEADZONE=6
var stick={}
const TINT={'Warden':ICE,'Ranger':MINT,'Druid':Color('#a7ed72'),'Mage':GOLD}
var state={}
var player={}
var status=''
var watching=false
var follow=0
var paused=false
var confirming=false
var auto=false
var touch=DisplayServer.is_touchscreen_available()
var keys=preload('res://key_labels.gd').new()
var camera=Vector2.ZERO
var preview=null
var ack=0
var positions={}
var ghosts=[]
var predicted={}
var show_net=false
var net_text=''
var buttons=[]
var textures={}
var font=ThemeDB.fallback_font
var now=0.0
var celebration_start=-1.0

func build_art():
	for key in Run.SPRITES:
		var sprite=Run.SPRITES[key]
		var image=Image.create(20,20,false,Image.FORMAT_RGBA8)
		for row in sprite.rows.size():
			for col in sprite.rows[row].length():
				var pixel=sprite.rows[row][col]
				if pixel!='.': image.set_pixel(col+1,row+1,Color(sprite.colors[int(pixel)]))
		textures[key]=ImageTexture.create_from_image(image)

func box(left,top,width,height,color):
	draw_rect(Rect2(left,top,width,height),color)

func text(value,point,size=16,color=PAPER,width=920):
	var label=str(value)
	var length=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	if length>width: size=maxi(9,int(size*width/length))
	var start=point+Vector2(-width/2.0,size*0.36)
	draw_string(font,start+Vector2(0,1),label,HORIZONTAL_ALIGNMENT_CENTER,width,size,INK)
	draw_string(font,start,label,HORIZONTAL_ALIGNMENT_CENTER,width,size,color)

func button(action,label,rect,selected=false):
	buttons.append({action=action,rect=rect})
	var hover=rect.has_point(get_local_mouse_position())
	draw_rect(rect,Color('#3e3855') if hover or selected else SHADE)
	draw_rect(rect,GOLD if selected or hover else Color('#686293'),false,3 if selected else 1)
	if label: text(label,rect.get_center(),17,GOLD if selected else PAPER,rect.size.x-12)

func background():
	for step in 54: box(0,step*10,960,11,Color('#171838').lerp(Color('#7cb5c8'),step/54.0))
	for star in 96: box(star*137%960,star*317%300,2,2,Color(PAPER,0.55))
	draw_circle(Vector2(754,151),81,Color(GOLD,0.14))
	draw_circle(Vector2(754,151),56,PAPER)
	for layer in 3:
		for col in 160:
			var top=260+layer*75+int(46*sin(col*0.09+layer*3)+18*sin(col*0.31))
			box(col*6,top,6,540-top,[Color('#50577d'),Color('#34335a'),INK][layer])
	for step in 42: box(fmod(step*53+now*10,960),540-fmod(step*128+now*21,540),3,3,GOLD)

func leader():
	for hero in state.heroes:
		if not hero.bot and not hero.offline: return hero.id==player.id
	return false

func lobby():
	text('T H E    A S H E N    P A S S',Vector2(480,39),15,GOLD)
	text('EMBERFALL',Vector2(480,91),69,PAPER)
	var index=0
	for role in Run.ROLES:
		var left=96+index*194
		button(role,'',Rect2(left,153,184,161),player.role==role)
		draw_texture_rect(textures[role],Rect2(left+52,163+sin(now*3+index)*3,80,80),false)
		text(role,Vector2(left+92,259),23,TINT[role])
		var kit=Run.ROLES[role]
		text('%d HP   ·   %d DMG'%[kit.hp,kit.hit],Vector2(left+92,282),14)
		text(kit.passive,Vector2(left+92,301),13,TINT[role],176)
		index+=1
	text(Run.ROLES[player.role].description,Vector2(480,334),16,PAPER)
	var rush=state.pace==Run.RUSH
	var mode='Rush · 24s · 5× loot' if rush else 'Classic · 120s'
	if leader() and not player.ready: button('mode',mode+'  ↔',Rect2(90,357,215,36),rush)
	else: text(mode,Vector2(198,375),17,GOLD)
	if leader():
		button('minus','−',Rect2(373,357,42,36))
		button('plus','+',Rect2(545,357,42,36))
	text('%d AI allies'%state.bots,Vector2(480,375),17)
	if not status and OS.has_feature('web'):
		button('invite' if online() else 'host','Invite' if online() else 'Host co-op',Rect2(655,357,215,36))
	var roster=[]
	for hero in state.heroes: roster.append(('You' if hero.id==player.id else 'P'+str(hero.id))+' · '+hero.role+(' ready' if hero.ready else (' offline' if hero.offline else '')))
	text('    /    '.join(roster) if online() else '9 stages    ·    3 bosses    ·    '+('24s assaults, 5× chest spawns' if rush else '2–3 min per stage'),Vector2(480,415),15,MINT)
	button('ready',('Cancel ready' if player.ready else 'Ready') if online() else 'Begin run',Rect2(368,439,224,46),true)
	if online(): text('Room: '+get('room')+'  ·  Public lobby',Vector2(480,131),14,ICE)
	text('Invite before pressing Ready   ·   '+controls() if online() else controls(),Vector2(480,511),14)

func online(): return not get('room').is_empty()

func controls():
	var labels=keys.current()
	return 'Drag anywhere to move   ·   Hold Fire   ·   Drag Skill to aim' if touch else '%s move   ·   Hold %s or click to attack   ·   %s skill   ·   Space dodge   ·   Esc menu'%[labels.left(4),labels[4],labels[5]]

func node_point(col,row):
	var count=state.map[col].size()
	return Vector2(120+90*col,219+(row-(count-1)*0.5)*minf(56,140.0/(count-1)))

func route_map():
	var available=state.options
	text('STAGE %d / 9    ·    %ds'%[state.room+1,ceili((state.deadline-state.tick)/60.0)],Vector2(480,36),16,GOLD)
	text(Run.STAGES[state.room].name,Vector2(480,78),38)
	box(75,107,810,201,INK)
	box(82+90*state.room,110,76,195,SHADE)
	for col in state.exits.size():
		for source in state.exits[col].size():
			for row in state.exits[col][source]:
				var color=Color('#464464')
				if col<state.room and source==state.path[col]:
					if col+1==state.room: color=GOLD
					elif state.path[col+1]==row: color=MINT
				if col==state.room and player.vote==source: color=ICE
				draw_line(node_point(col,source),node_point(col+1,row),color,3 if color in [GOLD,MINT,ICE] else 1.5)
	for col in state.map.size():
		text(('BOSS ' if col%3==2 else '')+str(col+1),Vector2(120+90*col,121),12,GOLD)
		for row in state.map[col].size():
			var point=node_point(col,row)
			var current=col==state.room and row in available
			var color=GOLD if current else (MINT if col<state.room and row==state.path[col] else Color('#9b99b7'))
			if current:
				buttons.append({action='lane'+str(row),rect=Rect2(point-Vector2(24,17),Vector2(48,34))})
				if player.vote==row: color=ICE
			draw_circle(point,15,INK if current else SHADE)
			draw_circle(point,15,color,false,2)
			text('+' if state.map[col][row]=='Shrine' else state.map[col][row].left(1),point,15,color)
	var duration='0:24' if state.pace==Run.RUSH else '2:00'
	text('H Hollow    V Vault    Q Quarry    S Spire    + Shrine    R Rift     ·     Survive '+duration+', then clear the finale',Vector2(480,321),15)
	var width=minf(276,912.0/available.size())
	for index in available.size():
		var row=available[index]
		var route=state.map[state.room][row]
		var center=480+(index-(available.size()-1)*0.5)*width
		var votes=state.heroes.filter(func(member): return member.vote==row and not member.bot and not member.offline).size()
		button('lane'+str(row),'',Rect2(center-width/2+4,348,width-8,116),player.vote==row)
		var label='DEFAULT' if row==state.default_route else 'PATH '+str(row+1)
		text(label+' · '+str(votes)+' votes',Vector2(center,366),13,GOLD)
		text(route+' · '+Run.TRIALS[route].title,Vector2(center,392),19,PAPER,width-24)
		text(Run.ROUTES[route].threat,Vector2(center,419),15,PAPER,width-24)
		var prize=Run.ROUTES[route].prize
		if state.pace==Run.RUSH: prize=prize.replace('1:00','0:12').replace('30s','6s')
		text(prize,Vector2(center,444),15,MINT,width-24)
	text('Only path · Continuing automatically' if available.size()==1 else 'Vote with a gold node or a card. Ties follow party order.',Vector2(480,496),16)

func gift_menu():
	button('gift_back','Back',Rect2(44,55,122,42))
	if not gift_item:
		text('Give one item',Vector2(480,111),31)
		text('Choose one copy of a gear item. You keep the rest of the stack.',Vector2(480,150),16,MINT)
		var slot=0
		for item in player.gear:
			var rect=Rect2(58+284*(slot%3),180+54*floori(slot/3.0),276,46)
			button('gift_item:'+item,'',rect)
			text('%s  ×%d'%[item,player.gear[item]],rect.get_center(),17,TIERS[Run.TREASURE[item].tier])
			slot+=1
		return
	text('Give 1 × '+gift_item,Vector2(480,131),30,GOLD)
	text(Run.TREASURE[gift_item].hint,Vector2(480,177),17)
	text('Tap a teammate to send now. This cannot be undone.',Vector2(480,228),16,MINT)
	var slot=0
	for member in state.heroes:
		if member.id==player.id: continue
		var center=480+(slot-(state.heroes.size()-2)*0.5)*280
		var rect=Rect2(center-132,266,264,145)
		if not member.offline: button('gift_to:'+str(member.id),'',rect)
		else: draw_rect(rect,SHADE)
		draw_texture_rect(textures[member.role],Rect2(center-33,276,66,66),false)
		text(('AI ' if member.bot else 'P')+str(member.id)+' · '+member.role,Vector2(center,361),18,TINT[member.role])
		text('Offline' if member.offline else 'Owned: '+str(member.gear.get(gift_item,0)),Vector2(center,389),15)
		slot+=1

func reward_menu():
	var phase=state.phase
	text('STAGE %d CLEARED    ·    %ds'%[state.room,ceili((state.deadline-state.tick)/60.0)],Vector2(480,66),16,GOLD)
	if phase=='reward' and state.heroes.size()>1:
		if player.has('gift'):
			giving=false
			text('Sent '+player.gift.item+' to P'+str(player.gift.recipient),Vector2(480,163),17,MINT)
		elif giving:
			gift_menu()
			return
		elif player.gear: button('gift_open','Give item',Rect2(384,143,192,42))
		var received=[]
		for member in state.heroes:
			if member.has('gift') and member.gift.recipient==player.id: received.append(member.gift.item+' from P'+str(member.id))
		if received: text('Received: '+', '.join(received),Vector2(480,507),16,GOLD,850)
	text('Choose an upgrade' if phase=='reward' else 'Party blessing',Vector2(480,113),40)
	if not player.offer: text('Waiting for your party…',Vector2(480,280),22)
	for index in player.offer.size():
		var item=player.offer[index]
		var left=480-player.offer.size()*144+index*288+6
		button('pick'+str(index),'',Rect2(left,197,276,184),index==0)
		var category='Shared reaction' if item in Run.REACTIONS else (player.role if item in Run.ROLES[player.role].talents else ('Party' if phase!='reward' else 'General'))
		text(category,Vector2(left+138,220),15,MINT)
		text(item,Vector2(left+138,252),23,GOLD)
		draw_multiline_string(font,Vector2(left+14,287),Run.GIFTS[item],HORIZONTAL_ALIGNMENT_CENTER,248,15,-1,PAPER)
		if index==0: text('DEFAULT',Vector2(left+138,364),12,GOLD)
	text('Next: '+Run.STAGES[state.room].name,Vector2(480,425),20,MINT)
	text(Run.STAGES[state.room].hint,Vector2(480,462),17)

func overlay():
	if online(): button('net','Network',Rect2(16,14,112,38),show_net)
	text('Quit run?' if confirming else ('Run menu' if online() else 'Paused'),Vector2(480,54),35)
	text(('Your party keeps playing. AI will take over your hero.' if online() else 'Run progress will be lost.') if confirming else controls(),Vector2(480,99),16)
	button('menu','Resume',Rect2(150,132,210,48),true)
	button('exit' if confirming else 'quit','Confirm quit' if confirming else 'Quit run',Rect2(600,132,210,48))
	if confirming: return
	button('gear','Upgrades' if gear_page else 'Inventory',Rect2(375,132,210,48))
	text('%d personal pickups   ·   +%d%% party damage   ·   %d challenges'%[player.pickups,state.relics*3,state.completed],Vector2(480,207),15,MINT)
	if gear_page:
		if not player.gear: text('Open a chest and step on the drop to equip gear.',Vector2(480,292),17)
		var slot=0
		for item in player.gear:
			var info=Run.TREASURE[item]
			var anchor=Vector2(246+468*(slot%2),238+35*floori(slot/2.0))
			box(anchor.x-228,anchor.y-16,456,34,SHADE)
			text('%s  ×%d   ·   %s'%[item,player.gear[item],Run.RARITIES[info.tier]],anchor-Vector2(0,8),15,TIERS[info.tier])
			text(info.hint,anchor+Vector2(0,8),13,PAPER,440)
			slot+=1
		return
	var items=state.team+player.items
	for index in items.size(): text(items[index]+'  ·  '+Run.GIFTS[items[index]],Vector2(480,246+index*25),15,PAPER,870)

func victory():
	if celebration_start<0:
		celebration_start=now-(Run.VICTORY_TICKS-state.deadline+state.tick)/60.0
	var progress=clampf((now-celebration_start)*60.0/Run.VICTORY_TICKS,0,1)
	var reveal=1.0-pow(1.0-minf(1,progress*4),3)
	box(0,0,960,540,Color(INK,0.64))
	for step in 54:
		var flight=progress*(1.0+0.08*(step%5))
		var spark=Vector2(480,340)+Vector2((step*137%880-440)*flight,flight*(430*flight-440-step%9*35))
		diamond(spark,4+(step%3),Color([GOLD,MINT,ICE,PAPER][step%4],1.0-progress))
	var span=220*reveal
	draw_line(Vector2(480-span,229),Vector2(480+span,229),GOLD,2)
	text(Run.STAGES[state.room-1].name,Vector2(480,119),21,MINT)
	text('VICTORY' if state.won else 'STAGE CLEAR',Vector2(480,178-28*(1-reveal)),roundi(30+28*reveal),GOLD)
	for index in state.heroes.size():
		var hero=state.heroes[index]
		var base=Vector2(480+(index-(state.heroes.size()-1)*0.5)*108,339)
		var jump=sin(PI*clampf((progress-0.1-index*0.07)*2.2,0,1))
		draw_line(base+Vector2(-30,44),base+Vector2(30,44),TINT[hero.role],4)
		draw_texture_rect(textures[hero.role],Rect2(base-Vector2(45,45+48*jump),Vector2(90,90)),false)
	text('Stage %d of 9   ·   %ds'%[state.room,state.times.back()],Vector2(480,439),18,PAPER)

func results():
	text('The pass is clear' if state.won else 'The party fell',Vector2(480,110),46)
	text('STAGE %d   ·   %d SLAIN   ·   %d CHESTS'%[state.room,state.kills,state.opened],Vector2(480,163),17,GOLD)
	for index in state.heroes.size():
		var hero=state.heroes[index]
		text('%s · %s    %d damage    %d bursts    %d assists    %d pickups'%[('You' if hero.id==player.id else ('AI' if hero.bot else 'Ally')),hero.role,hero.damage,hero.procs,hero.assists,hero.pickups],Vector2(480,221+index*36),18)
	text('%d challenges   ·   %d shared combos'%[state.completed,state.links],Vector2(480,389),18,MINT)
	if leader(): button('reset','New run',Rect2(370,428,220,50),true)
	else: text('Waiting for host…',Vector2(480,450))

func diamond(point,radius,color):
	draw_colored_polygon(PackedVector2Array([point+Vector2.UP*radius,point+Vector2.RIGHT*radius,point+Vector2.DOWN*radius,point+Vector2.LEFT*radius]),color)

func actor(unit):
	var hero=unit.has('role')
	var kind=unit.role if hero else unit.type
	var point=positions.get(unit.id,unit.pos)-camera
	if not Rect2(-110,-110,1180,780).has_point(point): return
	if unit.hp<=0:
		text('+',point,30,ICE)
		return
	var scale_factor=2.5 if hero else unit.r/7.5
	var mine=hero and unit.id==player.id
	var phase=now*17+unit.id
	var stride=sin(phase) if unit.walk else 0.0
	var flying=kind in Run.FLIERS
	var lift=10+sin(phase*0.4)*5 if flying else abs(stride)*3+sin(phase*0.25)
	if flying: draw_circle(point+Vector2(0,8),unit.r*0.7,Color(INK,0.5))
	var action=sin(PI*unit.pose/21.0) if hero else min(1,unit.windup/25.0)
	var facing=1 if cos(unit.dir)>=0 else -1
	if mine: draw_arc(point+Vector2(0,12),18,0,TAU,28,GOLD,2)
	if hero and unit.immune and not unit.hurt: draw_circle(point,26,Color(ICE,0.24),true)
	if hero and unit.get('fire_until',0)>state.tick:
		for step in 3:
			var angle=now*4+step*TAU/3
			draw_arc(point,26,angle,angle+1.2,10,GOLD,3)
			diamond(point+Vector2.from_angle(angle)*26,4,GOLD)
	if not hero:
		if kind=='Bastion' and not unit.windup: draw_arc(point,unit.r+6,unit.dir-1.1,unit.dir+1.1,16,RED,5)
		if kind=='Mender': text('+',point+Vector2(0,21),19,RED)
		if kind=='Bomber': draw_circle(point-Vector2(0,20),3+sin(now*18),RED)
		if unit.has('destination'): draw_line(point,unit.destination-camera,Color(RED,0.6),2)
		if unit.burn: draw_circle(point,unit.r+5,GOLD,false,2)
		if unit.root or unit.slow: draw_circle(point,unit.r+2,MINT if unit.root else ICE,false,3)
		if unit.mark_until>state.tick: diamond(point+Vector2(-23,-18),6,ICE)
		if unit.has('venom'): diamond(point+Vector2(19,13),5,MINT)
		if unit.get('trail_until',0)>state.tick: draw_arc(point,unit.r+9,0,TAU,4,GOLD,2)
		if unit.bloom_until>state.tick: text('+',point+Vector2(23,-18),18,MINT)
	if kind=='Warden' and unit.slam:
		var center=unit.slam_origin-camera
		var reach=185 if 'Titan' in unit.items else 145
		var progress=1.0-unit.slam/20.0
		var radius=reach*(1.0-pow(1.0-progress,3))
		draw_circle(center,reach,Color(GOLD,0.18*(1.0-progress)))
		draw_circle(center,maxf(5,radius),Color(GOLD,1.0-progress),false,5)
		for step in 12:
			var axis=Vector2.from_angle(step*TAU/12)
			draw_line(center+axis*radius*0.62,center+axis*radius,Color(ICE,1.0-progress),3)
	elif kind=='Warden' and mine and not unit.swing and unit.attacks%3==2:
		draw_circle(point,185 if 'Titan' in unit.items else 145,Color(ICE,0.45),false,2)
	elif kind=='Warden' and (unit.swing or mine):
		var reach=140 if 'Titan' in unit.items else 100
		var axis=unit.swing_dir if unit.swing else unit.dir
		var half=Run.ROLES.Warden.halfArc
		draw_arc(point,reach,axis-half,axis+half,32,GOLD if unit.swing else Color(ICE,0.36),3 if unit.swing else 1)
		if unit.swing:
			var tip=point+Vector2.from_angle(axis+half*(1-2.0*unit.swing/Run.SWING_TICKS))*(reach-10)
			draw_line(point,tip,ICE,5)
			draw_circle(tip,11,GOLD)
	if hero and unit.dash:
		for step in range(1,5): draw_circle(point-unit.travel*step*11,18-step*3,Color(MINT,0.23))
	var pose_scale=Vector2(facing*scale_factor,scale_factor)
	var tilt=action*0.16*facing
	if kind=='Charger':
		var forward=Vector2.from_angle(unit.dir)
		if unit.has('charging'):
			for side in [-1,0,1]:
				var edge=point+forward.orthogonal()*side*unit.r*0.7
				draw_line(edge,edge-forward*(58-abs(side)*16+sin(now*47)*6),Color(RED,0.55),5)
			draw_circle(point,unit.r,Color(RED,0.42))
			draw_arc(point,unit.r,unit.dir-1.6,unit.dir+1.6,18,RED,4)
			pose_scale*=Vector2(1.22,0.82)
			tilt=0.35*facing+forward.y*0.4*facing
			stride=sin(now*48)
		elif unit.windup:
			var tension=1.0-unit.windup/46.0
			point-=forward*tension*(6+sin(now*54)*2)
			pose_scale*=Vector2(1+tension*0.16,1-tension*0.24)
	draw_set_transform(point-Vector2(0,lift),tilt,pose_scale)
	var texture=textures[kind]
	var tint=Color(1,1,1,0.55) if unit.get('flash',false) or unit.get('hurt',0)>16 else Color.WHITE
	if flying:
		for side in [-1,1]: draw_line(Vector2(4*side,0),Vector2(11*side,sin(phase)*4),RED,2)
		draw_texture(texture,Vector2(-10,-10),tint)
	else:
		for side in 2:
			var rise=round(max(0,stride*(1 if side else -1))*2)
			draw_texture_rect_region(texture,Rect2(side*10-10,5-rise,10,5),Rect2(side*10,15,10,5),tint)
		var split=14 if hero and kind!='Warden' else 20
		draw_texture_rect_region(texture,Rect2(-10,-10,split,15),Rect2(0,0,split,15),tint)
		if split==14: draw_texture_rect_region(texture,Rect2(4+action,-10-action*2,6,15),Rect2(14,0,6,15),tint)
	draw_set_transform(Vector2.ZERO)
	var bar=point-Vector2(0,scale_factor*10+5)
	draw_line(bar-Vector2(18,0),bar+Vector2(18,0),INK,6)
	draw_line(bar-Vector2(18,0),bar+Vector2(36.0*unit.hp/unit.max-18,0),MINT if hero else RED,4)
	if hero: text(('VIEW' if watching else 'YOU') if mine else ('AI' if unit.bot or unit.auto else 'P'+str(unit.id)),bar-Vector2(0,10),11,GOLD if mine else MINT)
	elif unit.elite: text('ELITE',bar-Vector2(0,10),12,RED)
	elif unit.windup and kind in Run.MONSTERS: text(kind,bar-Vector2(0,10),12,RED)

func chests():
	for chest in state.chests:
		var point=chest.pos-camera
		var age=state.tick-chest.opened
		var glow=GOLD if chest.has('gold') else VIOLET
		if not chest.opened:
			draw_circle(point,32+sin(now*5)*3,Color(glow,0.18))
			if chest.has('gold'): text('GOLD',point-Vector2(0,30),14,GOLD)
			elif state.tick-chest.born<75: text('NEW',point-Vector2(0,30),14,VIOLET)
			else: diamond(point-Vector2(0,30+sin(now*4)*3),6,VIOLET)
		box(point.x-17,point.y-11,34,24,INK)
		box(point.x-15,point.y-8,30,18,SHADE if chest.opened else glow)
		box(point.x-15,point.y-3,30,4,GOLD)
		box(point.x-3,point.y-5,6,9,GOLD)
		if chest.opened:
			var progress=min(1,age/18.0)
			var drop=point.lerp(chest.drop-camera,progress)-Vector2(0,sin(progress*PI)*35)
			var info=Run.TREASURE[chest.item]
			var color=TIERS[info.tier]
			draw_circle(drop,21,Color(color,0.23))
			draw_circle(drop,21,color,false,2)
			var icon=drop-Vector2(0,4+sin(now*5)*3)
			diamond(icon,17,INK)
			text(info.icon,icon,13,color)
			text(chest.item,drop-Vector2(0,36),15,color)
			if player.pos.distance_to(chest.drop)<125:
				text(info.hint,drop-Vector2(0,56),13,PAPER,308)

func ruin(point):
	if not Rect2(-90,-90,1140,720).has_point(point): return
	var radius=Run.RUIN_RADIUS
	draw_circle(point+Vector2(5,7),radius+3,Color(INK,0.48))
	draw_circle(point,radius,INK)
	draw_circle(point,radius-3,Color('#354661'))
	var top=point-Vector2(0,10)
	draw_circle(top,radius-7,Color('#94abc0'))
	draw_circle(top+Vector2(0,3),radius-9,Color('#586e86'))
	for step in 8:
		var ray=Vector2.from_angle(step*PI/4+0.2)
		draw_line(top+ray*32,top+ray*(radius-7),Color('#293850'),3)
	draw_circle(top,34,Color('#293850'))
	draw_circle(top,30,Color('#42536e'))
	draw_arc(top,19,0,TAU,4,Color('#819cb2'),3)
	diamond(top,6,ICE)

func trial_markers(offset,radar=false):
	var task=state.get('trial',{})
	if not task: return
	var info=Run.TRIALS[task.route]
	for index in task.points.size():
		if task.route=='Vault' and index>0: break
		var center=offset+task.points[index]*(0.06 if radar else 1.0)
		var fraction=task.progress/float(info.goal)
		if task.route=='Quarry': fraction=task.seals[index]/300.0
		var color=MINT if fraction>=1 else GOLD
		if radar:
			draw_arc(center,5,0,TAU,4,color,2)
			continue
		var radius=info.radius
		draw_circle(center,radius,Color(color,0.08))
		draw_circle(center,radius,Color(color,0.65),false,2)
		if fraction>0: draw_arc(center,radius,-PI/2,TAU*fraction-PI/2,64,color,5)
		if task.route=='Rift':
			draw_polyline(PackedVector2Array([center+Vector2(-11,-59),center+Vector2(-8,-48),center+Vector2(8,-48),center+Vector2(11,-59),center+Vector2(5,-54),center+Vector2(0,-63),center+Vector2(-5,-54),center+Vector2(-11,-59)]),GOLD,3)
		else:
			draw_arc(center,22,now,now+TAU,4,color,2)
			diamond(center,9+sin(now*4)*2,color)

func landmarks(stage,offset,radar=false):
	if not stage.has('sites'): return
	var color={'lantern':MINT,'well':VIOLET,'marsh':ICE,'gate':ICE}[stage.effect]
	for site in stage.sites:
		var center=offset+site*(0.06 if radar else 1.0)
		if radar:
			draw_circle(center,stage.radius*0.06,Color(color,0.45),false,1.5)
			continue
		draw_circle(center,stage.radius,Color(color,0.13))
		draw_circle(center,stage.radius,Color(color,0.65),false,2)
		match stage.effect:
			'lantern':
				draw_circle(center,25+sin(now*4)*4,Color(MINT,0.24))
				diamond(center,18,INK)
				text('+',center,21,MINT)
			'marsh':
				for step in 8:
					var ripple=center+Vector2.from_angle(step*2.4)*(20+step*8)
					draw_arc(ripple,11+sin(now*2+step)*5,0,PI,10,Color(ICE,0.52),2)
			'well':
				draw_circle(center,23,VIOLET)
				draw_circle(center-Vector2(9,6),20,Color(stage.floor))
				for step in 6: diamond(center+Vector2.from_angle(now+step*PI/3)*50,4,VIOLET)
			'gate':
				for step in 3: draw_arc(center,26+step*11,now*2+step,now*2+step+5,32,ICE,3)
				text('DODGE',center,13,ICE)

func elevation(offset,radar=false):
	var layout=Run.Terrain.LAYOUTS[state.room]
	var zoom=0.06 if radar else 1.0
	var raised=layout.raised
	var left=0
	for index in layout.cliffs.size()+1:
		var right=layout.cliffs[index][0] if index<layout.cliffs.size() else 1800
		if raised: draw_rect(Rect2(offset+Vector2(left,0)*zoom,Vector2(right-left,900)*zoom),Color(ICE,0.23 if radar else 0.13))
		left=right
		raised=not raised
	raised=layout.raised
	for cliff in layout.cliffs:
		var base=offset+Vector2(cliff[0],0)*zoom
		var uphill=Vector2.LEFT if raised else Vector2.RIGHT
		var top=0.0
		for index in range(1,cliff.size()+1):
			var bottom=cliff[index]-Run.Terrain.RAMP if index<cliff.size() else 900.0
			var start=base+Vector2.DOWN*top*zoom
			var finish=base+Vector2.DOWN*bottom*zoom
			if radar: draw_line(start,finish,PAPER,1.5)
			else:
				draw_line(start-uphill*7,finish-uphill*7,Color(INK,0.7),29)
				draw_line(start,finish,Color('#43526b'),16)
				for seam in range(int(top)+9,int(bottom),27):
					var point=base+Vector2.DOWN*seam
					draw_line(point+uphill*6,point-uphill*8+Vector2.DOWN*5,INK,3)
				draw_line(start+uphill*7,finish+uphill*7,Color('#afc8d9'),4)
			if index==cliff.size(): break
			top=cliff[index]+Run.Terrain.RAMP
			var ramp=base+Vector2.DOWN*cliff[index]*zoom
			if radar:
				draw_line(ramp-uphill*3,ramp+uphill*3,MINT,2)
				continue
			draw_rect(Rect2(ramp-Vector2(42,76),Vector2(84,152)),Color('#354861'))
			for step in range(-3,4):
				var tread=ramp+uphill*step*12
				draw_line(tread-Vector2(0,74),tread+Vector2(0,74),Color(ICE,0.24+step*0.045),9)
			for side in [-1,1]:
				var rail=ramp+Vector2(0,74*side)
				draw_line(rail-uphill*43,rail+uphill*43,MINT,3)
				for step in [-1,0,1]:
					var tip=ramp+uphill*(step*17+5)
					draw_line(tip,tip-uphill*10+Vector2(0,12*side),MINT,3)
		raised=not raised
	for index in 4:
		var cut=layout.cuts[index]*zoom
		if cut==0: continue
		var corner=offset+Vector2(1800*(index%2),900 if index>=2 else 0)*zoom
		var across=corner+Vector2.RIGHT*(cut if index%2==0 else -cut)
		var down=corner+Vector2.DOWN*(cut if index<2 else -cut)
		draw_colored_polygon(PackedVector2Array([corner,across,down]),Color('#090e20'))
		draw_line(across,down,Color(ICE,0.7),1 if radar else 4)

func stage_floor(stage):
	draw_rect(Rect2(-camera,Run.CENTER*2),Color(stage.floor))
	draw_rect(Rect2(-camera,Run.CENTER*2),Color(ICE,0.6),false,4)
	var faint=Color(ICE,0.13)
	match stage.effect:
		'lantern','marsh':
			for step in 110:
				var point=Vector2(step*317%1800,step*139%900)-camera
				draw_line(point,point+Vector2(6,-9),Color(MINT,0.2),3)
				draw_line(point,point+Vector2(-3,-6),Color(MINT,0.2),2)
				if stage.effect=='lantern': draw_circle(point+Vector2(0,12*sin(now+step)),2,Color(GOLD,0.45))
		'well','prism':
			for step in 96:
				var point=Vector2(step*307%1800,step*157%900)-camera
				diamond(point,2+sin(now*2+step),Color(VIOLET,0.4))
			for radius in range(120,1000,120): draw_arc(Run.CENTER-camera,radius,0,TAU,6 if stage.effect=='prism' else 64,faint,2)
		'furnace':
			for row in 6:
				var origin=Vector2(0,row*150+75)-camera
				for side in [-50,50]: draw_line(origin+Vector2(0,side),origin+Vector2(1800,side),Color(INK,0.5),6)
				for col in 30: draw_line(origin+Vector2(60*col,-18),origin+Vector2(60*col+20,18),Color(GOLD,0.14),6)
		'quake','guard':
			for radius in range(100,1000,100): draw_arc(Run.CENTER-camera,radius,0,TAU,48 if stage.effect=='quake' else 8,faint,3)
			for step in 12: draw_line(Run.CENTER-camera,Run.CENTER-camera+Vector2.from_angle(step*PI/6)*1000,Color(INK,0.36),4)
		_:
			for col in range(0,1801,60): draw_line(Vector2(col,0)-camera,Vector2(col,900)-camera,Color(INK,0.42))
			for row in range(0,901,60): draw_line(Vector2(0,row)-camera,Vector2(1800,row)-camera,Color(INK,0.42))
			for col in [300,900,1500]:
				for row in [150,450,750]:
					var point=Vector2(col,row)-camera
					for radius in [90,98,126]: draw_circle(point,radius,faint,false,2)
					for step in 4: draw_arc(point,90,step*PI/8,step*PI/8+TAU,4,faint,2)
	elevation(-camera)
	landmarks(stage,-camera)

func arena():
	var focus=player
	if not focus.hp:
		for member in state.heroes:
			if member.hp: focus=member;break
	camera=(positions.get(focus.id,focus.pos)-Vector2(480,280)).clamp(Vector2(-40,-80),Vector2(880,420)).round()
	stage_floor(Run.STAGES[state.room-1])
	for stone in Run.RUINS[state.room]: ruin(stone-camera)
	trial_markers(-camera)
	chests()
	for wall in state.walls:
		var point=wall.pos-camera
		if wall.has('grove'):
			draw_circle(point,wall.r,Color(MINT,0.12))
			draw_circle(point,wall.r,Color(MINT,0.7),false,2)
			for step in 7: text('+',point+Vector2.from_angle(step*TAU/7)*(wall.r*0.75+sin(step+now*4)*6),18,MINT)
			continue
		var axis=Vector2.from_angle(wall.dir+PI/2)
		var start=Run.stone_stop(wall.pos,wall.pos-axis*96,0,state.room)
		var end=Run.stone_stop(wall.pos,wall.pos+axis*96,0,state.room)
		draw_line(start-camera,end-camera,Color(GOLD,0.4),36)
		for step in range(0,int(start.distance_to(end)),10): draw_circle(start-camera+axis*step,10+sin(step+now*21)*4,GOLD)
	for shot in state.shots:
		var point=shot.pos-camera
		if shot.has('igniter'):
			draw_line(point-shot.velocity*3,point,Color(GOLD,0.45),10)
			draw_circle(point,9,Color(GOLD,0.6),false,2)
		if shot.has('charged'): draw_circle(point,13,Color(GOLD,0.48))
		if shot.has('tracking'):
			draw_circle(point,9,Color(MINT,0.4))
			draw_line(point-shot.velocity*3,point,Color(MINT,0.55),5)
		if shot.has('piercing'): draw_line(point-shot.velocity*4,point,Color(MINT,0.65),8)
		draw_line(point-shot.velocity*2,point,GOLD if shot.has('igniter') else TINT[shot.role],5)
		draw_circle(point,6 if shot.role=='Mage' or shot.has('igniter') else 3,PAPER)
	for ghost in ghosts:
		var axis=Vector2.from_angle(ghost.dir)
		var point=ghost.pos-camera
		var color=Color(TINT[ghost.role],0.6)
		if ghost.has('speed'):
			var tip=Run.stone_stop(ghost.pos,ghost.pos+axis*(5+ghost.speed*(ghost.age+1)),3,state.room)-camera
			draw_line(tip-axis*18,tip,color,5)
		elif ghost.role=='Mage': draw_line(point-axis.orthogonal()*96,point+axis.orthogonal()*96,color,28)
		elif ghost.role=='Ranger':
			for step in range(-3,4): draw_line(point,point+axis.rotated(step*0.135)*(5+Run.SHOT_SPEED.Ranger*(ghost.age+1)),color,3)
		else: draw_circle(point,145 if ghost.role=='Druid' else 185,color,false,3)
	for unit in state.enemies+state.heroes: actor(predicted if predicted and unit.id==player.id else unit)
	for item in state.events:
		var point=item.pos-camera
		if item.has('origin'): draw_line(item.origin-camera,point,RED if item.kind=='danger' else ICE,2)
		var color={'danger':RED,'shield':ICE,'heal':MINT}.get(item.kind,GOLD)
		var alpha=(item.expires-state.tick if item.has('expires') else item.time)/32.0
		if item.r: draw_circle(point,item.r*(1-alpha*0.9),Color(color,alpha),false,4)
		if item.label: text(item.label,point+Vector2(0,36 if item.r else -50-(1-alpha)*26),17,Color(color,min(1,alpha*2)))
	if preview!=null:
		var spot=Run.cast_point(player.pos,preview,state.room)-camera
		var axis=player.pos.direction_to(preview)
		match player.role:
			'Warden': draw_circle(player.pos-camera,260 if 'Bastion' in player.items else 185,ICE,false,2)
			'Druid': draw_circle(spot,220 if 'Canopy' in player.items else 145,MINT,false,2)
			'Mage': draw_line(spot-axis.orthogonal()*96,spot+axis.orthogonal()*96,Color(GOLD,0.45),36)
			'Ranger':
				var spread=4 if 'Volley' in player.items else 3
				for step in range(-spread,spread+1): draw_line(player.pos-camera,Run.stone_stop(player.pos,player.pos+axis.rotated(step*0.135)*260,3,state.room)-camera,MINT,2)
	for zone in state.zones:
		var point=zone.pos-camera
		var duration=zone.expires-state.tick if zone.has('expires') else zone.time
		var fraction=float(duration)/zone.total
		if zone.has('end'):
			var finish=zone.end-camera
			var normal=point.direction_to(finish).orthogonal()*zone.r
			draw_line(point,finish,Color(RED,0.25),zone.r*2)
			for side in [-1,1]: draw_line(point+normal*side,finish+normal*side,RED,2)
			draw_line(point,point.lerp(finish,1-fraction),Color('#ff9aa6'),4)
			if zone.has('warning'):
				var forward=point.direction_to(finish)
				for step in range(32,int(point.distance_to(finish)),55):
					var tip=point+forward*step
					for side in [-1,1]: draw_line(tip,tip-forward*10+normal*side*0.32,RED,3)
			continue
		if zone.has('inner'):
			draw_circle(point,(zone.r+zone.inner)*0.5,Color(RED,0.19),false,zone.r-zone.inner)
			for edge in [zone.inner,zone.r]: draw_circle(point,edge,RED,false,3)
			draw_circle(point,lerpf(zone.inner,zone.r,fraction),Color('#ffafba'),false,2)
			continue
		draw_circle(point,zone.r,Color(RED,0.32 if duration<16 else 0.16))
		draw_circle(point,zone.r,RED,false,3)
		draw_circle(point,zone.r*fraction,Color('#ffafba'),false,1.5)
		text('!',point,22,RED)
	if player.hurt: draw_rect(Rect2(0,60,960,440),Color(RED,player.hurt/24.0),false,8)
	if not player.hp: text('Down · Your party can bring you back',Vector2(480,265),23)
	if show_net and online():
		box(210,135,540,26,INK)
		text(net_text,Vector2(480,148),14,ICE,526)
	hud()

func cooldown(value): return 'Ready' if not value else '%.1fs'%(value/60.0)

func hud():
	box(0,0,960,60,INK)
	box(0,500,960,40,INK)
	text('%s   %d/%d'%[player.role,player.hp,player.max],Vector2(103,21),18)
	box(20,39,169,7,SHADE)
	box(20,39,169.0*player.hp/player.max,7,MINT)
	if online(): text('%d ms'%ack,Vector2(229,41),12,ICE)
	text('%d / 9   ·   %s'%[state.room,Run.STAGES[state.room-1].name],Vector2(409,19),17,GOLD)
	var left=max(0,ceili((float(Run.ASSAULT)/state.pace-state.clock)/60.0))
	var timer='FINAL WAVE' if state.finale else '%d:%02d'%[int(left/60.0),left%60]
	text(('Rush · ' if state.pace==Run.RUSH else '')+'%s · %s · %d slain'%[state.route,timer,state.kills],Vector2(409,43),14,PAPER,285)
	var radar=Vector2(568,3)
	draw_rect(Rect2(radar,Vector2(108,54)),Color('#070f20'))
	elevation(radar,true)
	landmarks(Run.STAGES[state.room-1],radar,true)
	for stone in Run.RUINS[state.room]: draw_circle(radar+stone*0.06,Run.RUIN_RADIUS*0.06,Color('#586e86'))
	draw_rect(Rect2(radar+(camera+Vector2(0,60))*0.06,Vector2(57.6,26.4)),Color('#819cb2'),false)
	for chest in state.chests: draw_circle(radar+chest.get('drop',chest.pos)*0.06,3 if chest.has('gold') else 2,TIERS[Run.TREASURE[chest.item].tier] if chest.opened else (GOLD if chest.has('gold') else VIOLET))
	for enemy in state.enemies:
		draw_circle(radar+enemy.pos*0.06,3 if enemy.boss else 2,RED)
		if enemy.boss:
			box(258,55,300,4,SHADE)
			box(258,55,300*enemy.hp/float(enemy.max),4,RED)
	for hero in state.heroes:
		if hero.hp: draw_circle(radar+hero.pos*0.06,2.5,GOLD if hero.id==player.id else MINT)
	trial_markers(radar,true)
	if Run.site_index(state.room,player.pos)>=0:
		var effect=Run.STAGES[state.room-1].effect
		text({'lantern':'+4 HP / sec','well':'2× skill recharge','marsh':'Marsh · −25% speed','gate':'Dodge to warp'}[effect],Vector2(112,82),14,ICE)
	elif Run.Terrain.high(player.pos,state.room): text('High ground · +20% downhill',Vector2(112,82),13,ICE,211)
	text('%d loot'%player.pickups,Vector2(231,19),13,GOLD)
	var passive=Run.ROLES[player.role].passive
	if player.role=='Druid':
		passive='Bounce · 100 / %d / %d%%'%[roundi(Run.thorn_chance(player)*100),roundi(pow(Run.thorn_chance(player),2)*100)]
		text('%d range · %d%% retained'%[Run.thorn_radius(player),roundi(Run.thorn_retention(player)*100)],Vector2(112,126),12,MINT)
	if player.role=='Ranger': passive='Stop to pierce' if player.walk else 'Pierce active'
	if player.role=='Warden': passive='Next: Slam' if player.attacks%3==2 else 'Slam · %d/3'%(player.attacks%3)
	text(passive,Vector2(112,106),14,TINT[player.role])
	if player.get('fire_until',0)>state.tick: text('Ignited · fire attacks',Vector2(112,146),14,GOLD)
	if player.get('found_until',0)>state.tick:
		var item=player.found
		var info=Run.TREASURE[item]
		box(260,70,440,55,Color(INK,0.93))
		text('%s   ·   %s ×%d'%[Run.RARITIES[info.tier],item,player.gear.get(item,0)],Vector2(480,86),17,TIERS[info.tier])
		text(info.hint,Vector2(480,109),14,PAPER,422)
	elif state.get('banner_until',0)>state.tick: text(state.banner,Vector2(480,92),19,GOLD)
	elif state.get('trial',{}):
		var task=state.trial
		var info=Run.TRIALS[task.route]
		var progress='%d%%'%floori(100.0*task.progress/info.goal)
		if task.route in ['Vault','Hollow']: progress='%d/%d'%[task.progress,info.goal]
		if task.route=='Rift': progress=str(ceili(player.pos.distance_to(task.points[0])))+' away'
		var hint=info.hint
		if task.route=='Shrine' and state.heroes.filter(func(member): return member.hp>0).size()>1: hint='2 heroes together in the shrine for 7s'
		box(250,69,460,32,Color(INK,0.88))
		text('%s   ·   %s   ·   %ds'%[hint,progress,ceili((task.expires-state.clock)/60.0)],Vector2(480,84),15,GOLD,446)
	elif state.clock<180: text('Open a chest, then step on the drop to equip it' if state.room==1 else Run.STAGES[state.room-1].hint,Vector2(480,92),15)
	text('['+keys.current()[5]+'] '+Run.ROLES[player.role].skill+': '+cooldown(player.cd)+'    [Space] Dodge: '+cooldown(player.dodge),Vector2(235,520),16)
	text('Team hits',Vector2(541,520),14,GOLD)
	text('Enemy hits',Vector2(659,520),14,RED)
	text('+ Heal',Vector2(770,520),14,MINT)
	text('Shield',Vector2(875,520),14,ICE)

func touch_controls():
	for pad in stick.values():
		if pad.kind!='move': continue
		var origin=pad.start
		var moving=pad.delta.length()>MOVE_DEADZONE
		var tint=MINT if moving else ICE
		var knob=origin+pad.delta.limit_length(47)
		draw_circle(origin,62,Color(INK,0.58))
		draw_circle(origin,62,tint,false,3)
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(origin+direction*53,origin+direction*67,tint,4)
		if moving:
			var angle=pad.delta.angle()
			draw_arc(origin,62,angle-0.42,angle+0.42,16,PAPER,6)
			draw_line(origin,knob,tint,5)
		draw_circle(knob,19,Color(tint,0.85))
		draw_circle(knob,19,PAPER,false,2)
		draw_circle(origin,MOVE_DEADZONE,INK)
		draw_circle(origin,MOVE_DEADZONE-2,PAPER)
	for center in ACTIONS:
		var held=stick.values().any(func(pad): return pad.kind==ACTIONS[center])
		draw_circle(center,ACTION_RADIUS,Color(SHADE if held else INK,0.8))
		draw_circle(center,ACTION_RADIUS,MINT if held else ICE,false,3)
		text(ACTIONS[center].capitalize(),center,16)

func _draw():
	buttons.clear()
	if state.get('phase')!='reward': giving=false
	now=Time.get_ticks_msec()*0.001
	if not status and state.get('phase')=='fight': arena()
	else: background()
	var bounds=transform.affine_inverse()*get_viewport_rect()
	if bounds.position.x<0:
		box(bounds.position.x,0,-bounds.position.x,540,INK)
		box(960,0,-bounds.position.x,540,INK)
	if bounds.position.y<0:
		box(0,bounds.position.y,960,-bounds.position.y,INK)
		box(0,540,960,-bounds.position.y,INK)
	if not watching and touch and not paused and not status and state.get('phase')=='fight': touch_controls()
	if status:
		text(status,Vector2(480,245),26)
		button('exit','Back to menu',Rect2(370,310,220,46))
		return
	if state.phase=='victory' and not paused:
		victory()
		return
	celebration_start=-1.0
	if paused or state.phase not in ['lobby','fight']: box(0,0,960,540,Color(INK,0.86))
	if watching:
		if state.phase!='fight':
			text('Watching · '+get('room'),Vector2(480,202),33,GOLD)
			text('Stage %d  ·  %s  ·  %d heroes'%[state.room,state.phase.capitalize(),state.heroes.size()],Vector2(480,265),20)
		button('follow','View: '+player.role,Rect2(696,10,148,40))
		button('exit','Leave',Rect2(850,10,100,40))
		return
	if paused: overlay()
	elif state.phase=='lobby': lobby()
	elif state.phase=='route': route_map()
	elif state.phase=='result': results()
	elif state.phase!='fight': reward_menu()
	if not paused and state.phase!='lobby': button('menu','Menu',Rect2(783,10,75,40))
	if not paused and state.phase=='fight': button('auto','AI on' if auto else 'AI off',Rect2(696,10,79,40),auto)
	if not touch and (paused or state.phase=='lobby'): button('keys','Keys: '+keys.MODES[keys.mode],Rect2(782,64,166,36))
	button('sound','Sound on' if get('sound') else 'Sound off',Rect2(865,10,88,40))

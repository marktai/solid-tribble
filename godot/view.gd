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
const SHADE=Color('#252443')
const SKILL=Vector2(797,436)
const DODGE=Vector2(715,436)
const FIRE=Vector2(886,436)
const TINT={'Warden':ICE,'Ranger':MINT,'Druid':Color('#a7ed72'),'Mage':GOLD}
var state={}
var player={}
var status=''
var paused=false
var confirming=false
var auto=false
var touch=DisplayServer.is_touchscreen_available()
var camera=Vector2.ZERO
var preview=null
var ack=0
var positions={}
var buttons=[]
var textures={}
var font=ThemeDB.fallback_font
var now=0.0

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
		text('%d%% %s'%[kit.chance,kit.passive],Vector2(left+92,301),13,TINT[role])
		index+=1
	text(Run.ROLES[player.role].description,Vector2(480,334),16,PAPER)
	if leader():
		button('minus','−',Rect2(275,357,42,36))
		button('plus','+',Rect2(449,357,42,36))
	text('%d AI allies'%state.bots,Vector2(382,375),17)
	if not status and OS.has_feature('web'):
		button('invite' if online() else 'host','Invite' if online() else 'Host co-op',Rect2(510,357,170,36))
	var roster=[]
	for hero in state.heroes: roster.append(('You' if hero.id==player.id else 'P'+str(hero.id))+' · '+hero.role+(' ready' if hero.ready else (' offline' if hero.offline else '')))
	text('    /    '.join(roster) if online() else '9 stages    ·    3 bosses    ·    2–3 min per stage',Vector2(480,415),15,MINT)
	button('ready',('Cancel ready' if player.ready else 'Ready') if online() else 'Begin run',Rect2(368,439,224,46),true)
	text('Invite before pressing Ready   ·   '+controls() if online() else controls(),Vector2(480,511),14)

func online(): return not get('room').is_empty()

func controls():
	return 'Left stick: move   ·   Hold fire   ·   Drag to aim skill' if touch else 'WASD move   ·   Hold F or click to attack   ·   Q skill   ·   Space dodge   ·   Esc menu'

func route_map():
	var last=state.path.back() if state.path else 1
	text('STAGE %d / 9    ·    %ds'%[state.room+1,ceili((state.deadline-state.tick)/60.0)],Vector2(480,36),16,GOLD)
	text(Run.STAGES[state.room].name,Vector2(480,81),42)
	box(100,124,760,176,INK)
	for col in range(1,9):
		for row in 3:
			for source in 3:
				if abs(source-row)>1: continue
				var active=col<=state.room and source==state.path[col-1] and (col==state.room or state.path[col]==row)
				draw_line(Vector2(144+84*(col-1),172+50*source),Vector2(144+84*col,172+50*row),MINT if active else Color('#464464'),2)
	var available=[]
	for col in 9:
		text(('BOSS ' if col%3==2 else '')+str(col+1),Vector2(144+84*col,139),12,GOLD)
		for row in 3:
			var point=Vector2(144+84*col,172+50*row)
			var current=col==state.room and abs(last-row)<=1
			if current: available.append(row)
			var color=GOLD if current else (MINT if col<state.room and row==state.path[col] else Color('#9b99b7'))
			draw_circle(point,19,SHADE)
			draw_circle(point,19,color,false,2)
			text('+' if state.map[col][row]=='Shrine' else state.map[col][row].left(1),point,17,color)
	text('H Hollow    V Vault    Q Quarry    S Spire    + Shrine    R Rift     ·     Survive 2:00, then clear the finale',Vector2(480,321),15)
	for index in available.size():
		var row=available[index]
		var route=state.map[state.room][row]
		var left=480-available.size()*138+index*276
		var votes=state.heroes.filter(func(member): return member.vote==row and not member.bot and not member.offline).size()
		button('lane'+str(row),'',Rect2(left+4,348,268,116),player.vote==row)
		text(['UPPER','MIDDLE','LOWER'][row]+' · '+str(votes)+' votes',Vector2(left+138,366),13,GOLD)
		text(route,Vector2(left+138,392),22)
		text(Run.ROUTES[route].threat,Vector2(left+138,419),15)
		text(Run.ROUTES[route].prize,Vector2(left+138,444),15,MINT)
	text('Vote for a connected route. Ties follow party order. No votes: middle lane.',Vector2(480,496),16)

func reward_menu():
	var phase=state.phase
	text('STAGE %d CLEARED    ·    %ds'%[state.room,ceili((state.deadline-state.tick)/60.0)],Vector2(480,66),16,GOLD)
	text({'reward':'Choose an upgrade','team':'Party blessing','chorus':'Team burst'}[phase],Vector2(480,113),40)
	if phase=='chorus': text('Every living hero lands a hit within 3 seconds. Requires 2+ heroes. Recharges in 12 seconds.',Vector2(480,161),16)
	if not player.offer: text('Waiting for your party…',Vector2(480,280),22)
	for index in player.offer.size():
		var item=player.offer[index]
		var left=54+index*288
		button('pick'+str(index),'',Rect2(left,197,276,184),index==0)
		var category=' + '.join(Run.PAIRS[item]) if item in Run.PAIRS else (player.role if item in Run.ROLES[player.role].talents else ('Party' if phase!='reward' else 'General'))
		text(category,Vector2(left+138,220),15,MINT)
		text(item,Vector2(left+138,252),23,GOLD)
		draw_multiline_string(font,Vector2(left+14,287),Run.GIFTS[item],HORIZONTAL_ALIGNMENT_CENTER,248,15,-1,PAPER)
		if index==0: text('DEFAULT',Vector2(left+138,364),12,GOLD)
	text('Next: '+Run.STAGES[state.room].name,Vector2(480,425),20,MINT)
	text(Run.STAGES[state.room].hint,Vector2(480,462),17)

func overlay():
	text('Quit run?' if confirming else ('Run menu' if online() else 'Paused'),Vector2(480,54),35)
	text(('Your party keeps playing. AI will take over your hero.' if online() else 'Run progress will be lost.') if confirming else controls(),Vector2(480,99),16)
	button('menu','Resume',Rect2(150,132,210,48),true)
	button('exit' if confirming else 'quit','Confirm quit' if confirming else 'Quit run',Rect2(600,132,210,48))
	if confirming: return
	button('gear','Upgrades' if gear_page else 'Inventory',Rect2(375,132,210,48))
	text('%d personal pickups   ·   +%d%% party damage   ·   %d team bursts'%[player.pickups,state.relics*3,state.chains],Vector2(480,207),15,MINT)
	if gear_page:
		if not player.gear: text('Open a chest and step on the drop to equip gear.',Vector2(480,292),17)
		var slot=0
		for item in player.gear:
			var info=Run.TREASURE[item]
			var anchor=Vector2(246+468*(slot%2),254+48*floori(slot/2.0))
			box(anchor.x-228,anchor.y-20,456,45,SHADE)
			text('%s  ×%d   ·   %s'%[item,player.gear[item],Run.RARITIES[info.tier]],anchor-Vector2(0,8),15,TIERS[info.tier])
			text(info.hint,anchor+Vector2(0,11),13,PAPER,440)
			slot+=1
		return
	var items=state.team+player.items
	if state.chorus: items.append(state.chorus)
	for index in items.size(): text(items[index]+'  ·  '+Run.GIFTS[items[index]],Vector2(480,246+index*25),15,PAPER,870)

func results():
	text('The pass is clear' if state.won else 'The party fell',Vector2(480,110),46)
	text('STAGE %d   ·   %d SLAIN   ·   %d CHESTS'%[state.room,state.kills,state.opened],Vector2(480,163),17,GOLD)
	for index in state.heroes.size():
		var hero=state.heroes[index]
		text('%s · %s    %d damage    %d bursts    %d assists    %d pickups'%[('You' if hero.id==player.id else ('AI' if hero.bot else 'Ally')),hero.role,hero.damage,hero.procs,hero.assists,hero.pickups],Vector2(480,221+index*36),18)
	text('%d duo combos   ·   %d team bursts'%[state.links,state.chains],Vector2(480,389),18,MINT)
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
	var flying=kind in ['Wisp','Eye','Oracle']
	var lift=sin(phase*0.4)*5 if flying else abs(stride)*3+sin(phase*0.25)
	var action=sin(PI*unit.pose/21.0) if hero else min(1,unit.windup/25.0)
	var facing=1 if cos(unit.dir)>=0 else -1
	if mine: draw_arc(point+Vector2(0,12),18,0,TAU,28,GOLD,2)
	if hero and unit.immune and not unit.hurt: draw_circle(point,26,Color(ICE,0.24),true)
	if not hero:
		if kind=='Bastion' and not unit.windup: draw_arc(point,unit.r+6,unit.dir-1.1,unit.dir+1.1,16,RED,5)
		if kind=='Mender': text('+',point+Vector2(0,21),19,RED)
		if kind=='Bomber': draw_circle(point-Vector2(0,20),3+sin(now*18),RED)
		if unit.has('destination'): draw_line(point,unit.destination-camera,Color(RED,0.6),2)
		if unit.burn: draw_circle(point,unit.r+5,GOLD,false,2)
		if unit.root or unit.slow: draw_circle(point,unit.r+2,MINT if unit.root else ICE,false,3)
		if unit.mark_until>state.tick: diamond(point+Vector2(-23,-18),6,ICE)
		if unit.bloom_until>state.tick: text('+',point+Vector2(23,-18),18,MINT)
	if kind=='Warden' and (unit.swing or mine):
		var reach=140 if 'Titan' in unit.items else 100
		var axis=unit.swing_dir if unit.swing else unit.dir
		var half=Run.ROLES.Warden.halfArc
		draw_arc(point,reach,axis-half,axis+half,32,GOLD if unit.swing else Color(ICE,0.36),3 if unit.swing else 1)
		if unit.swing:
			var tip=point+Vector2.from_angle(axis+half*(1-unit.swing/8.0))*(reach-10)
			draw_line(point,tip,ICE,5)
			draw_circle(tip,11,GOLD)
	if hero and unit.dash:
		for step in range(1,5): draw_circle(point-unit.travel*step*11,18-step*3,Color(MINT,0.23))
	draw_set_transform(point-Vector2(0,lift),action*0.16*facing,Vector2(facing*scale_factor,scale_factor))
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
	if hero: text('YOU' if mine else ('AI' if unit.bot or unit.auto else 'P'+str(unit.id)),bar-Vector2(0,10),11,GOLD if mine else MINT)
	elif unit.elite: text('ELITE',bar-Vector2(0,10),12,RED)
	elif unit.windup and kind in Run.MONSTERS: text(kind,bar-Vector2(0,10),12,RED)

func chests():
	for chest in state.chests:
		var point=chest.pos-camera
		var age=state.tick-chest.opened
		if not chest.opened:
			draw_circle(point,32+sin(now*5)*3,Color(VIOLET,0.18))
			if state.tick-chest.born<75: text('NEW',point-Vector2(0,30),14,VIOLET)
			else: diamond(point-Vector2(0,30+sin(now*4)*3),6,VIOLET)
		box(point.x-17,point.y-11,34,24,INK)
		box(point.x-15,point.y-8,30,18,SHADE if chest.opened else VIOLET)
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

func arena():
	var focus=player
	if not focus.hp:
		for member in state.heroes:
			if member.hp: focus=member;break
	camera=(positions.get(focus.id,focus.pos)-Vector2(480,280)).clamp(Vector2(-40,-80),Vector2(880,420)).round()
	var floor_color=[Color('#23384d'),Color('#1a383f'),Color('#342f50')][int((state.room-1)/3.0)]
	draw_rect(Rect2(-camera,Run.CENTER*2),floor_color)
	draw_rect(Rect2(-camera,Run.CENTER*2),Color(ICE,0.6),false,4)
	for col in range(0,1801,60): draw_line(Vector2(col,0)-camera,Vector2(col,900)-camera,Color(INK,0.42))
	for row in range(0,901,60): draw_line(Vector2(0,row)-camera,Vector2(1800,row)-camera,Color(INK,0.42))
	for col in [300,900,1500]:
		for row in [150,450,750]:
			var point=Vector2(col,row)-camera
			for radius in [90,98,126]: draw_circle(point,radius,Color(ICE,0.14),false,2)
			for step in 4: draw_arc(point,90,step*PI/8,step*PI/8+TAU,4,Color(ICE,0.14),2)
	chests()
	for wall in state.walls:
		var point=wall.pos-camera
		if wall.has('grove'):
			draw_circle(point,wall.r,Color(MINT,0.12))
			draw_circle(point,wall.r,Color(MINT,0.7),false,2)
			for step in 7: text('+',point+Vector2.from_angle(step*TAU/7)*(wall.r*0.75+sin(step+now*4)*6),18,MINT)
			continue
		var axis=Vector2.from_angle(wall.dir+PI/2)
		draw_line(point-axis*96,point+axis*96,Color(GOLD,0.4),36)
		for step in range(-9,10): draw_circle(point+axis*step*10,10+sin(step+now*21)*4,GOLD)
	for shot in state.shots:
		var point=shot.pos-camera
		if shot.has('charged'): draw_circle(point,13,Color(GOLD,0.48))
		if shot.has('piercing'): draw_line(point-shot.velocity*4,point,Color(MINT,0.65),8)
		draw_line(point-shot.velocity*2,point,GOLD if shot.has('igniter') else TINT[shot.role],5)
		draw_circle(point,6 if shot.role=='Mage' or shot.has('igniter') else 3,PAPER)
	for unit in state.enemies+state.heroes: actor(unit)
	for item in state.events:
		var point=item.pos-camera
		if item.has('origin'): draw_line(item.origin-camera,point,RED if item.kind=='danger' else ICE,2)
		var color={'danger':RED,'shield':ICE,'heal':MINT}.get(item.kind,GOLD)
		var alpha=(item.expires-state.tick if item.has('expires') else item.time)/32.0
		if item.r: draw_circle(point,item.r*(1-alpha*0.9),Color(color,alpha),false,4)
		if item.label: text(item.label,point+Vector2(0,36 if item.r else -50-(1-alpha)*26),17,Color(color,min(1,alpha*2)))
	if preview!=null:
		var spot=Run.bound(player.pos.move_toward(preview,320))-camera
		var axis=player.pos.direction_to(preview)
		match player.role:
			'Warden': draw_circle(player.pos-camera,260 if 'Bastion' in player.items else 185,ICE,false,2)
			'Druid': draw_circle(spot,220 if 'Canopy' in player.items else 145,MINT,false,2)
			'Mage': draw_line(spot-axis.orthogonal()*96,spot+axis.orthogonal()*96,Color(GOLD,0.45),36)
			'Ranger':
				var spread=4 if 'Volley' in player.items else 3
				for step in range(-spread,spread+1): draw_line(player.pos-camera,player.pos-camera+axis.rotated(step*0.135)*260,MINT,2)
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
	var left=max(0,ceili((Run.ASSAULT-state.clock)/60.0))
	var timer='FINAL WAVE' if state.finale else '%d:%02d'%[int(left/60.0),left%60]
	text('%s · %s · %d slain'%[state.route,timer,state.kills],Vector2(409,43),14)
	var radar=Vector2(568,3)
	draw_rect(Rect2(radar,Vector2(108,54)),Color('#070f20'))
	draw_rect(Rect2(radar+(camera+Vector2(0,60))*0.06,Vector2(57.6,26.4)),Color('#819cb2'),false)
	for chest in state.chests: draw_circle(radar+chest.get('drop',chest.pos)*0.06,2,TIERS[Run.TREASURE[chest.item].tier] if chest.opened else VIOLET)
	for enemy in state.enemies:
		draw_circle(radar+enemy.pos*0.06,3 if enemy.boss else 2,RED)
		if enemy.boss:
			box(258,55,300,4,SHADE)
			box(258,55,300*enemy.hp/float(enemy.max),4,RED)
	for hero in state.heroes:
		if hero.hp: draw_circle(radar+hero.pos*0.06,2.5,GOLD if hero.id==player.id else MINT)
	if state.chorus:
		var ready=state.heroes.filter(func(hero): return hero.hp>0 and state.tick-hero.last_hit<180).size()
		text(state.chorus+' · '+(cooldown(state.chorus_ready-state.tick) if state.chorus_ready>state.tick else str(ready)+' hits'),Vector2(112,82),14,VIOLET)
	text('%d loot'%player.pickups,Vector2(231,19),13,GOLD)
	var passive='%s · %d%%'%[Run.ROLES[player.role].passive,Run.chance(player)]
	text(passive,Vector2(112,106),14,TINT[player.role])
	if player.get('found_until',0)>state.tick:
		var item=player.found
		var info=Run.TREASURE[item]
		box(260,70,440,55,Color(INK,0.93))
		text('%s   ·   %s ×%d'%[Run.RARITIES[info.tier],item,player.gear.get(item,0)],Vector2(480,86),17,TIERS[info.tier])
		text(info.hint,Vector2(480,109),14,PAPER,422)
	elif state.get('banner_until',0)>state.tick: text(state.banner,Vector2(480,92),19,GOLD)
	elif state.clock<180: text('Open a chest, then step on the drop to equip it' if state.room==1 else Run.STAGES[state.room-1].hint,Vector2(480,92),15)
	text('[Q] '+Run.ROLES[player.role].skill+': '+cooldown(player.cd)+'    [Space] Dodge: '+cooldown(player.dodge),Vector2(235,520),16)
	text('Team hits',Vector2(541,520),14,GOLD)
	text('Enemy hits',Vector2(659,520),14,RED)
	text('+ Heal',Vector2(770,520),14,MINT)
	text('Shield',Vector2(875,520),14,ICE)
	if touch:
		for circle in [Vector2(88,416),DODGE,SKILL,FIRE]:
			draw_circle(circle,38,Color(INK,0.7))
			draw_circle(circle,38,ICE,false,2)
			text({DODGE:'Dodge',SKILL:'Skill',FIRE:'Fire'}.get(circle,'Move'),circle,16)

func _draw():
	buttons.clear()
	now=Time.get_ticks_msec()*0.001
	if not status and state.get('phase')=='fight': arena()
	else: background()
	if status:
		text(status,Vector2(480,245),26)
		button('exit','Back to menu',Rect2(370,310,220,46))
		return
	if paused or state.phase not in ['lobby','fight']: box(0,0,960,540,Color(INK,0.86))
	if paused: overlay()
	elif state.phase=='lobby': lobby()
	elif state.phase=='route': route_map()
	elif state.phase=='result': results()
	elif state.phase!='fight': reward_menu()
	if not paused and state.phase!='lobby': button('menu','Menu',Rect2(783,10,75,40))
	if not paused and state.phase=='fight': button('auto','AI on' if auto else 'AI off',Rect2(696,10,79,40),auto)
	button('sound','Sound on' if get('sound') else 'Sound off',Rect2(865,10,88,40))

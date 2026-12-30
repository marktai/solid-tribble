extends RefCounted

const VERSION=3
const GROUPS=['heroes','enemies','shots','walls','zones','chests','events']
const BUTTONS=['manual','attack','skill','evade','tap','auto']

static func input_packet(msg):
	var bytes=PackedByteArray()
	bytes.resize(15 if msg.get('manual',false) else 7)
	bytes.encode_u32(0,msg.seq)
	var direction=Vector2(msg.dx,msg.dy).normalized()*127
	bytes.encode_s8(4,roundi(direction.x))
	bytes.encode_s8(5,roundi(direction.y))
	for index in BUTTONS.size():
		if msg.get(BUTTONS[index],false): bytes[6]|=1<<index
	if bytes.size()==15:
		bytes.encode_float(7,msg.x)
		bytes.encode_float(11,msg.y)
	return bytes

static func read_input(bytes):
	if bytes.size()<7 or bytes.size()!=(15 if bytes[6]&1 else 7): return {}
	var msg={seq=bytes.decode_u32(0),dx=bytes.decode_s8(4),dy=bytes.decode_s8(5),x=0,y=0}
	for index in BUTTONS.size(): msg[BUTTONS[index]]=bool(bytes[6]&(1<<index))
	if msg.manual:
		msg.x=bytes.decode_float(7)
		msg.y=bytes.decode_float(11)
	return msg

static func capture(state):
	if state.phase!='fight':
		var menu=state.duplicate()
		for key in GROUPS: menu[key]=[]
		menu=menu.duplicate(true)
		menu.heroes=state.heroes.duplicate(true)
		for hero in menu.heroes: hero.erase('input')
		return menu
	var copy={tick=state.tick,phase=state.phase,room=state.room,clock=state.clock,route=state.route,
		kills=state.kills,finale=state.finale,team=state.team,chorus=state.chorus,chorus_ready=state.chorus_ready,
		chains=state.chains,opened=state.opened,relics=state.relics,boost=state.boost,
		heroes=[],enemies=[],shots=[],events=[],walls=[],zones=[],chests=[]}
	if state.get('banner_until',0)>state.tick:
		copy.banner=state.banner
		copy.banner_until=state.banner_until
	for hero in state.heroes:
		var visible=hero.duplicate()
		for key in ['input','queued','damage','hits','attacks','procs','assists','combo','vote','offer','ready']: visible.erase(key)
		visible.gear=hero.gear.duplicate()
		copy.heroes.append(visible)
	for enemy in state.enemies:
		var visible={id=enemy.id,type=enemy.type,pos=enemy.pos,r=enemy.r,hp=enemy.hp,max=enemy.max,
			boss=enemy.boss,elite=enemy.elite,dir=enemy.dir,walk=enemy.walk,burn=not enemy.burn.is_empty(),
			flash=enemy.flash>0,windup=enemy.windup,root=enemy.root>0,slow=enemy.slow>0,
			mark_until=enemy.mark_until,bloom_until=enemy.bloom_until}
		if enemy.has('destination'): visible.destination=enemy.destination
		copy.enemies.append(visible)
	for shot in state.shots:
		var visible={id=shot.id,pos=shot.pos,velocity=shot.velocity,role=shot.role}
		for key in ['charged','piercing','igniter']:
			if shot.has(key): visible[key]=true
		copy.shots.append(visible)
	for key in ['events','zones','walls','chests']:
		for unit in state[key]:
			var visible=unit.duplicate()
			if visible.has('time'):
				visible.expires=state.tick+visible.time
				visible.erase('time')
			visible.erase('seeker')
			copy[key].append(visible)
	return copy

static func encode(message):
	var raw=var_to_bytes(message)
	var packet=PackedByteArray()
	packet.resize(4)
	packet.encode_u32(0,raw.size())
	packet.append_array(raw.compress(FileAccess.COMPRESSION_FASTLZ))
	return packet

static func difference(previous,current,skip=[]):
	var fields={}
	for key in current:
		if key not in skip and (not previous.has(key) or previous[key]!=current[key]): fields[key]=current[key]
	for key in previous:
		if not current.has(key):
			if not fields.has('_erase'): fields._erase=[]
			fields._erase.append(key)
	return fields

static func delta(previous,current):
	var changes=difference(previous,current,GROUPS)
	var groups={}
	for key in GROUPS:
		var old={}
		for unit in previous[key]: old[unit.id]=unit
		var updates={}
		for unit in current[key]:
			if old.has(unit.id):
				var prior=old[unit.id]
				old.erase(unit.id)
				if key in ['zones','events','walls']: continue
				if key=='shots' and prior.velocity==unit.velocity and prior.size()==unit.size():
					updates[unit.id]=unit.pos
					continue
				if prior==unit: continue
				updates[unit.id]=difference(prior,unit)
			else: updates[unit.id]=unit
		for removed in old: updates[removed]=null
		if updates: groups[key]=updates
	return encode([previous.tick,changes,groups])

static func merge_fields(target,patch):
	for key in patch.get('_erase',[]): target.erase(key)
	patch.erase('_erase')
	target.merge(patch,true)

static func decode(packet,previous):
	if packet.size()<5 or packet.decode_u32(0)>1048576: return {}
	var message=bytes_to_var(packet.slice(4).decompress(packet.decode_u32(0),FileAccess.COMPRESSION_FASTLZ))
	if message is Dictionary: return message
	if not message is Array or message.size()!=3 or previous.get('tick',-1)!=message[0]: return {}
	var result=previous.duplicate()
	merge_fields(result,message[1])
	for key in message[2]:
		var updates=message[2][key]
		var group=[]
		for unit in previous[key]:
			if not updates.has(unit.id):
				group.append(unit)
				continue
			var patch=updates[unit.id]
			updates.erase(unit.id)
			if patch!=null:
				var revised=unit.duplicate()
				if patch is Vector2: revised.pos=patch
				else: merge_fields(revised,patch)
				group.append(revised)
		group.append_array(updates.values())
		result[key]=group
	return result

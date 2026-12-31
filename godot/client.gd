extends 'res://view.gd'

const Snapshots=preload('res://snapshots.gd')
const Timeline=preload('res://timeline.gd')
var timeline=Timeline.new()
var next_ping=0
var resyncing=false

var game=Run.new()
var socket:WebSocketPeer
var room=''
var hosting=false
var endpoint=''
var token=''
var sequence=0
var retry_at=0
var received=0
var pending=[]
var local={}
var correction=Vector2.ZERO
var pointer=null
var firing=false
var skill=false
var evade=false
var tap=false
var skill_target=null
var sound=false
var voice=AudioStreamPlayer.new()
var last_effect=0
var last_fire=0
var last_hp=0
var tones={}
var last_idle=false
var idle_ticks=0

func _ready():
	build_art()
	add_child(voice)
	if OS.has_feature('web'):
		touch=touch or JavaScriptBridge.eval("navigator.maxTouchPoints > 0 || matchMedia('(pointer: coarse)').matches")
		if touch:
			JavaScriptBridge.eval("""(() => {
				const lock = () => screen.orientation?.lock?.('landscape')?.catch(() => {});
				document.addEventListener('fullscreenchange', lock);
				document.addEventListener('touchend', lock, {once:true});
			})()""")
	get_viewport().size_changed.connect(fit_screen)
	fit_screen()
	if OS.has_feature('web'):
		room=JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''")
		hosting=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('host')==='1'"))
		watching=bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('watch')==='1'"))
		if hosting: room='new'
		endpoint=JavaScriptBridge.eval("new URL('play',location.href).href.replace(/^http/,'ws')")
		if room:
			token=JavaScriptBridge.eval("sessionStorage.getItem('emberfall:'+location.pathname+location.search)||''")
	else:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with('--room='): room=arg.trim_prefix('--room=')
			if arg.begins_with('--url='): endpoint=arg.trim_prefix('--url=')
	if room: connect_room()
	else:
		player=game.join()
		state=game.state

func fit_screen():
	var screen=get_viewport_rect().size
	if screen.x<=0 or screen.y<=0: return
	var portrait=touch and screen.y>screen.x
	var available=Vector2(screen.y,screen.x) if portrait else screen
	var zoom=minf(available.x/960.0,available.y/540.0)
	var layout=Transform2D(PI/2 if portrait else 0.0,Vector2.ONE*zoom,0.0,screen*0.5)
	transform=layout.translated_local(Vector2(-480,-270))
	reset_input()

func connect_room():
	timeline=Timeline.new()
	next_ping=0
	status='Joining party…'
	resyncing=false
	retry_at=0
	socket=WebSocketPeer.new()
	if not OS.has_feature('web') and endpoint.begins_with('wss://'):
		socket.handshake_headers=PackedStringArray(['Origin: https://'+endpoint.trim_prefix('wss://').get_slice('/',0)])
	socket.inbound_buffer_size=1024*1024
	if socket.connect_to_url(endpoint if endpoint else 'ws://127.0.0.1:9101/play')!=OK:
		status='Cannot connect'
		socket=null

func network():
	if retry_at>0 and Time.get_ticks_msec()>=retry_at: connect_room()
	if not socket: return
	socket.poll()
	match socket.get_ready_state():
		WebSocketPeer.STATE_CLOSED:
			status=socket.get_close_reason()
			if socket.get_close_code()!=1008:
				status='Reconnecting…'
				retry_at=Time.get_ticks_msec()+1300
			socket=null
			pending.clear()
			reset_input()
		WebSocketPeer.STATE_OPEN:
			if status=='Joining party…':
				socket.send_text(JSON.stringify({version=Snapshots.VERSION,room=room,token=token,create=hosting,watch=watching}))
				status='Loading room…'
			var now_ms=Time.get_ticks_msec()
			if not watching and now_ms>=next_ping:
				socket.send_text(JSON.stringify({ping=now_ms}))
				next_ping=now_ms+2000
			var updated=false
			while socket.get_available_packet_count()>0:
				var packet=socket.get_packet()
				if socket.was_string_packet():
					var welcome=JSON.parse_string(packet.get_string_from_utf8())
					if welcome.has('pong'):
						timeline.synchronize(welcome.pong,welcome.tick)
						continue
					room=welcome.room
					if hosting and JavaScriptBridge.eval("new URLSearchParams(location.search).get('rush')==='1'"): send({rush=true})
					hosting=false
					if OS.has_feature('web'):
						JavaScriptBridge.eval("history.replaceState(null,'','?room='+encodeURIComponent("+JSON.stringify(room)+")"+("+'&watch=1'" if watching else "")+")")
					if watching:
						player={id=-1}
						continue
					player={id=int(welcome.id)}
					token=welcome.token
					if OS.has_feature('web'): JavaScriptBridge.eval("sessionStorage.setItem('emberfall:'+location.pathname+location.search,"+JSON.stringify(token)+")")
					continue
				var snapshot=Snapshots.decode(packet,state)
				if not snapshot:
					if not resyncing: socket.send_text(JSON.stringify({resync=true}))
					resyncing=true
					continue
				resyncing=false
				if not player: continue
				if state.get('phase')!=snapshot.phase:
					pending.clear()
					reset_input()
				state=snapshot
				if watching and state.heroes: player=state.heroes[follow%state.heroes.size()]
				timeline.record(snapshot)
				updated=true
			if updated: reconcile()

func reconcile():
	var continuous=not status and state.phase=='fight' and not auto and not watching and local.get('hp',0)>0
	for hero in state.heroes:
		if hero.id==player.id: player=hero
	sequence=max(sequence,player.seq)
	status=''
	received=Time.get_ticks_msec()
	while pending and pending[0].seq<=player.seq:
		ack=received-pending.pop_front().sent
	var prior=local.get('pos',player.pos)
	local=player.duplicate()
	ghosts.clear()
	if state.phase=='fight' and not auto and not watching:
		for msg in pending: predict(msg)
		if continuous and player.hp:
			var error=prior-local.pos
			if error.length()>25: timeline.corrections+=1
			correction=(correction+error).limit_length(24) if error.length()<=40 else Vector2.ZERO
			return
	correction=Vector2.ZERO

func predict(msg):
	if not local or not local.hp: return
	for key in ['dodge','fire','cd','pose','swing','slam']: local[key]=max(0,local[key]-1)
	for ghost in ghosts: ghost.age+=1
	var move=Vector2(msg.dx,msg.dy).normalized()
	var target=Run.nearest(local.pos,state.enemies,state.room)
	if target and Run.obstructed(local.pos,target.pos,state.room): target=null
	var aim=Run.aim_point(local,target,Vector2(msg.x,msg.y) if msg.manual else null,move)
	local.dir=local.pos.angle_to_point(aim)
	Run.move_hero(local,move,msg.evade,state.room)
	var melee=local.role=='Warden'
	var reach=140 if 'Titan' in local.items else 100
	if melee and local.attacks%3==2: reach+=45
	if msg.attack and not local.fire and (not melee or msg.manual or not target or local.pos.distance_to(aim)<=reach+target.r):
		local.fire=Run.attack_ticks(local,state.team)
		local.pose=12
		if melee:
			local.attacks+=1
			Run.hammer_pose(local,local.dir)
		else:
			var speed=Run.PIERCE_SPEED if local.role=='Ranger' and not local.walk else Run.SHOT_SPEED[local.role]
			ghosts.append({pos=local.pos,dir=local.dir,age=0,speed=speed,role=local.role})
	if msg.skill and not local.cd:
		local.cd=Run.skill_ticks(local,state.team)
		local.pose=20
		var center=local.pos if melee or local.role=='Ranger' else Run.cast_point(local.pos,aim,state.room)
		ghosts.append({pos=center,dir=local.dir,age=0,role=local.role})
	if not local.dash:
		for other in state.heroes+state.enemies:
			if other.id!=local.id and other.hp>0 and not other.get('dash',0): Run.separate(local,other,state.room,true)

func send(msg):
	if watching: return
	var movement=msg.has('dx')
	if room and movement:
		var idle=auto or (not msg.dx and not msg.dy and not msg.get('attack',false) and not msg.get('manual',false) and not msg.get('skill',false) and not msg.get('evade',false))
		if idle and last_idle and idle_ticks<5 and not local.get('dash',0):
			idle_ticks+=1
			return
		last_idle=idle
		idle_ticks=0
	sequence+=1
	msg.seq=sequence
	if not room: game.command(player,msg)
	elif socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		if not movement:
			socket.send_text(JSON.stringify(msg))
			return
		msg.view_tick=roundi(timeline.view_tick)
		msg.lead=roundi(timeline.server_now())-msg.view_tick
		var packet=Snapshots.input_packet(msg)
		var predicting=not auto and pending.size()<24 and local.get('hp',0)>0
		if predicting:
			msg=Snapshots.read_input(packet)
			msg.sent=Time.get_ticks_msec()
			var before=local.pos
			predict(msg)
			if before.distance_to(local.pos)>80: correction=Vector2.ZERO
			if timeline.synced: Snapshots.append_position(packet,local.pos,roundi(timeline.server_now()))
		if socket.put_packet(packet)!=OK:
			if predicting: reconcile()
			return
		if predicting: pending.append(msg)

func tone(hz):
	if not sound: return
	if not tones.has(hz): tones[hz]=make_tone(hz)
	voice.stream=tones[hz]
	voice.play()

func make_tone(hz):
	var sample=AudioStreamWAV.new()
	sample.mix_rate=22050
	sample.format=AudioStreamWAV.FORMAT_8_BITS
	var bytes=PackedByteArray()
	for index in 2400:
		var progress=index/2400.0
		bytes.append(int(28*sin(TAU*hz*index/22050.0*(1-progress*0.3))*(1-progress))&255)
	sample.data=bytes
	return sample

func reset_input():
	ghosts.clear()
	last_idle=false
	stick.clear()
	pointer=null
	firing=false
	skill=false
	tap=false
	evade=false
	preview=null
	skill_target=null

func activate(action):
	if watching:
		if action=='follow': follow+=1
		if action=='exit' and OS.has_feature('web'): JavaScriptBridge.eval("location.replace('/admin/')")
		return
	if action=='keys':
		keys.cycle()
		return
	tone(580)
	match action:
		'net': show_net=not show_net
		'host':
			JavaScriptBridge.eval("location.search='?host=1&rush=1'" if state.pace==Run.RUSH else "location.search='?host=1'")
		'mode': send({rush=state.pace==1})
		'invite':
			if OS.has_feature('web'): JavaScriptBridge.eval("prompt('Share this invite',location.href)")
			else: DisplayServer.clipboard_set(room)
		'ready': send({ready=not player.ready})
		'plus','minus': send({bots=clampi(state.bots+(1 if action=='plus' else -1),0,4-state.heroes.size())})
		'auto':
			auto=not auto
			pending.clear()
			reset_input()
		'sound':
			sound=not sound
			tone(620)
		'gear': gear_page=not gear_page
		'gift_open':
			giving=true
			gift_item=''
			send({phase='reward',deadline=state.deadline,giving=true})
		'gift_back':
			if gift_item: gift_item=''
			else:
				giving=false
				send({phase='reward',deadline=state.deadline,giving=false})
		'menu':
			gear_page=false
			paused=not paused
			confirming=false
			reset_input()
			if paused and room and state.phase=='fight': send({dx=0,dy=0,x=0,y=0,auto=auto})
		'quit': confirming=true
		'exit':
			if socket: socket.close(4001,'Quit run')
			if OS.has_feature('web') and room:
				JavaScriptBridge.eval("sessionStorage.removeItem('emberfall:'+location.pathname+location.search); location.replace(location.pathname)")
			else:
				socket=null
				room=''
				status=''
				retry_at=0
				paused=false
				confirming=false
				auto=false
				last_effect=0
				local={}
				pending.clear()
				game=Run.new()
				player=game.join(player.get('role','Ranger'))
				state=game.state
		'reset': send({reset=true})
		_:
			if action in Run.ROLES: send({role=action})
			elif action.begins_with('gift_item:'): gift_item=action.trim_prefix('gift_item:')
			elif action.begins_with('gift_to:'): send({phase='reward',deadline=state.deadline,give=gift_item,recipient=int(action.trim_prefix('gift_to:'))})
			elif action.begins_with('lane'): send({vote=int(action.right(1)),deadline=state.deadline})
			elif action.begins_with('pick'): send({pick=int(action.right(1)),phase=state.phase,deadline=state.deadline})

func click(point):
	for button in buttons:
		if button.rect.has_point(point):
			activate(button.action)
			return true
	return false

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_input()
		if room and not status and state.get('phase')=='fight' and not auto: send({dx=0,dy=0,auto=false})
		if not room and state.get('phase')=='fight' and not auto: paused=true

func _input(input):
	if input is InputEventScreenTouch and not touch:
		touch=true
		fit_screen()
	if input is InputEventScreenTouch or input is InputEventScreenDrag or input is InputEventMouse:
		input=make_input_local(input)
	var fighting=not watching and not status and state.get('phase')=='fight' and not paused
	if input is InputEventKey and input.pressed and not input.echo:
		keys.observe(input)
		if input.keycode==KEY_F3: show_net=not show_net
		if input.keycode==KEY_ESCAPE and state.get('phase')!='lobby' and not status: activate('menu')
		if not fighting: return
		if input.keycode==KEY_SPACE: evade=true
		if input.physical_keycode==KEY_Q:
			skill=true
			skill_target=pointer+camera if pointer!=null else null
	if input is InputEventMouse and input.device!=InputEvent.DEVICE_ID_EMULATION:
		if input is InputEventMouseButton:
			if input.pressed and click(input.position): return
			if input.button_index==MOUSE_BUTTON_LEFT:
				firing=input.pressed and fighting
				if firing: tap=true
			if fighting and input.pressed and input.button_index==MOUSE_BUTTON_RIGHT:
				skill_target=input.position+camera
				skill=true
		if fighting: pointer=input.position
	if input is InputEventScreenTouch:
		if input.pressed:
			if click(input.position) or not fighting: return
			var kind='move'
			for center in ACTIONS:
				if input.position.distance_to(center)<=ACTION_RADIUS:
					kind=ACTIONS[center]
					break
			for active in stick.values():
				if active.kind==kind: return
			stick[input.index]={kind=kind,start=input.position,delta=Vector2.ZERO,drag=false}
			if kind=='move': queue_redraw()
			if kind=='dodge': evade=true
			if kind=='fire': tap=true
		elif stick.has(input.index):
			var pad=stick[input.index]
			if pad.kind=='skill':
				skill=not input.canceled and (not pad.drag or pad.delta.length()>10)
				skill_target=preview
				preview=null
			stick.erase(input.index)
			if pad.kind=='move': queue_redraw()
	if input is InputEventScreenDrag and stick.has(input.index):
		var pad=stick[input.index]
		pad.delta=input.position-pad.start
		if pad.delta.length()>10: pad.drag=true
		if pad.kind=='skill': preview=player.pos+pad.delta*3 if pad.delta.length()>10 else null

func _physics_process(_delta):
	if room: network()
	if watching or status or not player or paused: return
	if state.phase=='fight':
		var move=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		var focus=Input.is_physical_key_pressed(KEY_F)
		var attack=firing or tap or focus
		var aim=null if focus or pointer==null else pointer+camera
		for pad in stick.values():
			if pad.kind=='move' and pad.delta.length()>MOVE_DEADZONE: move=pad.delta.normalized()
			if pad.kind=='fire':
				attack=true
				aim=player.pos+pad.delta*3 if pad.delta.length()>10 else null
		if skill: aim=skill_target
		send({dx=move.x,dy=move.y,x=aim.x if aim!=null else 0,y=aim.y if aim!=null else 0,attack=attack,manual=aim!=null,skill=skill,evade=evade,tap=tap,auto=auto})
		skill=false
		evade=false
		tap=false
	elif state.phase=='result': auto=false
	if not room:
		var before=state.phase
		game.tick()
		state=game.state
		if before!=state.phase: reset_input()
	if state.phase=='fight':
		if player.fire>last_fire: tone(85 if player.slam else (150 if player.role=='Warden' else 450))
		if player.hp<last_hp: tone(100)
		last_fire=player.fire
		last_hp=player.hp
		for item in state.events:
			if item.id>last_effect and item.kind=='loot': tone(1150)
			last_effect=max(last_effect,item.id)

func _process(delta):
	if room and show_net:
		net_text='RTT %d ms   jitter %d ms   buffer %d ms   age %d ms   corrections %d'%[timeline.rtt,timeline.jitter,timeline.delay/0.06,Time.get_ticks_msec()-received,timeline.corrections]
	predicted={}
	if not status and state.get('phase')=='fight' and not paused:
		if room:
			positions=timeline.interpolate()
			if not watching and local and not auto and player.hp:
				predicted=local
				correction*=exp(-22.0*delta)
				positions[player.id]=local.pos+correction
			queue_redraw()
			return
		var visible={}
		for unit in state.heroes+state.enemies:
			var target=unit.pos
			var prior=positions.get(unit.id,target)
			var speed=80 if unit.id==player.id else 26
			visible[unit.id]=target if prior.distance_to(target)>120 else prior.lerp(target,1-exp(-delta*speed))
		positions=visible
	else: positions.clear()
	queue_redraw()

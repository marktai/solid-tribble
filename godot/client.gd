extends 'res://view.gd'

const Snapshots=preload('res://snapshots.gd')
var resyncing=false

var game=Run.new()
var socket:WebSocketPeer
var room=''
var endpoint=''
var token=''
var sequence=0
var retry_at=0
var received=0
var pending=[]
var local={}
var stick={}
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
		room=JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''")
		endpoint=JavaScriptBridge.eval("new URL('play',location.href).href.replace(/^http/,'ws')")
		if room:
			token=JavaScriptBridge.eval("sessionStorage.getItem('emberfall:'+location.search)||''")
	else:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with('--room='): room=arg.trim_prefix('--room=')
			if arg.begins_with('--url='): endpoint=arg.trim_prefix('--url=')
	if room: connect_room()
	else:
		player=game.join()
		state=game.state

func connect_room():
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
				socket.send_text(JSON.stringify({version=Snapshots.VERSION,room=room,token=token}))
				status='Loading room…'
			var updated=false
			while socket.get_available_packet_count()>0:
				var packet=socket.get_packet()
				if socket.was_string_packet():
					var welcome=JSON.parse_string(packet.get_string_from_utf8())
					player={id=int(welcome.id)}
					token=welcome.token
					if OS.has_feature('web'): JavaScriptBridge.eval("sessionStorage.setItem('emberfall:'+location.search,"+JSON.stringify(token)+")")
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
				updated=true
			if updated: reconcile()

func reconcile():
	for hero in state.heroes:
		if hero.id==player.id: player=hero
	sequence=max(sequence,player.seq)
	status=''
	received=Time.get_ticks_msec()
	while pending and pending[0].seq<=player.seq:
		ack=received-pending.pop_front().sent
	local=player.duplicate()
	if state.phase=='fight' and not auto:
		for msg in pending: predict(msg)

func predict(msg):
	if not local or not local.hp: return
	local.dodge=max(0,local.dodge-1)
	var move=Vector2(msg.dx,msg.dy).normalized()
	if msg.manual: local.dir=local.pos.angle_to_point(Vector2(msg.x,msg.y))
	Run.move_hero(local,move,msg.evade)
	if not local.dash:
		for other in state.heroes+state.enemies:
			if other.id!=local.id and other.hp>0 and not other.get('dash',0): Run.separate(local,other,true)

func send(msg):
	var movement=msg.has('dx')
	if room and movement:
		var idle=auto or (not msg.dx and not msg.dy and not msg.get('attack',false) and not msg.get('manual',false) and not msg.get('skill',false) and not msg.get('evade',false))
		if idle and last_idle and idle_ticks<5:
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
		var packet=Snapshots.input_packet(msg)
		if socket.put_packet(packet)!=OK: return
		if not auto and pending.size()<24:
			msg=Snapshots.read_input(packet)
			msg.sent=Time.get_ticks_msec()
			pending.append(msg)
			predict(msg)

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
	tone(580)
	match action:
		'host':
			var code=Crypto.new().generate_random_bytes(12).hex_encode()
			JavaScriptBridge.eval("location.search='?room="+code+"'")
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
				JavaScriptBridge.eval("sessionStorage.removeItem('emberfall:'+location.search); location.replace(location.pathname)")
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
	var fighting=not status and state.get('phase')=='fight' and not paused
	if input is InputEventKey and input.pressed and not input.echo:
		if input.keycode==KEY_ESCAPE and state.get('phase')!='lobby' and not status: activate('menu')
		if not fighting: return
		if input.keycode==KEY_SPACE: evade=true
		if input.keycode==KEY_Q:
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
		touch=true
		if input.pressed:
			if click(input.position) or not fighting: return
			var kind='move' if input.position.x<480 else 'fire'
			if input.position.distance_to(SKILL)<45: kind='skill'
			if input.position.distance_to(DODGE)<45: kind='dodge'
			stick[input.index]={kind=kind,start=input.position,delta=Vector2.ZERO,drag=false}
			if kind=='dodge': evade=true
			if kind=='fire': tap=true
		elif stick.has(input.index):
			var pad=stick[input.index]
			if pad.kind=='skill':
				skill=not input.canceled and (not pad.drag or pad.delta.length()>10)
				skill_target=preview
				preview=null
			stick.erase(input.index)
	if input is InputEventScreenDrag and stick.has(input.index):
		var pad=stick[input.index]
		pad.delta=input.position-pad.start
		if pad.delta.length()>10: pad.drag=true
		if pad.kind=='skill': preview=player.pos+pad.delta*3 if pad.delta.length()>10 else null

func _physics_process(_delta):
	if room: network()
	if status or not player or paused: return
	if state.phase=='fight':
		var move=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
		var focus=Input.is_key_pressed(KEY_F)
		var attack=firing or tap or focus
		var aim=null if focus or pointer==null else pointer+camera
		for pad in stick.values():
			if pad.kind=='move' and pad.delta.length()>5: move=pad.delta.normalized()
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
		if player.fire>last_fire: tone(150 if player.role=='Warden' else 450)
		if player.hp<last_hp: tone(100)
		last_fire=player.fire
		last_hp=player.hp
		for item in state.events:
			if item.id>last_effect and item.kind=='loot': tone(1150)
			last_effect=max(last_effect,item.id)

func _process(delta):
	if not status and state.get('phase')=='fight' and not paused:
		var visible={}
		for unit in state.heroes+state.enemies:
			var target=local.pos if room and unit.id==player.id and not auto and local and local.has('pos') else unit.pos
			var prior=positions.get(unit.id,target)
			var speed=80 if unit.id==player.id else 26
			visible[unit.id]=target if prior.distance_to(target)>120 else prior.lerp(target,1-exp(-delta*speed))
		positions=visible
	else: positions.clear()
	queue_redraw()

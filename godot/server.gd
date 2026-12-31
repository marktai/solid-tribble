extends Node

var metrics=preload('res://metrics.gd').new()

const Run=preload('res://run.gd')
const Snapshots=preload('res://snapshots.gd')
var listener=TCPServer.new()
var rooms={}
var names=preload('res://room_names.gd').new()
var clients=[]
var room_code=RegEx.new()
var max_rooms=4

func _ready():
	room_code.compile('^[a-zA-Z0-9-]{1,48}$')
	var port=int(OS.get_environment('PORT')) if OS.has_environment('PORT') else 9101
	var host=OS.get_environment('HOST') if OS.has_environment('HOST') else '127.0.0.1'
	if OS.has_environment('MAX_ROOMS'): max_rooms=clampi(int(OS.get_environment('MAX_ROOMS')),1,32)
	var status=listener.listen(port,host)
	if status!=OK:
		push_error(error_string(status))
		get_tree().quit(1)
	else: print('Emberfall Godot listening on ',host,':',port,' at ',Engine.physics_ticks_per_second,' Hz')

func connect_player(client,msg):
	var code=msg.get('room','')
	if msg.get('version')!=Snapshots.VERSION or not code is String or not room_code.search(code): return 'Invalid room or version'
	var watching=msg.get('watch')==true
	if msg.get('create')==true and not watching: code=names.generate(rooms)
	var alias=code
	if not rooms.has(code):
		for existing in rooms:
			if rooms[existing].alias==code:
				code=existing
				break
	if not rooms.has(code):
		if watching: return 'Game ended'
		if not names.valid(code): code=names.generate(rooms)
		if rooms.size()>=max_rooms: return 'Server full'
		rooms[code]={public_code=code,alias=alias,watchers=[],game=Run.new(),slots=[],baseline={}}
		rooms[code].game.online=true
	var room=rooms[code]
	if watching:
		if room.watchers.size()>=4: return 'Spectator seats full'
		client.slot={socket=client.socket,last_sent=-1,watch=true}
		client.game=room.game
		client.watching=room
		room.watchers.append(client.slot)
		client.socket.send_text(JSON.stringify({watch=true,room=code}))
		return ''
	var slot=null
	for member in room.slots:
		if member.token==msg.get('token',''):
			slot=member
			if slot.socket: slot.socket.close(1008,'Session moved')
			break
	if slot==null:
		var hero=room.game.join()
		if not hero: return 'Party full or already playing'
		slot={hero=hero}
		room.slots.append(slot)
	slot.socket=client.socket
	slot.last_sent=-1
	slot.token=Crypto.new().generate_random_bytes(24).hex_encode()
	slot.hero.offline=false
	slot.hero.input={}
	client.slot=slot
	client.game=room.game
	client.socket.send_text(JSON.stringify({room=code,id=slot.hero.id,token=slot.token}))
	return ''

func disconnect_player(client):
	clients.erase(client)
	if client.has('watching'):
		client.watching.watchers.erase(client.slot)
		return
	if client.slot==null or client.slot.socket!=client.socket: return
	var slot=client.slot
	slot.socket=null
	slot.hero.offline=true
	slot.hero.input={}
	slot.hero.auto=false
	if client.game.state.phase=='lobby': slot.hero.ready=false
	slot.expiry=Time.get_ticks_msec()+(0 if client.socket.get_close_code()==4001 else 30000)

func poll_client(client):
	var socket=client.socket
	socket.poll()
	if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		disconnect_player(client)
		return
	if client.slot==null and Time.get_ticks_msec()>client.timeout:
		socket.close(1008,'Join timed out')
		clients.erase(client)
		return
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	for packet in mini(8,socket.get_available_packet_count()):
		var data=socket.get_packet()
		if client.has('watching'):
			if socket.was_string_packet() and data.size()<64:
				var request=JSON.parse_string(data.get_string_from_utf8())
				if request is Dictionary and request.get('resync')==true: client.slot.last_sent=-1
			continue
		if data.size()>1024:
			socket.close(1008,'Invalid command')
			return
		if not socket.was_string_packet():
			if client.slot!=null and client.slot.socket==socket and client.game.state.phase=='fight':
				var input=Snapshots.read_input(data)
				if input: client.game.command(client.slot.hero,input)
			continue
		var msg=JSON.parse_string(data.get_string_from_utf8())
		if not msg is Dictionary: continue
		if client.slot==null:
			var reason=connect_player(client,msg)
			if reason:
				socket.close(1008,reason)
				return
		elif client.slot.socket==socket:
			if msg.has('ping'):
				var now=Time.get_ticks_msec()
				if now>=client.get('sync_after',0) and msg.ping is float:
					client.sync_after=now+500
					socket.send_text(JSON.stringify({pong=msg.ping,tick=client.game.state.tick}))
			elif msg.get('resync')==true: client.slot.last_sent=-1
			elif client.game.state.phase!='fight': client.game.command(client.slot.hero,msg)

func broadcast(room,state):
	var current={}
	var previous=room.baseline
	var refresh=not previous or previous.phase!=state.phase or state.tick%120==0
	var full=PackedByteArray()
	var changes=PackedByteArray()
	for slot in room.slots+room.watchers:
		var socket=slot.socket
		if not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN or socket.get_current_outbound_buffered_amount()>=32768: continue
		if not current: current=Snapshots.capture(state)
		var needs_full=refresh or slot.last_sent!=previous.tick
		if needs_full and full.is_empty(): full=Snapshots.encode(current)
		if not needs_full and changes.is_empty(): changes=Snapshots.delta(previous,current)
		if socket.put_packet(full if needs_full else changes)==OK: slot.last_sent=current.tick
	room.baseline=current

func _physics_process(_delta):
	var started=Time.get_ticks_usec()
	if listener.is_connection_available():
		var stream=listener.take_connection()
		if clients.size()<max_rooms*8+8:
			stream.set_no_delay(true)
			var socket=WebSocketPeer.new()
			socket.inbound_buffer_size=16384
			socket.outbound_buffer_size=262144
			socket.heartbeat_interval=5.0
			if socket.accept_stream(stream)==OK: clients.append({socket=socket,slot=null,timeout=Time.get_ticks_msec()+8000})
	for client in clients.duplicate(): poll_client(client)
	for code in rooms.keys():
		var room=rooms[code]
		var state=room.game.state
		for slot in room.slots.duplicate():
			if slot.socket or slot.expiry>Time.get_ticks_msec(): continue
			room.slots.erase(slot)
			if state.phase in ['lobby','result']: state.heroes.erase(slot.hero)
			else:
				slot.hero.bot=true
				slot.hero.offline=false
		if not room.slots:
			for viewer in room.watchers: viewer.socket.close(1008,'Game ended')
			rooms.erase(code)
			continue
		room.game.tick()
		state=room.game.state
		if state.tick%(2 if state.phase=='fight' else 6)!=0: continue
		broadcast(room,state)
	metrics.record(started,rooms,max_rooms)

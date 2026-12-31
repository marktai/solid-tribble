extends SceneTree

const Run=preload('res://run.gd')
const Snapshots=preload('res://snapshots.gd')

func check_controls():
	for flags in 64:
		var msg={seq=1000+flags,dx=-0.6,dy=0.8,x=123.25,y=456.5}
		for index in Snapshots.BUTTONS.size(): msg[Snapshots.BUTTONS[index]]=bool(flags&(1<<index))
		var packet=Snapshots.input_packet(msg)
		var decoded=Snapshots.read_input(packet)
		if decoded.seq!=msg.seq or decoded.x!=(msg.x if msg.manual else 0) or decoded.y!=(msg.y if msg.manual else 0): return false
		if Vector2(decoded.dx,decoded.dy).normalized().distance_to(Vector2(msg.dx,msg.dy))>0.01: return false
		for key in Snapshots.BUTTONS:
			if decoded[key]!=msg[key]: return false
		if Snapshots.read_input(packet.slice(0,-1)): return false
	return true

func _init():
	if not check_controls():
		push_error('Input codec failed')
		quit(1)
		return
	var game=Run.new(777)
	var hero=game.join()
	game.command(hero,{seq=1,bots=3,rush='--rush' in OS.get_cmdline_user_args(),ready=true})
	hero.auto=true
	var previous={}
	var client={}
	var full_bytes=0
	var wire_bytes=0
	var frames=0
	var encode_us=[]
	var decode_us=[]
	var tick_us=[]
	var roster={}
	var lagging={}
	var campaign='--campaign' in OS.get_cmdline_user_args()
	for step in (140000 if campaign else 12000):
		var started=Time.get_ticks_usec()
		game.tick()
		var state=game.state
		if state.tick%(2 if state.phase=='fight' else 6)!=0: continue
		var capturing=Time.get_ticks_usec()
		var current=Snapshots.capture(state)
		var keyframe=not previous or previous.phase!=state.phase or state.tick%120==0
		var packet=Snapshots.encode(current) if keyframe else Snapshots.delta(previous,current)
		var encoded=Time.get_ticks_usec()
		client=Snapshots.decode(packet,client)
		decode_us.append(Time.get_ticks_usec()-encoded)
		encode_us.append(encoded-capturing)
		tick_us.append(encoded-started)
		for enemy in current.enemies: roster[enemy.type]=true
		var full=packet if keyframe else Snapshots.encode(current)
		if frames==19: lagging=client
		if frames==21:
			if Snapshots.decode(packet,lagging) or Snapshots.decode(full,lagging)!=client:
				push_error('Dropped-frame recovery failed')
				quit(1)
				return
		if frames==20 and Snapshots.decode(packet,{}):
			push_error('Invalid baseline accepted')
			quit(1)
			return
		if client!=Snapshots.decode(full,{}):
			for key in current:
				if client.get(key)!=current[key]: print('mismatch ',key)
			push_error('Divergence at tick '+str(state.tick))
			quit(1)
			return
		frames+=1
		full_bytes+=full.size()
		wire_bytes+=packet.size()
		previous=current
		if state.phase=='result': break
	print('Enemy types: ',roster.keys(),' · stage ',game.state.room)
	if campaign and (not game.state.won or not Run.MONSTERS.keys().all(func(kind): return roster.has(kind))):
		quit(1)
		return
	print('%d frames: %d bytes full, %d bytes delta, %.1f%% reduction'%[frames,full_bytes,wire_bytes,100.0*(1.0-float(wire_bytes)/full_bytes)])
	for samples in [encode_us,decode_us,tick_us]: samples.sort()
	var p95=floori(frames*0.95)
	print('p95 microseconds: capture+encode=%d, decode=%d, simulation+encode=%d'%[encode_us[p95],decode_us[p95],tick_us[p95]])
	quit()

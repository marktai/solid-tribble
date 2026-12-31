extends RefCounted

const CG='/sys/fs/cgroup/'
const MIB=1048576.0
var directory=OS.get_environment('METRICS_DIR')
var samples=[]
var last=0
var previous={}
var serial=0

func read(path):
	var file=FileAccess.open(path,FileAccess.READ)
	if not file: return ''
	return file.get_buffer(8192).get_string_from_utf8()

func field(data,key):
	for line in data.split('\n'):
		if line.begins_with(key+' '): return line.get_slice(' ',1).to_int()
	return 0

func resources():
	var unified=FileAccess.file_exists(CG+'memory.current')
	var cpu=field(read(CG+'cpu.stat'),'usage_usec')*1000 if unified else read(CG+'cpuacct/cpuacct.usage').to_int()
	var memory=read(CG+('memory.current' if unified else 'memory/memory.usage_in_bytes')).to_int()
	var limit=read(CG+('memory.max' if unified else 'memory/memory.limit_in_bytes')).to_int()
	var inactive=field(read(CG+('memory.stat' if unified else 'memory/memory.stat')),'inactive_file' if unified else 'total_inactive_file')
	var counters={cpu=cpu,rx=0,tx=0,memory=maxi(0,memory-inactive)/MIB,limit=limit/MIB}
	for line in read('/proc/net/dev').split('\n'):
		if not ':' in line or line.get_slice(':',0).strip_edges()=='lo': continue
		var columns=line.get_slice(':',1).split(' ',false)
		if columns.size()>=9:
			counters.rx+=columns[0].to_int()
			counters.tx+=columns[8].to_int()
	return counters

func room_summary(room):
	if not room.has('public_number'):
		serial+=1
		room.public_number=serial
	var state=room.game.state
	var party=[]
	for hero in state.heroes:
		party.append({role=hero.role,hp=hero.hp,max=hero.max,mode='AI' if hero.bot else ('Offline' if hero.offline else ('Auto' if hero.auto else 'Player'))})
	return {code=room.public_code,watchers=room.watchers.size(),number=room.public_number,phase=state.phase,stage=state.room,route=state.route,seconds=int(state.clock/60.0),kills=state.kills,enemies=state.enemies.size(),loot=state.claimed,party=party,won=state.won}

func record(start,rooms,capacity):
	if not directory: return
	var now=Time.get_ticks_usec()
	samples.append(now-start)
	if now-last<2000000: return
	var counters=resources()
	var elapsed=(now-last)/1000000.0
	last=now
	samples.sort()
	var data={timestamp=int(Time.get_unix_time_from_system()),uptime=int(now/1000000.0),capacity=capacity,rooms=[],memory=counters.memory,limit=counters.limit,hz=samples.size()/elapsed,p95=samples[floori(samples.size()*0.95)]/1000.0}
	samples.clear()
	for room in rooms.values(): data.rooms.append(room_summary(room))
	if previous:
		data.cpu=(counters.cpu-previous.cpu)/elapsed/10000000.0
		data.rx=(counters.rx-previous.rx)*8/elapsed/1000000.0
		data.tx=(counters.tx-previous.tx)*8/elapsed/1000000.0
	previous=counters
	var path=directory.path_join('status.json')
	var file=FileAccess.open(path+'.tmp',FileAccess.WRITE)
	if not file: return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(path+'.tmp',path)

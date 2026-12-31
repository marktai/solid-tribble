extends RefCounted

const TICKS_PER_MS=0.06
var frames=[]
var rtt=0.0
var jitter=0.0
var offset=0.0
var synced=false
var view_tick=0.0
var last_arrival=0
var delay=2.0
var corrections=0

func synchronize(sent,server_tick):
	var now=Time.get_ticks_msec()
	var duration=now-sent
	if duration<0 or duration>1000: return
	var sample=server_tick-(now-duration*0.5)*TICKS_PER_MS
	rtt=lerpf(rtt,duration,0.25) if synced else duration
	offset=lerpf(offset,sample,0.2) if synced and abs(offset-sample)<10 else sample
	synced=true

func record(snapshot):
	if snapshot.phase!='fight':
		frames.clear()
		return
	var now=Time.get_ticks_msec()
	if frames and now-last_arrival<300:
		var gap=(snapshot.tick-frames.back().tick)/TICKS_PER_MS
		jitter=lerpf(jitter,abs(now-last_arrival-gap),0.1)
		delay=clampf(2.0+jitter*TICKS_PER_MS*1.5,2.0,6.0)
	else:
		frames.clear()
		view_tick=snapshot.tick-delay
	last_arrival=now
	var points={}
	for unit in snapshot.heroes+snapshot.enemies: points[unit.id]=unit.pos
	frames.append({tick=snapshot.tick,points=points})
	if frames.size()>8: frames.pop_front()

func server_now():
	if synced: return Time.get_ticks_msec()*TICKS_PER_MS+offset
	return frames.back().tick if frames else 0

func interpolate():
	var result={}
	if not frames: return result
	var latest=frames.back().tick
	var sample=latest+(Time.get_ticks_msec()-last_arrival)*TICKS_PER_MS-delay
	view_tick=clampf(maxf(sample,view_tick),frames[0].tick,latest)
	while frames.size()>2 and frames[1].tick<=view_tick: frames.pop_front()
	var first=frames[0]
	var last=frames[1] if frames.size()>1 else first
	var weight=(view_tick-first.tick)/maxf(1,last.tick-first.tick)
	for id in last.points:
		var point=last.points[id]
		var start=first.points.get(id,point)
		result[id]=point if start.distance_squared_to(point)>14400 else start.lerp(point,weight)
	return result

extends RefCounted

const RAMP=76.0
const LIP=6.0
const LAYOUTS=[
	{},
	{cuts=[225,185,185,225],raised=false,cliffs=[[1300,150,450,750]]},
	{cuts=[250,0,250,0],raised=true,cliffs=[[465,150,450,750],[1335,150,450,750]]},
	{cuts=[310,310,310,310],raised=false,cliffs=[[410,150,680],[1390,150,680]]},
	{cuts=[0,275,0,275],raised=true,cliffs=[[480,150,450,750]]},
	{cuts=[210,210,210,210],raised=false,cliffs=[[370,150,540],[1430,150,540]]},
	{cuts=[320,0,0,320],raised=false,cliffs=[[525,150,450],[1275,150,740]]},
	{cuts=[0,0,260,260],raised=true,cliffs=[[590,150,385,660],[1210,150,525,765]]},
	{cuts=[240,240,0,0],raised=true,cliffs=[[620,150,695],[1180,150,695]]},
	{cuts=[290,290,290,290],raised=false,cliffs=[[455,150,450],[1345,150,450]]}
]

static func high(point,room):
	var layout=LAYOUTS[room]
	var raised=layout.raised
	for cliff in layout.cliffs:
		if point.x>=cliff[0]: raised=not raised
	return raised

static func perimeter(point,radius,room):
	var right=point.x>900
	var bottom=point.y>450
	var cut=LAYOUTS[room].cuts[(2 if bottom else 0)+int(right)]
	var inset=cut+radius*1.414214-(1800-point.x if right else point.x)-(900-point.y if bottom else point.y)
	if inset<=0: return point
	return point+Vector2(-1 if right else 1,-1 if bottom else 1)*inset*0.5

static func opening(cliff,height,radius):
	for index in range(1,cliff.size()):
		if absf(height-cliff[index])<=RAMP-radius: return index
	return 0

static func ground(point,radius,room,start=null):
	point=perimeter(point,radius,room)
	var margin=radius+LIP
	for cliff in LAYOUTS[room].cliffs:
		var offset=point.x-cliff[0]
		if absf(offset)>=margin: continue
		if start!=null and absf(start.x-cliff[0])<margin:
			var ramp=opening(cliff,start.y,radius)
			if ramp:
				point.y=clampf(point.y,cliff[ramp]-RAMP+radius,cliff[ramp]+RAMP-radius)
				continue
		if opening(cliff,point.y,radius): continue
		var side=offset if start==null else start.x-cliff[0]
		point.x=cliff[0]+(-margin if side<0 else margin)
	return point

static func clip(start,finish,radius,room):
	finish=perimeter(finish,radius,room)
	var margin=radius+LIP
	for cliff in LAYOUTS[room].cliffs:
		var delta=finish-start
		if is_zero_approx(delta.x):
			if absf(start.x-cliff[0])<margin: return ground(finish,radius,room,start)
			continue
		var side=signf(delta.x)
		var enter=maxf(0,(cliff[0]-side*margin-start.x)/delta.x)
		var leave=minf(1,(cliff[0]+side*margin-start.x)/delta.x)
		if enter>=leave: continue
		var entry=start+delta*enter
		var ramp=opening(cliff,entry.y,radius)
		if not ramp: return entry
		var edge=cliff[ramp]+signf(delta.y)*(RAMP-radius)
		if absf(start.y+delta.y*leave-cliff[ramp])>RAMP-radius:
			return start+delta*((edge-start.y)/delta.y)
	return finish

static func waypoint(start,goal,radius,room):
	var nearest=INF
	var result=goal
	for cliff in LAYOUTS[room].cliffs:
		var offset=cliff[0]-start.x
		if offset*(goal.x-cliff[0])<=0 or absf(offset)>=nearest: continue
		nearest=absf(offset)
		var crossing=lerpf(start.y,goal.y,offset/(goal.x-start.x))
		if opening(cliff,crossing,radius+10):
			result=goal
			continue
		var cost=INF
		for index in range(1,cliff.size()):
			var point=Vector2(cliff[0],cliff[index])
			var distance=start.distance_to(point)+point.distance_to(goal)
			if distance<cost:
				cost=distance
				result=point+Vector2(signf(offset)*(radius+12),0)
	return result

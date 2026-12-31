extends SceneTree

const Run=preload('res://run.gd')

func _init():
	var game=Run.new(42)
	var hero=game.join()
	var rush='--rush' in OS.get_cmdline_user_args()
	game.command(hero,JSON.parse_string(JSON.stringify({seq=1,bots=3,rush=rush,ready=true})))
	game.command(hero,JSON.parse_string(JSON.stringify({seq=2,vote=1,deadline=game.state.deadline})))
	print('Players: ',game.state.heroes.size(),' vote: ',hero.vote)
	if game.state.heroes.size()!=4 or hero.vote!=1:
		quit(1)
		return
	hero.auto=true
	var last=''
	var samples=0
	var population=0
	var peak=0
	for step in 140000:
		game.tick()
		if game.state.phase=='fight':
			samples+=1
			population+=game.state.enemies.size()
			peak=maxi(peak,game.state.enemies.size())
		if hero.offer:
			game.command(hero,JSON.parse_string(JSON.stringify({seq=hero.seq+1,phase=game.state.phase,deadline=game.state.deadline,pick=0})))
			if hero.offer and hero.seq>100:
				quit(1)
				return
		if last!=game.state.phase:
			if last=='fight':
				print('Stage %d: %.2f mean enemies, %d peak'%[game.state.room,float(population)/samples,peak])
				samples=0
				population=0
				peak=0
			last=game.state.phase
			print(game.state.room,' ',last,' ',game.state.clock,' ',game.state.kills)
		if last=='result': break
	print('Campaign ',game.state.won,' ',game.state.times,' ',game.state.team,' ',game.state.links)
	print('Challenges completed: ',game.state.completed,'/9' if rush else '/18')
	for member in game.state.heroes:
		print(member.role,' picked up ',member.pickups,' ',member.gear)
		if not member.pickups:
			quit(1)
			return
	quit(0 if game.state.won else 1)

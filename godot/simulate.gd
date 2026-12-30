extends SceneTree

const Run=preload('res://run.gd')

func _init():
	var game=Run.new(42)
	var hero=game.join()
	game.command(hero,JSON.parse_string(JSON.stringify({seq=1,bots=3,ready=true})))
	game.command(hero,JSON.parse_string(JSON.stringify({seq=2,vote=1,deadline=game.state.deadline})))
	print('Players: ',game.state.heroes.size(),' vote: ',hero.vote)
	if game.state.heroes.size()!=4 or hero.vote!=1:
		quit(1)
		return
	hero.auto=true
	var last=''
	for step in 140000:
		game.tick()
		if hero.offer:
			game.command(hero,JSON.parse_string(JSON.stringify({seq=hero.seq+1,phase=game.state.phase,deadline=game.state.deadline,pick=0})))
			if hero.offer and hero.seq>100:
				quit(1)
				return
		if last!=game.state.phase:
			last=game.state.phase
			print(game.state.room,' ',last,' ',game.state.clock,' ',game.state.kills)
		if last=='result': break
	print('Campaign ',game.state.won,' ',game.state.times,' ',game.state.team,' ',game.state.links)
	for member in game.state.heroes:
		print(member.role,' picked up ',member.pickups,' ',member.gear)
		if not member.pickups:
			quit(1)
			return
	quit(0 if game.state.won else 1)

const Game = (() => {
  const tickRate=60,stepMs=1000/tickRate
  const frames=count=>count*tickRate/30
  const travelPerTick=distance=>distance/frames(1)
  const projectileStep=shot=>travelPerTick(shot.mage?15:21)
  const world={width:1800,height:900}
  const roles={
    Ranger:{skill:'Arrow fan',description:'Rapid arrows and a wide volley.',hit:11,rate:8,cd:90,talents:['Volley','Longshot','Twinshot','Quiver','Pinning']},
    Mage:{skill:'Fire wall',description:'Firebolts and a burning wall.',hit:17,rate:13,cd:135,talents:['Combustion','Inferno','Kindle','Flashover','Embers','Supernova']},
    Warden:{skill:'Aegis',description:'Melee hammer sweeps and a shielding blast.',hit:34,rate:15,cd:132,talents:['Bastion','Titan','Aftershock','Bulwark','Momentum'],reach:100,halfArc:Math.PI*5/12},
    Druid:{skill:'Wild bloom',description:'Thorns and healing roots that trap foes.',hit:13,rate:10,cd:150,talents:['Grove','Canopy','Barbs','Regrowth','Bramble']}
  }
  const pairs={Firelink:['Mage','Ranger'],Shatter:['Ranger','Warden'],Briarshot:['Ranger','Druid'],Forge:['Warden','Mage'],Wildfire:['Druid','Mage'],Renewal:['Druid','Warden']}
  const choruses=['Overdrive','Lifeline','Thunderclap']
  const treasure={
    Blitz:'50% faster basic attacks for 10s',
    Nectar:'Heal 25 HP',Crystal:'Refresh skills & dodge',Halo:'3s of protection',
    Ruby:'+4 max HP for the run',Relic:'+3% direct damage for the run',Phoenix:'Revive fallen allies at 50% HP'
  }
  const routes={
    Hollow:{icon:'✚',threat:'Imp swarms',foe:'Imp',prize:'Heal 10 extra HP every 30s'},
    Vault:{icon:'◆',threat:'Fast Wisp packs',foe:'Wisp',prize:'+2 chests and faster spawns'},
    Quarry:{icon:'⬟',threat:'Armored Brutes',foe:'Brute',prize:'+8 max HP at 1:00'},
    Spire:{icon:'✦',threat:'Eyes & meteor rain',foe:'Eye',hazard:'rain',prize:'+6% damage at 1:00'},
    Rift:{icon:'✕',threat:'Wisps & crossing fire',foe:'Wisp',hazard:'cross',prize:'+9% damage at 1:00'},
    Shrine:{icon:'☾',threat:'Eye sentries',foe:'Eye',prize:'Revive once this stage'}
  }
  const assaultTicks=120*tickRate
  function mapFor(seed){
    const rng={route:seed^7309}
    return rooms.map(()=>{
      const pool=Object.keys(routes)
      return Array.from({length:3},()=>pool.splice(Math.floor(random(rng,'route')*pool.length),1)[0])
    })
  }
  function lanes(state){
    const last=state.path.at(-1)??1
    return [0,1,2].filter(lane=>Math.abs(lane-last)<=1)
  }
  function travel(state){
    state.phase='route';state.deadline=state.tick+frames(750)
    for(const hero of state.heroes)hero.vote=null
  }
  function settle(state){
    const voters=state.heroes.filter(hero=>!hero.bot&&!hero.disconnected)
    if(!voters.length&&state.tick<state.deadline)return
    for(const hero of voters){
      if(hero.vote===null&&hero.auto&&state.deadline-state.tick<22*tickRate)hero.vote=1
    }
    if(voters.some(hero=>hero.vote===null)&&state.tick<state.deadline)return
    const votes=voters.map(hero=>hero.vote).filter(vote=>vote!==null)
    const tally=lane=>votes.filter(vote=>vote===lane).length
    const options=lanes(state)
    const best=Math.max(...options.map(tally))
    const winner=[...votes,1].find(lane=>tally(lane)===best)
    state.path.push(winner);state.route=state.map[state.room][winner]
    begin(state)
  }
  const rooms=[
    {name:'The Pass',pack:['Imp'],count:4,hint:'Keep moving when the red circles appear.'},
    {name:'Lantern Wood',pack:['Eye','Imp','Imp'],count:5,hint:'Eyes can strike from across the arena.'},
    {name:'The Gatekeeper',boss:'Golem',hp:720,pack:['Imp'],hint:'Dodge its ring of falling stones.'},
    {name:'Glass Marsh',pack:['Wisp','Imp','Eye'],count:5,hint:'Wisps chase quickly. Kite them in a circle.'},
    {name:'Moonwell',pack:['Eye','Wisp'],count:6,hazard:'rain',hint:'Watch for falling stars.'},
    {name:'The Oracle',boss:'Oracle',hp:1150,pack:['Wisp'],hint:'Sidestep its lines of starlight.'},
    {name:'Coalworks',pack:['Brute','Imp','Wisp'],count:6,hazard:'rain',hint:'Brutes hit hard. Keep your distance.'},
    {name:'Cinder Gate',pack:['Eye','Brute','Wisp','Imp'],count:7,hazard:'cross',hint:'Move diagonally out of the fire lanes.'},
    {name:'The Ash King',boss:'King',hp:1950,pack:['Imp','Eye'],hint:'Save a dodge for the King’s second phase.'}
  ]
  const gifts = {
    Overdrive:'Everyone deals 50% more direct damage for 4 seconds.',
    Lifeline:'Heal every living hero for 12 HP and shield them for 1 second.',
    Thunderclap:'Strike all enemies for 36 damage and root non-bosses for 2 seconds.',
    Power:'Deal 35% more direct damage.',
    Tempo:'Fire basic attacks 25% faster.',
    Heart:'Gain 40 maximum health and heal 40.',
    Blink:'Halve your dodge cooldown.',
    Combustion:'Hits on your burns can explode: 20% for you, 60% for allies. Once per second.',
    Inferno:'Fire walls last twice as long.',
    Volley:'Fire two more arrows per fan.',
    Bastion:'Aegis reaches 260 units and shields allies for twice as long.',
    Grove:'Wild bloom heals twice as much and roots for three seconds.',
    Longshot:'Arrows traveling at least 240 units deal 65% more damage.',
    Twinshot:'Every third basic shot fires a second arrow for 80% damage.',
    Quiver:'Dodging cuts 1 second off Arrow fan’s cooldown.',
    Pinning:'Fan arrows root non-boss enemies for 1.5 seconds.',
    Kindle:'Every firebolt ignites its target for 2 seconds.',
    Flashover:'Casting Fire wall blasts enemies within 125 units for 45 damage.',
    Embers:'Your burns tick for 9 damage instead of 5.',
    Supernova:'Firebolts hitting burning targets splash 14 damage onto nearby enemies.',
    Titan:'Increase hammer reach from 100 to 140 units.',
    Aftershock:'Every third hammer swing creates a 36-damage shockwave around you.',
    Bulwark:'Aegis also heals everyone it shields for 12 HP.',
    Momentum:'Dodging readies your hammer and doubles the next swing’s damage.',
    Canopy:'Expand Wild bloom’s radius from 145 to 220 units.',
    Barbs:'Thorns deal 60% more damage to enemies marked by Wild bloom.',
    Regrowth:'Every fifth thorn hit restores 6 HP to the most injured living hero.',
    Bramble:'Thorns splash 10 damage onto other enemies within 100 units.',
    Haste:'Move 22% faster.',
    Focus:'Reduce skill cooldown by 30%.',
    Execution:'Deal 60% more direct damage below 35% enemy health.',
    Spark:'Every fourth basic attack deals double damage.',
    Reprisal:'Your dodge damages nearby enemies.',
    Siphon:'Recover 2 HP on every sixth direct hit.',
    Frost:'Direct hits slow non-boss enemies by 35%.',
    Firelink:'Allied arrows passing through a fire wall ignite and deal double damage.',
    Shatter:'A hammer hit primes a foe for 3s. An arrow detonates the mark for 35 area damage.',
    Briarshot:'Arrow hits on bloom-marked enemies fire a 28-damage burst and extend roots. Once per second per foe.',
    Forge:'Hammer strikes on burning enemies deal 30 area damage and spread the burn. Once per second per foe.',
    Wildfire:'Firebolts on bloom marks or blooms on burning foes erupt for 45 area damage. Once per second per foe.',
    Renewal:'Shield a Druid with Aegis or heal a Warden with Bloom to heal the whole party for 12. Once every 4s.',
    Rally:'Everyone attacks 25% faster.',
    Concord:'Everyone recharges their skill 20% faster.',
    Sanctuary:'Everyone gains 35 maximum health and heals fully.',
    Fury:'Everyone deals 25% more direct damage.'
  }
  const clamp = (value,min,max)=>Math.max(min,Math.min(max,value))
  const dist = (first,second)=>Math.hypot(first.x-second.x,first.y-second.y)
  const angle = (from,to)=>Math.atan2(to.y-from.y,to.x-from.x)
  const offset = (point,dir,length)=>({x:point.x+Math.cos(dir)*length,y:point.y+Math.sin(dir)*length})
  function bound(point,margin=0){
    point.x=clamp(point.x,25+margin,world.width-25-margin)
    point.y=clamp(point.y,25+margin,world.height-25-margin)
    return point
  }
  function random(state,key){
    state[key]=(Math.imul(state[key],1664525)+1013904223)>>>0
    return state[key]/4294967296
  }
  function newRun(seed=Date.now()>>>0){
    return {phase:'lobby',seed,wave:seed,loot:seed^347,roll:seed^983,tick:0,room:0,serial:0,
      heroes:[],enemies:[],shots:[],walls:[],zones:[],effects:[],numbers:[],kills:0,team:[],links:0,bots:1,
      fortune:seed^1397,placement:seed^8841,chests:[],opened:0,claimed:0,relics:0,chorus:'',chains:0,boost:0,
      map:mapFor(seed),path:[],route:'',times:[]}
  }
  function join(state,bot=false,role='Ranger'){
    if(state.phase!=='lobby'||state.heroes.length>=4)return
    const hero={id:++state.serial,role,bot,ready:bot,hp:100,max:100,items:[],damage:0,assists:0,procs:0,
      cd:0,dodge:0,fire:0,immune:0,combo:0,input:{},seq:0,offer:[],auto:false}
    state.heroes.push(hero)
    return hero
  }
  function begin(state){
    state.phase='fight'; state.room++; state.clock=0; state.batch=0
    state.finale=false;state.rescue=state.route==='Shrine';state.nextPack=0
    state.chorusReady=0;state.boost=0;state.banner=null
    state.blitz=0;state.chestInterval=(state.route==='Vault'?10:15)*tickRate
    state.nextChest=state.chestInterval;state.lastChest=0;state.chests=[]
    for(const key of ['shots','walls','zones','effects','enemies','numbers'])state[key]=[]
    state.heroes.forEach((hero,index)=>{
      hero.swing=0;hero.empowered=false;hero.thorns=0;hero.lastHit=-4*tickRate;hero.hurt=0;hero.pose=0
      Object.assign(hero,{x:world.width/2+(index-(state.heroes.length-1)/2)*60,y:world.height/2+35,cd:0,fire:0,dodge:0,immune:frames(20),combo:0,input:{},dash:0,offer:[],queuedDodge:0,queuedSkill:null,hits:0,attacks:0})
      hero.hp=Math.min(hero.max,Math.max(hero.hp,15)+28)
    })
    const initial=state.route==='Vault'?5:3
    for(let index=0;index<initial;index++)placeChest(state)
    spawn(state)
  }
  function spawn(state,finale=false){
    const room=rooms[state.room-1],boss=room.boss&&finale
    const tier=Math.min(3,Math.floor(state.clock/(30*tickRate)))
    const size=(room.count||5)+state.heroes.length-1
    const count=boss?1:state.finale&&!finale?state.heroes.length+1:finale?size+2:Math.min(16-state.enemies.length,size-1+Math.floor(tier/2))
    const pack=[...room.pack,routes[state.route].foe]
    if(tier>=1)pack.push('Eye')
    if(tier>=2)pack.push(state.room>3?'Brute':'Wisp')
    if(tier>=3)pack.push('Wisp')
    const alive=state.heroes.filter(hero=>hero.hp>0)
    const origin=alive[state.batch%alive.length]
    const start=random(state,'wave')*6.28
    for(let index=0;index<count;index++){
      const dir=start+index*2*Math.PI/count
      const type=boss?room.boss:pack[(index+state.batch)%pack.length]
      const elite=!boss&&finale&&index===0
      const max=boss?room.hp*(1+.8*(state.heroes.length-1)):(35+state.room*7)*(1+.34*(state.heroes.length-1))*(type==='Brute'?1.8:type==='Wisp'?.7:1)*(elite?4:1)
      const spot=boss?{x:world.width/2,y:world.height/2-145}:bound(offset(origin,dir,310+random(state,'wave')*155),30)
      if(dist(spot,origin)<210)Object.assign(spot,bound(offset(origin,dir+Math.PI,340),30))
      state.enemies.push({...spot,id:++state.serial,type,boss:!!boss,elite,max,hp:max,r:boss?31:elite?27:type==='Brute'?23:15,burn:{},cd:frames(28+index*4)})
    }
    state.batch++
    state.nextPack=state.clock+(14-tier)*tickRate
  }
  function cleared(state){
    state.times.push(Math.ceil(state.clock/tickRate))
    if(state.room===rooms.length){state.phase='result';state.won=true}
    else reward(state)
  }
  function offers(state,hero,team){
    const owned=team?state.team:hero.items
    const pool=(team?['Rally','Sanctuary','Fury','Concord']:['Power','Tempo','Heart','Blink','Haste','Focus','Execution','Spark','Reprisal','Siphon','Frost']).filter(item=>!owned.includes(item))
    const special=(team?Object.keys(pairs).filter(item=>pairs[item].every(role=>state.heroes.some(member=>member.role===role))):roles[hero.role].talents).filter(item=>!owned.includes(item))
    const draw=list=>list.splice(Math.floor(random(state,'loot')*list.length),1)[0]
    const choices=[]
    if(special.length)choices.push(draw(special))
    choices.push(draw(pool))
    choices.push(draw(special.length&&(team||random(state,'loot')<.6)?special:pool))
    if(choices.length<3)choices.push(draw(pool))
    return choices
  }
  function reward(state,phase='reward'){
    state.phase=phase; state.deadline=state.tick+frames(600)
    for(const hero of state.heroes)hero.offer=phase==='reward'?offers(state,hero,false):[]
    if(phase!=='reward'){
      const leader=state.heroes.find(member=>!member.bot&&!member.disconnected)||state.heroes[0]
      leader.offer=phase==='chorus'?[...choruses]:offers(state,leader,true)
    }
  }
  function pick(state,hero,index){
    const item=hero.offer[index]
    if(!item)return
    hero.offer=[]
    if(state.phase==='chorus')state.chorus=item
    else if(state.phase==='team')state.team.push(item)
    else hero.items.push(item)
    if(item==='Heart'){hero.hp+=40;hero.max+=40}
    if(item==='Sanctuary')for(const member of state.heroes){member.max+=35;member.hp=member.max}
    if(state.heroes.every(member=>!member.offer.length)){
      if(state.room===2&&state.heroes.length>1&&state.phase==='reward')reward(state,'chorus')
      else if(state.room%3===0&&state.phase==='reward')reward(state,'team')
      else travel(state)
    }
  }
  function command(state,hero,msg){
    if(!hero||!msg||!Number.isSafeInteger(msg.seq)||msg.seq<=hero.seq)return
    hero.seq=msg.seq
    if(state.phase==='lobby'){
      if(Object.keys(roles).includes(msg.role)&&!hero.ready)hero.role=msg.role
      if(hero===state.heroes[0]&&Number.isInteger(msg.bots))state.bots=clamp(msg.bots,0,4-state.heroes.length)
      if(typeof msg.ready==='boolean')hero.ready=msg.ready
      if(state.heroes.every(member=>member.ready)){
        for(let index=0;index<state.bots;index++)join(state,true,Object.keys(roles).find(role=>!state.heroes.some(member=>member.role===role)))
        travel(state)
      }
    }else if(state.phase==='route'){
      if(msg.deadline===state.deadline&&msg.phase==='route'&&lanes(state).includes(msg.vote))hero.vote=msg.vote
    }else if(state.phase==='result'){
      if(msg.reset&&hero===state.heroes[0]){
        const roster=state.heroes.filter(member=>!member.bot),bots=state.bots
        Object.assign(state,newRun(),{bots,serial:state.serial})
        for(const member of roster){
          const fresh=join(state,false,member.role)
          Object.assign(member,fresh,{id:member.id,seq:member.seq});state.heroes[state.heroes.length-1]=member
        }
      }
    }else if(state.phase!=='fight'){
      if(msg.deadline===state.deadline&&msg.phase===state.phase&&Number.isInteger(msg.pick))pick(state,hero,msg.pick)
    }else if([msg.dx,msg.dy,msg.x,msg.y].every(value=>Number.isFinite(value)&&Math.abs(value)<5000)){
      hero.auto=!!msg.auto
      const queued=hero.input.until>state.tick?hero.input:{}
      const aim=queued.skill?queued:msg
      hero.input={dx:msg.dx,dy:msg.dy,x:aim.x,y:aim.y,attack:!!msg.attack||!!queued.tap,tap:!!msg.tap||!!queued.tap,manual:!!aim.manual,
        skill:queued.skill||!!msg.skill,evade:queued.evade||!!msg.evade,until:state.tick+frames(8)}
    }
  }
  function nearest(source,list){return list.reduce((best,item)=>!best||dist(source,item)<dist(source,best)?item:best,null)}
  function ai(state,hero,target){
    const danger=state.zones.find(zone=>zone.time<=frames(hero.bot?8:12)&&dist(zone,hero)<zone.r+12)
    if(hero.role==='Warden'){
      const distance=dist(hero,target)
      const dir=danger?angle(danger,hero):angle(hero,target)
      const goal=offset(hero,dir,danger||distance>67?60:0)
      return {dx:goal.x-hero.x,dy:goal.y-hero.y,x:target.x,y:target.y,attack:true,skill:distance<155||!!danger,evade:!!danger&&danger.time<frames(9)&&!hero.immune}
    }
    const away=angle(danger||target,hero)
    const dir=danger?away:away+(dist(hero,target)<130?.55:dist(hero,target)>255?2.9:1.57)
    const goal=bound(offset(hero,dir,70),25)
    return {dx:goal.x-hero.x,dy:goal.y-hero.y,attack:!hero.bot||state.clock%(2*tickRate)<frames(45),skill:true,evade:!!danger&&danger.time<frames(9),x:target.x,y:target.y}
  }
  function effect(state,point,kind,radius){state.effects.push({x:point.x,y:point.y,kind,r:radius,time:frames(12),id:++state.serial})}
  function number(state,target,kind,value){
    const previous=state.numbers.find(entry=>entry.target===target.id&&entry.kind===kind&&entry.time>frames(16))
    if(previous){previous.value+=value;return}
    state.numbers.push({x:target.x,y:target.y,target:target.id,kind,value,time:frames(23)})
  }
  function hurt(owner,enemy,amount){
    owner.damage+=Math.min(Math.max(0,enemy.hp),amount);enemy.hp-=amount;enemy.flash=frames(3)
  }
  function heal(hero,amount){if(hero.hp>0)hero.hp=Math.min(hero.max,hero.hp+amount)}
  function burst(state,owner,center,name,radius,damage,source){
    if(state.preview)return
    for(const other of state.enemies){
      if(other.hp<=0||dist(center,other)>radius)continue
      if(other!==center||pairs[name])hurt(owner,other,damage)
      if(name==='Forge')other.burn[source]=frames(75)
    }
    if(pairs[name]){
      state.links++;state.heroes[source].assists++
    }
    effect(state,center,name,radius)
  }
  function link(state,owner,enemy,name,source,damage){
    if(!state.team.includes(name)||(enemy[name]||0)>state.tick)return
    enemy[name]=state.tick+frames(30)
    burst(state,owner,enemy,name,115,damage,source)
    if(name==='Briarshot'&&!enemy.boss)enemy.root=Math.max(enemy.root||0,frames(45))
  }
  function synergy(state,owner,enemy,index){
    const burning=Object.keys(enemy.burn)[0]
    if(owner.role==='Warden'){
      if(state.team.includes('Shatter')){enemy.mark=index;enemy.markUntil=state.tick+frames(90)}
      if(burning!==undefined)link(state,owner,enemy,'Forge',burning,30)
    }
    if(owner.role==='Ranger'&&enemy.markUntil>state.tick){
      burst(state,owner,enemy,'Shatter',115,35,enemy.mark);enemy.markUntil=0
    }
    if(enemy.bloomUntil>state.tick){
      if(owner.role==='Ranger')link(state,owner,enemy,'Briarshot',enemy.druid,28)
      if(owner.role==='Mage')link(state,owner,enemy,'Wildfire',enemy.druid,45)
    }
  }
  function hit(state,shot,enemy){
    const owner=state.heroes[shot.source]
    if(owner.hp>0)owner.lastHit=state.tick
    const execute=owner.items.includes('Execution')&&enemy.hp<enemy.max*.35
    const longshot=owner.items.includes('Longshot')&&dist(shot,shot.start)>=240
    const barbs=owner.items.includes('Barbs')&&enemy.bloomUntil>state.tick
    hurt(owner,enemy,shot.damage*(shot.lit?2:1)*(execute?1.6:1)*(longshot?1.65:1)*(barbs?1.6:1))
    if(shot.fan&&owner.items.includes('Pinning')&&!enemy.boss)enemy.root=Math.max(enemy.root||0,frames(45))
    if(owner.items.includes('Kindle'))enemy.burn[shot.source]=Math.max(enemy.burn[shot.source]||0,frames(60))
    if(owner.items.includes('Supernova')&&Object.keys(enemy.burn).length)burst(state,owner,enemy,'Supernova',100,14)
    if(owner.items.includes('Bramble'))burst(state,owner,enemy,'Bramble',100,10)
    if(owner.items.includes('Regrowth')&&++owner.thorns%5===0){
      const injured=state.heroes.filter(member=>member.hp>0).sort((first,second)=>first.hp/first.max-second.hp/second.max)
      if(injured.length)heal(injured[0],6)
    }
    synergy(state,owner,enemy,shot.source)
    if(owner.items.includes('Frost')&&!enemy.boss)enemy.slow=frames(45)
    if(owner.hp&&owner.items.includes('Siphon')&&++owner.hits%6===0)owner.hp=Math.min(owner.max,owner.hp+2)
    if(shot.lit){enemy.burn[shot.igniter]=frames(70);state.links++;state.heroes[shot.igniter].assists++}
    state.heroes.forEach((mage,index)=>{
      if(!enemy.burn[index]||mage.combo||!mage.items.includes('Combustion')||enemy.lastCast===shot.cast)return
      if(random(state,'roll')<(owner===mage?.2:.6)){
        mage.combo=tickRate;mage.procs++;if(owner!==mage){owner.assists++;state.links++}
        for(const other of state.enemies)if(dist(other,enemy)<96)hurt(mage,other,44)
        effect(state,enemy,'Combustion',96)
      }
    })
    enemy.lastCast=shot.cast
  }
  function pulse(state,hero,kind,center,radius){
    if(state.preview)return
    const bloom=kind==='Bloom',shield=kind==='Aegis'
    effect(state,center,kind,radius)
    for(const enemy of state.enemies)if(dist(enemy,center)<=radius+enemy.r){
      hurt(hero,enemy,shield?62:bloom?48:28)
      if(bloom){
        enemy.druid=state.heroes.indexOf(hero);enemy.bloomUntil=state.tick+frames(120)
        if(!enemy.boss)enemy.root=frames(hero.items.includes('Grove')?90:48)
        const burning=Object.keys(enemy.burn)[0]
        if(burning!==undefined)link(state,hero,enemy,'Wildfire',burning,45)
      }
    }
    for(const member of state.heroes)if(member.hp>0&&(member===hero||dist(member,center)<=radius)){
      if(shield){
        member.immune=Math.max(member.immune,frames(hero.items.includes('Bastion')?54:27))
        if(hero.items.includes('Bulwark'))heal(member,12)
      }
      if(bloom)heal(member,hero.items.includes('Grove')?18:9)
      if(state.team.includes('Renewal')&&(state.renewal||0)<=state.tick&&((shield&&member.role==='Druid')||(bloom&&member.role==='Warden'))){
        state.renewal=state.tick+frames(120);state.links++;member.assists++
        for(const ally of state.heroes)heal(ally,12)
        effect(state,center,'Renewal',radius)
      }
    }
  }
  const speed=hero=>travelPerTick(hero.items.includes('Haste')?7.3:6)
  const reach=hero=>hero.items.includes('Titan')?140:roles.Warden.reach
  const bloomRadius=hero=>hero.items.includes('Canopy')?220:145
  function act(state,hero,index){
    if(hero.swing)hero.swing--
    if(hero.pose)hero.pose--
    if(hero.hp<=0)return
    for(const key of ['cd','fire','immune','dodge','combo'])if(hero[key]>0)hero[key]--
    const target=nearest(hero,state.enemies)
    if(!target)return
    const input=hero.bot||hero.auto?ai(state,hero,target):hero.input.until>=state.tick?hero.input:{}
    const length=Math.hypot(input.dx||0,input.dy||0)||1
    hero.walk=!!(input.dx||input.dy)
    const aim=input.manual||hero.bot||hero.auto?input:target
    hero.dir=angle(hero,aim)
    if(input.evade&&hero.dodge<=frames(3))hero.queuedDodge=frames(3)+2
    if(hero.queuedDodge)hero.queuedDodge--
    if((input.evade||hero.queuedDodge)&&!hero.dodge){
      hero.queuedDodge=0
      hero.dodge=frames(hero.items.includes('Blink')?24:48);hero.immune=Math.max(frames(12),hero.immune);hero.dash=frames(5)
      hero.travel=input.dx||input.dy?Math.atan2(input.dy,input.dx):hero.dir
      if(hero.items.includes('Reprisal'))pulse(state,hero,'Reprisal',hero,125)
      if(hero.items.includes('Quiver'))hero.cd=Math.max(0,hero.cd-tickRate)
      if(hero.items.includes('Momentum')){hero.fire=0;hero.empowered=true}
    }
    if(hero.dash){Object.assign(hero,bound(offset(hero,hero.travel,travelPerTick(19))));hero.dash--}
    else {hero.x+=speed(hero)*(input.dx||0)/length;hero.y+=speed(hero)*(input.dy||0)/length;bound(hero)}
    const mage=hero.role==='Mage',kit=roles[hero.role]
    const damage=kit.hit*(hero.items.includes('Power')?1.35:1)*(state.team.includes('Fury')?1.25:1)*(1+state.relics*.03)*(state.boost>state.tick?1.5:1)
    function shoot(dir,cast,multiplier=1,fan=false){state.shots.push({...offset(hero,dir,5),start:{x:hero.x,y:hero.y},source:index,dir,damage:damage*multiplier,cast,time:frames(54),mage,role:hero.role,fan})}
    const melee=hero.role==='Warden'
    if(input.attack&&!hero.fire&&(!melee||input.manual||dist(hero,target)<=reach(hero)+(target.r||15))){
      hero.fire=frames(Math.round(kit.rate/(hero.items.includes('Tempo')?1.25:1)/(state.team.includes('Rally')?1.25:1)/(state.blitz>state.tick?1.5:1)))
      hero.attacks++
      if(!hero.casting||!hero.pose){hero.pose=frames(6);hero.casting=false}
      const multiplier=(hero.items.includes('Spark')&&hero.attacks%4===0?2:1)*(hero.empowered?2:1)
      hero.empowered=false
      const cast=++state.serial
      if(melee){
        hero.swing=frames(8);hero.swingDir=input.manual?hero.dir:angle(hero,target)
        if(!state.preview)for(const enemy of state.enemies){
          const distance=dist(hero,enemy)
          if(enemy.hp<=0||distance>reach(hero)+enemy.r)continue
          if(distance>enemy.r&&Math.cos(angle(hero,enemy)-hero.swingDir)<Math.cos(kit.halfArc))continue
          hit(state,{source:index,cast,damage:damage*multiplier},enemy)
        }
        if(hero.items.includes('Aftershock')&&hero.attacks%3===0)burst(state,hero,hero,'Aftershock',165,36)
      }else{
        shoot(hero.dir,cast,multiplier)
        if(hero.items.includes('Twinshot')&&hero.attacks%3===0)shoot(hero.dir+.035,++state.serial,multiplier*.8)
      }
    }
    if(input.skill&&hero.cd<=frames(3))hero.queuedSkill={x:aim.x,y:aim.y}
    if(hero.queuedSkill&&!hero.cd){
      const point=hero.queuedSkill
      hero.queuedSkill=null
      hero.pose=frames(10);hero.casting=true
      hero.dir=angle(hero,point)
      hero.cd=frames(Math.round(kit.cd*(hero.items.includes('Focus')?.7:1)/(state.team.includes('Concord')?1.2:1)))
      const center=bound(offset(hero,hero.dir,Math.min(320,dist(hero,point))))
      if(mage){
        state.walls.push({...center,dir:hero.dir,source:index,time:frames(hero.items.includes('Inferno')?180:90)})
        if(hero.items.includes('Flashover'))burst(state,hero,center,'Flashover',125,45)
      }else if(hero.role==='Warden'){
        pulse(state,hero,'Aegis',hero,hero.items.includes('Bastion')?260:185)
      }else if(hero.role==='Druid'){
        pulse(state,hero,'Bloom',center,bloomRadius(hero))
      }else{
        const spread=hero.items.includes('Volley')?4:3,cast=++state.serial
        for(let step=-spread;step<=spread;step++)shoot(hero.dir+step*.135,cast,1,true)
      }
    }
    hero.input.tap=hero.input.evade=hero.input.skill=false
  }
  function predict(state,hero,commands){
    const local={...hero,input:{},auto:false}
    const view={...state,shots:[],walls:[],preview:true}
    const source=state.heroes.indexOf(hero)
    for(const msg of commands){
      if(msg.seq<=hero.seq||msg.auto)continue
      view.tick++
      local.input={...msg,until:view.tick}
      act(view,local,source)
      if(!local.dash)for(const other of [...state.heroes,...state.enemies]){
        if(other!==hero&&other.hp>0&&!other.dash)separate(local,other,true)
      }
      for(const shot of view.shots){
        Object.assign(shot,offset(shot,shot.dir,projectileStep(shot)))
        shot.preview=true
      }
    }
    return {local,shots:view.shots,walls:view.walls}
  }
  function inside(point,wall){
    const along=(point.x-wall.x)*Math.cos(wall.dir)+(point.y-wall.y)*Math.sin(wall.dir)
    return Math.abs(along)<20&&dist(point,wall)<98
  }
  function separate(first,second,predicting=false){
    const radius=(first.r||16)+(second.r||16)
    if(Math.abs(first.x-second.x)>=radius||Math.abs(first.y-second.y)>=radius)return false
    const distance=dist(first,second),overlap=radius-distance
    if(overlap<=0)return false
    const dir=distance?angle(first,second):first.id<second.id?0:Math.PI
    const mass=unit=>unit.boss?5:unit.role==='Warden'||unit.type==='Brute'?2:1
    const share=mass(second)/(mass(first)+mass(second))
    Object.assign(first,bound(offset(first,dir,-overlap*share),first.r||0))
    if(predicting)return
    Object.assign(second,bound(offset(second,dir,overlap*(1-share)),second.r||0))
    return overlap>.01
  }
  function collide(units){
    for(let pass=0;pass<10;pass++){
      let adjusted=false
      for(let index=0;index<units.length;index++){
        for(let next=index+1;next<units.length;next++)if(separate(units[index],units[next]))adjusted=true
      }
      if(!adjusted)break
    }
  }
  const dropTicks=frames(9),pickupRadius=21
  function placeChest(state){
    for(let attempt=0;attempt<32;attempt++){
      const spot={x:95+random(state,'placement')*(world.width-190),y:95+random(state,'placement')*(world.height-190)}
      if(state.heroes.some(hero=>hero.hp>0&&dist(hero,spot)<125))continue
      if(state.chests.some(chest=>dist(chest,spot)<95||chest.drop&&dist(chest.drop,spot)<85))continue
      if(state.zones.some(zone=>dist(zone,spot)<zone.r+25))continue
      state.chests.push({...spot,opened:0,born:state.clock?state.tick:0})
      return true
    }
    return false
  }
  function supply(state,kills){
    state.nextChest=Math.max(state.lastChest+6*tickRate,state.nextChest-kills*tickRate/2)
    if(state.clock<state.nextChest||!placeChest(state))return
    state.lastChest=state.clock;state.nextChest=state.clock+state.chestInterval
  }
  function openChest(state,chest,opener,living){
    const pool=['Nectar','Crystal','Halo','Ruby','Relic','Blitz','Blitz']
    if(living.length<state.heroes.length)pool.push('Phoenix','Phoenix')
    if(living.every(hero=>hero.hp===hero.max))pool.shift()
    if(living.every(hero=>!hero.cd&&!hero.dodge))pool.splice(pool.indexOf('Crystal'),1)
    chest.item=pool[Math.floor(random(state,'fortune')*pool.length)]
    chest.opened=state.tick;state.opened++
    for(let step=0;step<8;step++){
      const spot=bound(offset(chest,angle(opener,chest)+step*Math.PI/4,68))
      if(living.every(hero=>dist(hero,spot)>pickupRadius)){
        chest.drop=spot;break
      }
    }
  }
  function collect(state,living){
    const players=living.filter(hero=>!hero.bot&&!hero.disconnected)
    for(const chest of state.chests){
      if(!chest.opened){
        const opener=players.find(hero=>dist(hero,chest)<47)
        if(opener)openChest(state,chest,opener,living)
        continue
      }
      if(!chest.drop||state.tick-chest.opened<dropTicks)continue
      if(!players.some(hero=>dist(hero,chest.drop)<=pickupRadius))continue
      const item=chest.item
      state.claimed++;chest.claimed=state.tick
      if(item==='Blitz')state.blitz=Math.max(state.tick,state.blitz)+10*tickRate
      if(item==='Relic')state.relics++
      for(const hero of state.heroes){
        if(item==='Ruby'){hero.max+=4;heal(hero,4)}
        if(item==='Nectar')heal(hero,25)
        if(item==='Crystal'){hero.cd=0;hero.dodge=0}
        if(item==='Halo')hero.immune=Math.max(hero.immune,3*tickRate)
        if(item==='Phoenix'&&!hero.hp){hero.hp=Math.ceil(hero.max/2);hero.immune=2*tickRate;hero.hurt=0}
      }
      state.banner={title:item,detail:treasure[item],until:state.tick+frames(64)}
      effect(state,chest.drop,'Treasure',60)
      chest.drop=null
    }
  }
  function chorus(state,living){
    if(!state.chorus||living.length<2||state.tick<state.chorusReady)return
    if(!living.every(hero=>state.tick-hero.lastHit<3*tickRate))return
    state.chains++;state.chorusReady=state.tick+frames(360)
    if(state.chorus==='Overdrive')state.boost=state.tick+frames(120)
    if(state.chorus==='Thunderclap')for(const enemy of state.enemies){
      if(enemy.hp<=0)continue
      for(const hero of living)hurt(hero,enemy,36/living.length)
      if(!enemy.boss)enemy.root=Math.max(enemy.root||0,2*tickRate)
    }
    for(const hero of living){
      if(state.chorus==='Lifeline'){heal(hero,12);hero.immune=Math.max(hero.immune,tickRate)}
      effect(state,hero,state.chorus,85)
    }
    state.banner={title:'Team • '+state.chorus,detail:state.chorus==='Overdrive'?'+50% damage · 4s':state.chorus==='Lifeline'?'+12 HP · Shielded':'Lightning strikes all foes',until:state.tick+frames(56)}
  }
  function combat(state){
    const living=state.heroes.filter(hero=>hero.hp>0)
    state.numbers=state.numbers.filter(entry=>--entry.time)
    for(const unit of [...living,...state.enemies])unit.before=unit.hp
    const room=rooms[state.room-1]
    function line(origin,dir){
      for(let step=-5;step<=5;step++)state.zones.push({...offset(origin,dir,step*100),r:61,time:frames(29),damage:18})
    }
    const hazard=routes[state.route].hazard||room.hazard
    if(hazard&&state.clock%(5*tickRate)===0){
      const victim=living[Math.floor(random(state,'wave')*living.length)]
      if(hazard==='cross'){line(victim,0);line(victim,Math.PI/2)}
      else for(let step=0;step<6;step++)state.zones.push({...offset(victim,step*1.26,step?155:0),r:66,time:frames(28),damage:16})
    }
    state.heroes.forEach((hero,index)=>act(state,hero,index))
    for(const enemy of state.enemies){
      if(enemy.flash)enemy.flash--
      const target=nearest(enemy,living),boss=enemy.boss,eye=enemy.type==='Eye',brute=enemy.type==='Brute'
      const distance=dist(enemy,target)
      enemy.dir=angle(enemy,target)
      const pace=boss?2.8:eye?2.4:brute?3:enemy.type==='Wisp'?6.4:3.2+.22*state.room
      enemy.walk=!enemy.root&&distance>(boss?70:eye?220:32)
      if(enemy.windup)enemy.windup--
      if(enemy.root)enemy.root--
      else if(enemy.walk)Object.assign(enemy,bound(offset(enemy,enemy.dir,travelPerTick(pace)*(enemy.slow?.65:1)),enemy.r))
      if(enemy.slow)enemy.slow--
      if(--enemy.cd<=0&&(boss||eye||distance<(brute?110:55))){
        enemy.cd=frames(boss?enemy.type==='King'?36:48:eye?65:48)
        enemy.windup=frames(boss?24:brute?26:19)
        const targets=boss?living:[target]
        for(const victim of targets)state.zones.push({x:victim.x,y:victim.y,r:boss?84+state.room*4:brute?112:eye?76:54,time:enemy.windup,damage:boss||brute?26:13})
        if(boss){
          state.zones.push({x:enemy.x,y:enemy.y,r:110,time:frames(24),damage:25})
          if(enemy.type==='Golem')for(let step=0;step<8;step++)state.zones.push({...offset(target,step*Math.PI/4,178),r:52,time:frames(32),damage:16})
          if(enemy.type==='Oracle'||enemy.type==='King'&&enemy.hp<enemy.max*.65)line(target,random(state,'wave')*Math.PI)
          if(enemy.type==='King'&&enemy.hp<enemy.max*.4)for(const victim of living)state.zones.push({x:victim.x,y:victim.y,r:175,time:frames(42),damage:22})
        }
      }
      for(const wall of state.walls)if(inside(enemy,wall))enemy.burn[wall.source]=frames(75)
      for(const source in enemy.burn){
        if(state.tick%frames(10)===0)hurt(state.heroes[source],enemy,state.heroes[source].items.includes('Embers')?9:5)
        if(!--enemy.burn[source])delete enemy.burn[source]
      }
    }
    collide([...living,...state.enemies].filter(unit=>!unit.dash&&unit.hp>0))
    state.shots=state.shots.filter(shot=>{
      for(let step=0;step<3;step++){
        Object.assign(shot,offset(shot,shot.dir,projectileStep(shot)/3))
        if(shot.role==='Ranger'&&!shot.lit&&state.team.includes('Firelink')){
          const wall=state.walls.find(field=>inside(shot,field))
          if(wall){shot.lit=true;shot.igniter=wall.source;effect(state,shot,'Firelink',19)}
        }
        const enemy=state.enemies.find(other=>other.hp>0&&dist(shot,other)<other.r+5)
        if(enemy){hit(state,shot,enemy);return false}
      }
      return --shot.time>0&&shot.x>0&&shot.x<world.width&&shot.y>0&&shot.y<world.height
    })
    chorus(state,living)
    collect(state,living)
    state.zones=state.zones.filter(zone=>{
      if(--zone.time)return true
      effect(state,zone,'strike',zone.r)
      for(const hero of living)if(dist(zone,hero)<=zone.r){
        if(hero.immune){if(!hero.hurt)number(state,hero,'block',0);continue}
        const damage=hero.role==='Warden'?Math.round(zone.damage*.75):zone.damage
        hero.hp=Math.max(0,hero.hp-damage);hero.immune=frames(16);hero.hurt=frames(12)
      }
      return false
    })
    for(const unit of [...living,...state.enemies]){
      const difference=unit.before-Math.max(0,unit.hp)
      if(difference)number(state,unit,difference<0?'heal':unit.role?'hurt':'hit',Math.abs(difference))
      if(unit.hurt)unit.hurt--
      delete unit.before
    }
    state.effects=state.effects.filter(event=>--event.time)
    state.walls=state.walls.filter(wall=>--wall.time)
    const previousKills=state.kills
    for(const enemy of state.enemies)if(enemy.hp<=0){state.kills++;effect(state,enemy,'shatter',enemy.r*2)}
    state.enemies=state.enemies.filter(enemy=>enemy.hp>0)
    if(!state.heroes.some(hero=>hero.hp>0)){
      if(!state.rescue){state.phase='result';state.won=false;return}
      state.rescue=false
      for(const hero of state.heroes){hero.hp=Math.ceil(hero.max/2);hero.immune=3*tickRate}
      state.banner={title:'Shrine',detail:'Party revived',until:state.tick+frames(60)}
    }
    state.chests=state.chests.filter(chest=>!chest.claimed||state.tick-chest.claimed<tickRate)
    if(!state.finale||state.enemies.length)supply(state,state.kills-previousKills)
    if(!state.finale){
      if(state.clock===assaultTicks){
        state.finale=true;spawn(state,true)
        state.banner={title:room.boss?room.name:'Final wave',detail:room.boss?'Defeat the boss':'Clear the arena',until:state.tick+frames(60)}
      }else if(!state.enemies.length||state.clock>=state.nextPack&&state.enemies.length<9)spawn(state)
      if(state.clock%(30*tickRate)===0){
        const amount=state.route==='Hollow'?22:12
        for(const hero of state.heroes)heal(hero,amount)
        if(!state.finale)state.banner={title:'Second wind',detail:`Party +${amount} HP · New enemies`,until:state.tick+frames(54)}
        if(state.clock===60*tickRate&&['Quarry','Spire','Rift'].includes(state.route)){
          if(state.route==='Quarry')for(const hero of state.heroes){hero.max+=8;heal(hero,8)}
          else state.relics+=state.route==='Rift'?3:2
          state.banner={title:state.route,detail:routes[state.route].prize.replace(' at 1:00',' for the run'),until:state.tick+frames(70)}
        }
      }
    }else if(room.boss){
      if(!state.enemies.some(enemy=>enemy.boss))cleared(state)
      else if(state.clock%(10*tickRate)===0&&state.enemies.length<8)spawn(state)
    }else if(!state.enemies.length){
      cleared(state)
    }
  }
  function tick(state){
    state.tick++
    if(state.phase==='fight'){state.clock++;combat(state)}
    else if(state.phase==='route')settle(state)
    else if(['reward','team','chorus'].includes(state.phase)){
      const phase=state.phase
      for(const hero of state.heroes){
        if(phase!==state.phase)break
        if(hero.bot||state.deadline<=state.tick||(hero.auto&&state.deadline-state.tick<17*tickRate))pick(state,hero,0)
      }
    }
  }
  return {tickRate,stepMs,frames,newRun,join,command,tick,gifts,bound,offset,angle,dist,predict,world,rooms,roles,speed,reach,bloomRadius,pairs,choruses,treasure,routes,lanes,assaultTicks,dropTicks,pickupRadius}
})()
if(typeof module!=='undefined')module.exports=Game

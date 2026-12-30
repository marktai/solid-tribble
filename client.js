const select=selector=>document.querySelector(selector)
const canvas=select('canvas'),panel=select('#panel'),section=select('section')
const room=new URLSearchParams(location.search).get('room'),online=!!room&&location.protocol!=='file:'
const touch=matchMedia('(pointer: coarse)').matches||navigator.maxTouchPoints>0
let state=Game.newRun(),player=online?null:Game.join(state),socket,seq=0,status='',paused=false,auto=false
let previous='',audio,muted=true,lastEffect=0,lastHP=100,lastFire=0
let confirming=false
const positions=new Map()
let pending=[],prediction=null,received=0,ackTime=0,correction={x:0,y:0}
function reconcile(){
  if(state.phase!=='fight'||auto||!player.hp||status){
    pending=[];prediction=null;correction={x:0,y:0};return
  }
  const acknowledged=pending.find(msg=>msg.seq===player.seq)
  if(acknowledged)ackTime=Math.round(received-acknowledged.sent)
  pending=pending.filter(msg=>msg.seq>player.seq)
  const prior=prediction?.local
  prediction=Game.predict(state,player,pending)
  if(prior&&Game.dist(prior,prediction.local)<35){
    correction.x+=prior.x-prediction.local.x
    correction.y+=prior.y-prediction.local.y
  }else correction={x:0,y:0}
}
function display(time,delta){
  if(state.phase!=='fight'||!player){positions.clear();Art.draw(state,player,time);return}
  const active=new Set()
  function smooth(unit){
    active.add(unit.id)
    const pos=positions.get(unit.id)||unit
    const factor=1-Math.exp(-delta/(online?48:19))
    const next={...unit,x:pos.x+(unit.x-pos.x)*factor,y:pos.y+(unit.y-pos.y)*factor}
    positions.set(unit.id,next);return next
  }
  const local=prediction?.local||player
  const heroes=state.heroes.map(unit=>{
    if(unit!==player||auto||!unit.hp)return smooth(unit)
    const input=controlsNow()
    const decay=Math.exp(-delta/60)
    correction.x*=decay;correction.y*=decay
    const shown={...local,x:local.x+correction.x,y:local.y+correction.y,immune:player.immune}
    if(!paused&&!status&&!local.dash&&(input.dx||input.dy)){
      const fraction=elapsed/Game.stepMs
      Object.assign(shown,Game.bound(Game.offset(shown,Math.atan2(input.dy,input.dx),Game.speed(local)*fraction)))
    }
    if(input.manual)shown.dir=Game.angle(shown,input)
    return shown
  }),enemies=state.enemies.map(smooth)
  for(const id of positions.keys())if(!active.has(id))positions.delete(id)
  const view={...state,heroes,enemies}
  if(prediction){
    view.shots=[...state.shots,...prediction.shots]
    view.walls=[...state.walls,...prediction.walls]
  }
  if(online)view.network=time-received>500?'Waiting for server…':`${ackTime} ms ack`
  Art.draw(view,heroes.find(hero=>hero.id===player.id),time,preview,auto||keys.KeyF?null:worldAim())
}
const portraits=Object.keys(Game.roles).map(role=>[role,Art.portrait(role)])
function connect(){
  status='Joining party…'
  const key='ember:'+room
  socket=new WebSocket(`${location.protocol==='https:'?'wss':'ws'}://${location.host}/${encodeURIComponent(room)}`)
  socket.onopen=()=>socket.send(JSON.stringify({version:6,token:sessionStorage.getItem(key)}))
  socket.onmessage=event=>{
    const msg=JSON.parse(event.data)
    if(msg.token)sessionStorage.setItem(key,msg.token)
    received=performance.now()
    if(msg.token||state.room!==msg.state.room||state.phase!==msg.state.phase){pending=[];prediction=null;positions.clear()}
    state=msg.state;player=state.heroes.find(hero=>hero.id===(msg.id||player?.id));seq=Math.max(seq,player.seq);status=''
    reconcile()
  }
  socket.onclose=event=>{
    status=event.reason||'Reconnecting…'
    pending=[];prediction=null;clearInput()
    if(event.code!==1008)setTimeout(connect,1200)
  }
}
if(online)connect()
function send(data){
  if(status||!player)return
  const msg={...data,seq:++seq}
  if(!online)Game.command(state,player,msg)
  else if(socket.readyState===1){
    if(socket.bufferedAmount>4096&&!msg.skill&&!msg.evade&&!msg.tap&&msg.dx!==undefined)return
    socket.send(JSON.stringify(msg))
    if(msg.dx!==undefined&&!auto&&player.hp&&pending.length<Game.frames(12)){
      pending.push({...msg,sent:performance.now()})
      prediction=Game.predict(state,player,pending)
    }
  }
}
function tone(hz,duration=.08){
  if(muted||!audio)return
  const osc=audio.createOscillator(),gain=audio.createGain()
  osc.type='triangle';osc.frequency.value=hz;osc.frequency.exponentialRampToValueAtTime(hz*.45,audio.currentTime+duration)
  gain.gain.value=.09;gain.gain.exponentialRampToValueAtTime(.001,audio.currentTime+duration)
  osc.connect(gain).connect(audio.destination);osc.start();osc.stop(audio.currentTime+duration)
}
select('#sound').onclick=event=>{
  audio??=new AudioContext();audio.resume();muted=!muted;event.target.textContent=muted?'Sound off':'Sound on';tone(650)
}
function toggleAI(){auto=!auto;pending=[];prediction=null;correction={x:0,y:0};select('#auto').textContent=auto?'AI on':'AI off'}
select('#auto').onclick=toggleAI
function toggleMenu(){
  if(status||state.phase==='lobby')return
  paused=!paused;confirming=false;clearInput()
  if(online&&paused&&state.phase==='fight')send(controlsNow())
}
function quitRun(){
  if(!confirming)return
  if(online){
    socket.onclose=null
    sessionStorage.removeItem('ember:'+room)
    socket.close(4001,'Quit run')
    location.replace(location.pathname)
  }else{
    const role=player.role,bots=state.bots
    state=Game.newRun();state.bots=bots;player=Game.join(state,false,role)
    paused=confirming=false;lastEffect=0;lastHP=100;lastFire=0
    if(auto)toggleAI()
    clearInput()
  }
}
select('#pause').onclick=toggleMenu
const controls=touch?'Left stick to move · Hold Fire to auto-aim · Drag a skill to aim, release to cast':'WASD move · Hold F to auto-aim or click to shoot · Q skill · Space dodge'
function category(item){
  if(Game.choruses.includes(item))return 'Whole team'
  if(Game.pairs[item])return Game.pairs[item].join(' + ')
  if(Game.roles[player.role].talents.includes(item))return player.role
  return state.phase==='team'||state.team.includes(item)?'Party':'General'
}
function loadout(){
  const summary=`<p>${state.claimed} pickups · +${state.relics*3}% relic damage · ${state.chains} team bursts</p><p>Kills cut 0.5s off the next chest. Step on gold drops to collect them.</p>`
  return summary+[state.chorus,...state.team,...player.items].filter(Boolean).map(item=>`<p><small>${category(item)} · ${item}</small><br>${Game.gifts[item]}</p>`).join('')
}
function routeMap(){
  const reachable=Game.lanes(state)
  const column=index=>32+index*68,row=lane=>43+lane*44
  let paths='',nodes=''
  state.map.forEach((choices,index)=>{
    const boss=Game.rooms[index].boss
    nodes+=`<text x="${column(index)}" y="15" fill="${boss?'#ffdd83':'#bac4da'}" font-size="13">${boss?'♛ ':''}${index+1}</text>`
    choices.forEach((name,lane)=>{
      const active=index===state.room&&reachable.includes(lane),past=state.path[index]===lane
      const color=active?'#ffe08b':past?'#7af2cb':index<=state.room?'#424358':'#8594b6'
      if(index)for(let source=0;source<3;source++){
        if(Math.abs(lane-source)>1)continue
        const used=state.path[index-1]===source&&(past||active)
        paths+=`<line x1="${column(index-1)}" y1="${row(source)}" x2="${column(index)}" y2="${row(lane)}" stroke="${used?color:'#414866'}" stroke-width="${used?3:1}"/>`
      }
      nodes+=`<g transform="translate(${column(index)} ${row(lane)})"><title>${name}: ${Game.routes[name].prize}</title>
        <circle r="${active?17:14}" stroke="${color}" stroke-width="${active?3:1}" fill="${active?'#483f28':'#141931'}"/>
        <text y="6" fill="${color}" font-size="18">${Game.routes[name].icon}</text></g>`
    })
  })
  return `<svg class="map" viewBox="0 0 608 155" text-anchor="middle" aria-label="Nine stages, connected by reachable routes">${paths}${nodes}</svg>`
}
function routeMenu(seconds){
  const next=Game.rooms[state.room]
  const voters=state.heroes.filter(hero=>!hero.bot&&!hero.disconnected)
  const cards=Game.lanes(state).map(lane=>{
    const name=state.map[state.room][lane],route=Game.routes[name]
    const votes=voters.filter(hero=>hero.vote===lane).length
    const fallback=next.hazard&&!route.hazard?(next.hazard==='cross'?' + fire lanes':' + meteors'):''
    return `<button class="card ${player.vote===lane?'selected':''}" data-action="lane${lane}">
      <small>${['Upper','Middle','Lower'][lane]} ${voters.length>1?`· ${votes}/${voters.length}`:''}</small>
      <strong>${route.icon} ${name}</strong><span>${route.threat}${fallback}</span><span class="prize">${route.prize}</span></button>`
  })
  section.innerHTML=`<small>Stage ${state.room+1} / 9 &nbsp; · &nbsp; <b id="timer">${seconds}</b>s</small>
    <h2>${next.name}</h2>${routeMap()}
    <div class="legend">${Object.entries(Game.routes).map(([name,route])=>`<span>${route.icon} ${name}</span>`).join('')}</div>
    <p>Survive 2:00, then ${next.boss?'defeat the boss':'clear an elite wave'}. Move one lane or stay on your path.</p>
    <div class="row picks routes">${cards.join('')}</div>
    <p>${voters.length>1?'Most votes wins. For ties, the earliest player in party order who voted for a tied route decides.':'Choose your route. The middle lane is the default.'}</p>`
}
function menu(){
  const phase=state.phase,host=player===state.heroes[0],playing=!status&&phase==='fight'
  select('#auto').hidden=!playing||paused;select('#pause').hidden=!!status||phase==='lobby'||paused
  select('#pause').textContent='Menu'
  select('#touch').hidden=!playing||paused||!touch
  panel.hidden=playing&&!paused
  const seconds=Math.ceil((state.deadline-state.tick)/Game.tickRate)
  if(phase==='lobby')paused=confirming=false
  const key=JSON.stringify([status,paused,confirming,phase,state.room,state.bots,player?.offer,state.heroes.map(hero=>[hero.id,hero.role,hero.ready,hero.vote,phase!=='fight'&&hero.disconnected])])
  if(previous===key){if(select('#timer'))select('#timer').textContent=seconds;return}
  previous=key;clearInput()
  if(status){section.innerHTML=`<h2></h2><a href="?">Play offline</a>`;select('h2').textContent=status;return}
  if(paused){
    const finished=phase==='result'
    const note=finished?'Return to the main menu.':online?'Your party keeps playing. AI will take over your hero.':'Your progress and upgrades from this run will be lost.'
    section.innerHTML=`<small>Room ${phase==='route'?state.room+1:state.room} / ${Game.rooms.length} · ${player.role}</small>
      <h2>${confirming?'Quit run?':online||finished?'Run menu':'Paused'}</h2>
      <p>${confirming?note:online&&!finished?'Multiplayer continues while this menu is open.':controls}</p>
      <div class="line"><button class="primary" data-action="resume">${finished?'Back to results':'Resume'}</button>
      <button data-action="${confirming?'confirm':'quit'}">${confirming?'Yes, quit run':'Quit run'}</button></div>
      ${confirming?'':loadout()}`
    return
  }
  if(playing)return
  if(phase==='route'){routeMenu(seconds);return}
  if(phase==='lobby'){
    const cards=portraits.map(([role,image])=>`<button class="card ${role===player.role?'selected':''}" data-action="${role}" ${player.ready?'disabled':''}><img alt="" src="${image}">${role}<span>${Game.roles[role].description}</span></button>`)
    section.innerHTML=`<small>◆ &nbsp; The Ashen Pass &nbsp; ◆</small><h1>EMBERFALL</h1><div class="row roster">${cards.join('')}</div>
      <div class="line">${host?'<button data-action="less">−</button>':''}${state.bots} AI ${state.bots===1?'ally':'allies'}${host?'<button data-action="more">+</button>':''}
      ${online?'<button data-action="invite">Invite</button>':location.protocol==='file:'?'':'<button data-action="create">Host co-op</button>'}</div>
      ${online?`<p>${state.heroes.map(hero=>`${hero===player?'You':`P${hero.id}`} · ${hero.role} ${hero.disconnected?'offline':hero.ready?'✓':'…'}`).join(' &nbsp; ')}</p><p>Invite friends before everyone readies up.</p>`:''}
      <button class="primary" data-action="ready">${online?player.ready?'Cancel ready':'Ready':'Begin run  →'}</button>
      <p>${controls}</p><small>9 stages · 3 bosses · 2–3 min per stage</small>`
  }else if(phase==='result'){
    if(auto)toggleAI()
    section.innerHTML=`<small>${state.kills} slain &nbsp; / &nbsp; Room ${state.room} of ${Game.rooms.length}</small><h2>${state.won?'The pass is clear':'The party fell'}</h2>
      ${state.heroes.map(hero=>`<p>${hero===player?'You':hero.bot?'AI':'Ally'} · ${hero.role} &nbsp; ${Math.round(hero.damage)} damage · ${hero.procs} bursts · ${hero.assists} assists</p>`).join('')}
      <p>${state.links} duo combos · ${state.chains} team bursts · ${state.claimed} pickups from ${state.opened} chests</p>
      <p>${state.path.map((lane,index)=>state.map[index][lane]).join(' → ')}</p>
      ${host?'<button class="primary" data-action="reset">New run</button>':'Waiting for host…'}`
  }else{
    tone(880,.35)
    section.innerHTML=`<small>Room ${state.room} · ${state.times.at(-1)}s clear &nbsp; / &nbsp; <b id="timer">${seconds}</b>s</small><h2>${phase==='chorus'?'Team burst':phase==='team'?'Party blessing':'Choose an upgrade'}</h2>
      ${phase==='chorus'?'<p>Every living hero must land a direct hit within 3 seconds. Requires 2+ heroes. Recharges in 12 seconds.</p>':''}
      <div class="row picks">${player.offer.map((item,index)=>`<button class="card ${Game.pairs[item]?'duo':''}" data-action="${index}"><small>${category(item)}</small>${item}<span>${Game.gifts[item]}</span>${index?'':'<small>◆ Default</small>'}</button>`).join('')||'<p>Waiting for your party…</p>'}</div>
      <p>${phase!=='reward'?'One choice for the whole party.':`Your ${player.role} recovers 28 HP before the next battle.`}</p>
      <small>Next: ${Game.rooms[state.room].name}</small><p>${Game.rooms[state.room].hint}</p>
      <p>${[...player.items,...state.team,state.chorus].filter(Boolean).join(' · ')}</p>`
  }
}
section.onclick=async event=>{
  const action=event.target.closest('button')?.dataset.action
  if(!action)return
  tone(540)
  if(action==='create')location.search='?room='+Array.from(crypto.getRandomValues(new Uint32Array(3))).join('-')
  else if(action==='invite'){
    try{await navigator.clipboard.writeText(location.href);event.target.textContent='Copied!'}catch{prompt('Copy invite link',location.href)}
  }else if(action==='resume')toggleMenu()
  else if(action==='quit')confirming=true
  else if(action==='confirm')quitRun()
  else if(action==='ready')send({ready:!player.ready})
  else if(action==='reset')send({reset:true})
  else if(action.startsWith('lane'))send({phase:'route',deadline:state.deadline,vote:Number(action.at(-1))})
  else if(action==='more'||action==='less')send({bots:state.bots+(action==='more'?1:-1)})
  else if(Object.keys(Game.roles).includes(action))send({role:action})
  else send({pick:Number(action),phase:state.phase,deadline:state.deadline})
}
let keys={},pointers={},aim=null,stick=null,skill=false,evade=false,shoot=false,tap=false,preview=null,castAim=null
function clearInput(){keys={};pointers={};aim=stick=preview=castAim=null;skill=evade=shoot=tap=false}
function point(event){
  const box=canvas.getBoundingClientRect()
  return {x:(event.clientX-box.left)*960/box.width,y:(event.clientY-box.top)*540/box.height,screen:true}
}
function worldAim(){return aim?.screen?{x:aim.x+Art.camera.x,y:aim.y+Art.camera.y}:aim}
canvas.oncontextmenu=event=>event.preventDefault()
canvas.onpointermove=event=>{if(event.pointerType==='mouse')aim=point(event)}
canvas.onpointerdown=event=>{
  canvas.setPointerCapture(event.pointerId);aim=point(event)
  if(event.button===2){skill=true;castAim=worldAim()}else shoot=tap=true
}
canvas.onlostpointercapture=()=>{shoot=false}
window.onkeydown=event=>{
  if(event.repeat)return
  if(event.code==='Escape'){toggleMenu();return}
  if(paused||state.phase!=='fight')return
  keys[event.code]=true
  if(event.code==='KeyQ'){skill=true;castAim=worldAim()}
  if(event.code==='Space'){event.preventDefault();evade=true}
}
window.onkeyup=event=>{delete keys[event.code]}
window.onblur=()=>{
  clearInput()
  if(state.phase!=='fight'||auto)return
  if(online)send(controlsNow())
  else paused=true
}
for(const button of document.querySelectorAll('#touch button')){
  button.onpointerdown=event=>{
    button.setPointerCapture(event.pointerId);pointers[event.pointerId]={x:event.clientX,y:event.clientY,kind:button.id}
    if(button.id==='evade')evade=true
    if(button.id==='attack')shoot=tap=true
  }
  button.onpointermove=event=>{
    const start=pointers[event.pointerId];if(!start)return
    const dx=event.clientX-start.x,dy=event.clientY-start.y
    if(button.id==='move')stick=Math.hypot(dx,dy)>5?{dx,dy}:null
    else if(button.id!=='evade'){
      const origin=prediction?.local||player
      const target=Math.hypot(dx,dy)>10?{x:origin.x+dx*3,y:origin.y+dy*3}:null
      if(button.id==='skill'){preview=target;if(target)start.drag=true}else aim=target
    }
  }
  button.onlostpointercapture=event=>{
    const start=pointers[event.pointerId];if(!start)return
    if(button.id==='move')stick=null
    if(button.id==='attack'){shoot=false;aim=null}
    if(button.id==='skill'){skill=!!preview||!start.drag;castAim=preview;preview=null}
    delete pointers[event.pointerId]
  }
  button.onpointercancel=event=>{if(button.id==='skill'&&pointers[event.pointerId]){preview=null;pointers[event.pointerId].drag=true}}
}
function controlsNow(){
  const target=skill?castAim:keys.KeyF?null:worldAim()
  return {dx:stick?.dx??(+!!keys.KeyD-!!keys.KeyA),dy:stick?.dy??(+!!keys.KeyS-!!keys.KeyW),
    x:target?.x||0,y:target?.y||0,manual:!!target,attack:shoot||tap||!!keys.KeyF,tap,skill,evade,auto}
}
function step(){
  if(paused||status)return
  if(state.phase==='fight'){
    send(controlsNow())
    skill=evade=tap=false;castAim=null
  }
  if(!online)Game.tick(state)
  const local=prediction?.local||player
  if(local.fire>lastFire)tone(local.role==='Warden'?155:460);lastFire=local.fire
  if(player.hp<lastHP)tone(100,.2);lastHP=player.hp
  for(const effect of state.effects)if(effect.id>lastEffect){
    if(effect.kind==='Treasure')tone(1240,.38)
    else if(effect.kind==='shatter')tone(325,.06)
    else if(effect.kind!=='strike')tone(190,.3)
    lastEffect=effect.id
  }
}
let last=performance.now(),elapsed=0
function frame(time){
  const delta=Math.min(150,time-last);elapsed+=delta;last=time
  while(elapsed>=Game.stepMs){step();elapsed-=Game.stepMs}
  menu();display(time,delta);requestAnimationFrame(frame)
}
requestAnimationFrame(frame)

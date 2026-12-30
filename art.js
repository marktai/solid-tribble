const Art=(()=>{
  const {frames,tickRate}=Game
  const canvas=document.querySelector('canvas'),ctx=canvas.getContext('2d')
  const sprites={}
  function sprite(name,colors,rows){
    const image=document.createElement('canvas');image.width=image.height=20
    const pen=image.getContext('2d')
    rows.forEach((row,top)=>[...row].forEach((key,left)=>{
      if(key!=='.'){pen.fillStyle=colors[+key];pen.fillRect(left+1,top+1,1,1)}
    }))
    sprites[name]=image
  }
  sprite('Mage',['#171729','#524198','#9672ed','#ffd752','#fff7af','#543487'],[
    '.........00','.......02220','......023100..03','.....023210..0324','....0222210..0433','...011331110..030','..02333322210.030','.0221111111110030','...010000000..030','...010404010..030','....0100010...030','...021333110.0330','..02215551220030','.022131113112030','0221132223111030','0111111111110030','..0000..0000..00'])
  sprite('Ranger',['#17182e','#166062','#23ad91','#95efd0','#ffedab','#b9764d'],[
    '......00.....03','.....022000.03','....023322203....','...023222210.05','..0232211110..05','..0221100000..045','..02100404010.005','..02100000110.005','...014444410..005','..022111122000045','.0220155512244005','.021012221000.005','02101544510...045','01101222110...05','01001510550..05','...0100.010..0','..0000..0000'])
  sprite('Warden',['#101c34','#285282','#4fa4dc','#acecff','#ffe67c'],[
    '......04440','.....044440','....02233220','...0233333220..000','...0222444220.0332','...0110000010.0222','..02210404010.0010','.033321111120..010','032223024420000210','032423022220333210','034443021120000010','032423044440...010','032223022220...010','.03230111110...010','..03002200220','....0332002330','....0000000000'])
  sprite('Druid',['#0e2631','#286762','#77bf54','#c9f66a','#fff7cf','#8e71d1'],[
    '..03.......03','..0320...0230...03','...032222230...023','....0223320...0230','...032255220.03530','..0325100152035530','..021044040100230','..0210000010..010','...032555230..010','..023333332200310','.0321025521222310','03210235532000110','0300233553320.010','...0232552320.010','..023210012320010','..00010..01000','....000..000'])
  const hostile=['#260f24','#74223a','#de2749','#ff655e','#ffe3be']
  sprite('Wisp',hostile,['','','........03','......0230','.....02230..03','...03233200320','...0233322220','..0321111220','..0214404120','...02111120','....022220','.....0220','.....030','....03'])
  sprite('Brute',hostile,['','..03........30','..022000000220','..012333333210','.02211111111220','03321044004412330','03221000000012230','02221222222212220','01110221111201110','03230222222203230','03230112221103230','01110111111101110','....02200220','...0332002330','...0000000000'])
  sprite('Golem',hostile,['...033000000330','..03222332222230','..02221111112220','..01114400441110','.0001200000021000','032201222222102230','022220112211022220','011210023320012110','032210034430012230','032210023320012230','022201111111102220','011101222222101110','....0222112220','....0111001110','...032210012230','...000000000000'])
  sprite('Oracle',hostile,['........04','..03...0330...30','..02300344300320','..01233233233210','...022222222220','....0111111110','...021444444120','..02144000044120','..02144033044120','..02144000044120','...021444444120','....0111111110','..03222222222230','.0321033003301230','.030..020020..030','.00...030030...00','......00..00'])
  sprite('Imp',['#20132c','#77304b','#ce2541','#ff675e','#fff4aa'],[
    '','','..03........03','..0320....0230','..022200002220','...0122222210','...0223332220','..021111111120','..010440044010','...0100000010','..021111111120','.02102222210120','.01001111100010','....0100010','...010...010'])
  sprite('Eye',hostile,[
    '','','','.......03','......0320','..00.022210.00','.02201111110220','001102333221100','..010344432010','..010340432010','...1034443201','....01222110','.....011110','......010','.......0'])
  sprite('King',['#170e29','#712b53','#dd3c55','#ff914b','#ffec9c','#473154'],[
    '..03....04....03','..032..0340..230','..02322343222320','...034444444430','...011111111110','..01555555555510','.0210000000000120','023100440044001320','021510000000015120','011551111111155110','.010553443355010','02010503430501020','03015000300051030','01015111111151010','..0155511155510','..0511100011150','.055510...015550','0000000...0000000'])
  function rect(left,top,width,height,color){ctx.fillStyle=color;ctx.fillRect(left,top,width,height)}
  function disc(left,top,radius,color,stroke,width=2){
    ctx.beginPath();ctx.arc(left,top,radius,0,Math.PI*2);ctx.fillStyle=color;ctx.fill()
    if(stroke){ctx.strokeStyle=stroke;ctx.lineWidth=width;ctx.stroke()}
  }
  function text(value,left,top,size=15,color='#ffebc3',align='center'){
    ctx.font=`bold ${size}px monospace`;ctx.textAlign=align;ctx.fillStyle='#140f24';ctx.fillText(value,left,top+2);ctx.fillStyle=color;ctx.fillText(value,left,top)
  }
  function background(){
    let seed=531
    const rand=()=>((seed=seed*16807%2147483647)/2147483647)
    const sky=ctx.createLinearGradient(0,0,0,360)
    ;['#121b3c','#404f89','#72a8be','#ffdd84'].forEach((color,index)=>sky.addColorStop(index/3,color))
    rect(0,0,960,540,sky)
    for(let index=0;index<170;index++)rect(rand()*960,rand()*210,2,2,'#fff3bb98')
    for(const radius of [115,91,65])disc(750,176,radius,radius===65?'#ffe7a2':'#ffdd7040')
    for(let index=0;index<46;index++)rect(rand()*960,100+rand()*160,rand()*140,3+rand()*6,'#fff58835')
    for(let layer=0;layer<3;layer++){
      const color=['#576e9a','#373969','#292044'][layer]
      for(let left=0;left<960;left+=4){
        const top=176+layer*68+Math.sin(left*.018+layer*5)*42+Math.sin(left*.039)*18+rand()*6
        rect(left,top,4,540,color)
        if(layer&&rand()<.18)for(let step=0;step<15;step++)rect(left-step,top-48+4*step,2*step+2,5,color)
      }
    }
    for(let index=0;index<74;index++){
      const left=rand()*960,top=370+rand()*130-Math.pow(Math.abs(left-480)/480,4)*190
      for(let step=0;step<32;step++)rect(left-step,top-90+step*5,2*step+3,250,'#17152d')
    }
    const image=document.createElement('canvas');image.width=960;image.height=540;image.getContext('2d').drawImage(canvas,0,0);return image
  }
  const landscape=background(),camera={x:0,y:0}
  const {width,height}=Game.world
  const colors={Mage:'#ffe452',Ranger:'#66f6da',Druid:'#a1ff6e',Warden:'#7fd6ff'}
  function floor(state,hero){
    const focus=hero.hp?hero:state.heroes.find(member=>member.hp)||hero
    camera.x=Math.round(Math.max(-40,Math.min(width-920,focus.x-480)))
    camera.y=Math.round(Math.max(-80,Math.min(height-480,focus.y-280)))
    ctx.translate(-camera.x,-camera.y)
    const [base,tile,trim]=[['#172842','#263b50','#79bac2'],['#102734','#1d3941','#74d2ad'],['#221e3b','#343050','#d8b974']][Math.floor((state.room-1)/3)]
    rect(-50,-90,width+100,height+180,'#101229');rect(-4,-4,width+8,height+8,trim);rect(0,0,width,height,base)
    for(let top=Math.max(0,Math.floor(camera.y/60)*60);top<Math.min(height,camera.y+540);top+=60){
      for(let left=Math.max(0,Math.floor(camera.x/60)*60);left<Math.min(width,camera.x+960);left+=60){
        rect(left,top,59,59,tile);rect(left,top,59,2,'#ffffff09')
        const seed=(left*13+top*17+state.room*29)%47
        if(seed<9)rect(left,top,59,59,'#00000011')
        rect(left+seed,top+47-seed,5,3,'#10122b44')
      }
    }
    ctx.globalAlpha=.23
    for(const left of [300,900,1500])for(const top of [150,450,750]){
      ctx.save();ctx.translate(left,top);ctx.rotate(state.room*.32)
      for(const radius of [91,98,126])disc(0,0,radius,'transparent',trim)
      ctx.strokeStyle=trim
      for(let step=0;step<4;step++){ctx.rotate(Math.PI/4);ctx.strokeRect(-64,-64,128,128);rect(-4,105,8,14,trim)}
      ctx.restore()
    }
    ctx.globalAlpha=1
    for(let pos=0;pos<=width;pos+=150)for(const top of [0,height])disc(pos,top,6,trim)
    for(let pos=0;pos<=height;pos+=150)for(const left of [0,width])disc(left,pos,6,trim)
  }
  function radar(state,hero){
    ctx.save();ctx.translate(624,4);rect(0,0,108,54,'#070f20');ctx.lineWidth=1;ctx.strokeStyle='#8ca5c7'
    ctx.strokeRect(camera.x*.06,(camera.y+62)*.06,57.6,26.3)
    for(const chest of state.chests){
      if(!chest.opened){
        if(chest.born&&state.tick-chest.born<frames(75))disc(chest.x*.06,chest.y*.06,5,'transparent','#e9bdff',1)
        rect(chest.x*.06-2,chest.y*.06-2,4,4,'#df99ff')
      }
      if(chest.drop)disc(chest.drop.x*.06,chest.drop.y*.06,2.5,'#fff3a6')
    }
    for(const enemy of state.enemies)disc(enemy.x*.06,enemy.y*.06,enemy.boss?3.5:1.8,'#ff4f63')
    for(const member of state.heroes)if(member.hp)disc(member.x*.06,member.y*.06,2.5,member===hero?'#ffdf59':'#73ffd7')
    ctx.restore()
  }
  function chestArt(chest,time,tick){
    ctx.save();ctx.translate(chest.x,chest.y)
    const age=chest.opened?tick-chest.opened:-1
    const glow=Math.sin(time*.005+chest.x)
    if(age<0){
      if(chest.born&&tick-chest.born<frames(75)){
        const arrival=Math.min(1,(tick-chest.born)/frames(12))
        disc(0,0,60-25*arrival,'#df99ff22','#df99ff')
        ctx.translate(0,-55*(1-arrival)**2)
        text('NEW',0,-53,14,'#efccff')
      }
      disc(0,0,32+glow*3,'#c679ff16','#d6a0ff77')
      for(let step=0;step<4;step++)rect(-20+step*12,-12-(time/38+step*13)%28,3,3,'#ffe58d')
      text('◆',0,-30+glow*3,17,'#e4aaff')
    }
    if(age>frames(35))ctx.globalAlpha=.45
    rect(-19,-10,38,25,'#15132c');rect(-16,-7,32,19,'#704ca0');rect(-15,-6,30,5,'#281c46')
    for(const left of [-14,10])rect(left,0,4,12,'#f1c855')
    ctx.save();ctx.translate(-18,-5);ctx.rotate(-Math.min(1,Math.max(0,age/frames(6)))*.55)
    rect(0,-11,36,13,'#211832');rect(2,-9,32,9,'#a86cda');rect(2,-9,32,3,'#ffe391');rect(15,-5,6,10,'#ffda60');ctx.restore()
    if(chest.drop){
      const progress=Math.min(1,age/Game.dropTicks)
      ctx.globalAlpha=1
      ctx.translate((chest.drop.x-chest.x)*progress,(chest.drop.y-chest.y)*progress)
      const lift=-36*Math.sin(progress*Math.PI)-4+glow*2
      if(progress===1){
        disc(0,0,Game.pickupRadius,'#ffda4726','#ffe97d')
        rect(-38,-44,76,18,'#110f26df');text(chest.item,0,-30,14,'#fff1a4')
      }
      disc(0,lift,13,'#311b53','#ffe879');text({Nectar:'+',Crystal:'↻',Halo:'◯',Ruby:'♥',Relic:'◆',Phoenix:'✦',Blitz:'ϟ'}[chest.item],0,lift+6,18,'#fff7ab')
    }
    ctx.restore()
  }
  function animatedSprite(unit,time,scale){
    const role=unit.role,name=role||unit.type,image=sprites[name]
    const facing=Math.cos(unit.dir)<0?-1:1
    const phase=time*.018+unit.id,step=unit.walk?Math.sin(phase):0
    const flight=['Eye','Wisp','Oracle'].includes(name)
    const pose=unit.pose?Math.sin(Math.PI*unit.pose/frames(unit.casting?11:7)):0
    const charge=unit.windup?Math.min(1,unit.windup/frames(10)):0
    const recoil=unit.flash||unit.hurt>frames(8)?1:0
    const bob=flight?Math.sin(phase*.4)*2:Math.abs(step)*1.4+Math.sin(phase*.22)*.45
    ctx.save();ctx.scale(facing*scale,scale);ctx.translate(-recoil*1.4,-bob)
    if(unit.dash)ctx.rotate(.25)
    if(role){
      ctx.save();ctx.translate(-3,1);ctx.rotate(.22+Math.abs(step)*.65+pose*.3)
      for(let row=0;row<6;row++)rect(-3+Math.round(Math.sin(phase*.5+row*.4)),row,5,1,colors[role])
      ctx.restore()
    }
    if(flight){
      for(const side of [-1,1]){
        ctx.save();ctx.scale(side,1);ctx.translate(5,0);ctx.rotate(Math.sin(phase)*.65)
        rect(0,-2,6,2,'#ea3e58');rect(2,-4,5,2,'#ff7464');rect(1,0,3,2,'#94213d');ctx.restore()
      }
    }
    if(!flight){
      for(const side of [-1,1]){
        const lift=Math.max(0,step*side)*2
        const left=side===-1?0:10
        ctx.drawImage(image,left,15,10,5,left-10+Math.round(step*side*1.5),5-Math.round(lift),10,5)
      }
    }
    ctx.save();ctx.translate(0,5);ctx.rotate(-charge*.18+pose*(unit.casting?-.18:.16)+step*.045)
    ctx.scale(1+charge*.15,1-charge*.18);ctx.translate(0,-5)
    if(recoil)ctx.globalAlpha=.65
    const rows=flight?20:15
    const split=role&&name!=='Warden'?14:20
    ctx.drawImage(image,0,0,split,rows,-10,-10,split,rows)
    if(split<20){
      ctx.save();ctx.translate(4+pose*2,1-pose*2);ctx.rotate(pose*(name==='Ranger'?-.15:.6))
      ctx.drawImage(image,14,0,6,rows,0,-11,6,rows);ctx.restore()
      if(pose>.2)disc(7,-3,pose*2,colors[role])
    }
    if(unit.windup)disc(0,-1,1.5+Math.sin(phase)*.55,'#ff334e')
    ctx.restore();ctx.restore()
  }
  function actor(unit,time,local,tick){
    const name=unit.role||unit.type,scale=unit.boss?4:unit.elite?3.4:name==='Brute'?3:unit.role?2.5:2
    ctx.save();ctx.translate(Math.round(unit.x),Math.round(unit.y))
    ctx.scale(1,.33);disc(0,48,scale*8,'#19102883',local?'#ffdb77':null,4);ctx.scale(1,1/.33)
    if(!unit.hp){text('†',0,0,26);ctx.restore();return}
    if(unit.immune&&!unit.hurt)disc(0,0,24,'#66dfff35','#aefcff')
    if(unit.burn&&Object.keys(unit.burn).length)disc(0,0,scale*9,'#ffd94244','#ffe560')
    if(unit.root||unit.slow)disc(0,8,19,'transparent',unit.root?'#9fff70':'#a2edff',3)
    animatedSprite(unit,time,scale)
    const top=-10*scale-5
    if(unit.elite)text('ELITE',0,top-5,12,'#ff697e')
    if(unit.markUntil>tick)text('◆',-25,top+6,16,colors.Warden)
    if(unit.bloomUntil>tick)text('✿',25,top+6,16,colors.Druid)
    rect(-18,top,36,5,'#23142a');rect(-18,top,36*unit.hp/unit.max,4,unit.role?'#69edb5':'#ff6373')
    if(unit.role)text(local?'YOU':unit.disconnected?'OFFLINE':unit.bot||unit.auto?'AI':`P${unit.id}`,0,top-4,12,local?'#ffde84':'#b0fadc')
    ctx.restore()
  }
  function draw(state,hero,time,preview,aim){
    ctx.imageSmoothingEnabled=false
    const fight=state&&state.phase!=='lobby'&&state.phase!=='route'
    if(!fight||!hero){
      ctx.drawImage(landscape,0,0)
      for(let index=0;index<62;index++)rect((index*313+time*.012)%960,540-((time*.025+index*137)%540),3,3,'#ffdf6799')
      return
    }
    ctx.save();floor(state,hero)
    for(const chest of state.chests)chestArt(chest,time,state.tick)
    if(hero.dash){
      for(let step=1;step<=4;step++){
        const spot=Game.offset(hero,hero.travel,-step*12)
        disc(spot.x,spot.y,18-step*3,'#8fffe860')
      }
    }
    for(const wall of state.walls){
      ctx.save();ctx.translate(wall.x,wall.y);ctx.rotate(wall.dir)
      rect(-18,-96,36,192,'#ffde3e55')
      for(let step=-90;step<=90;step+=9){const size=13+5*Math.sin(time*.023+step);rect(-size,step,size*2,9,'#ffcd31');rect(-size/2,step,size,9,'#fff9ae')}
      ctx.restore()
    }
    for(const member of state.heroes){
      if(member.role!=='Warden'||!member.hp||(!member.swing&&member!==hero))continue
      const reach=Game.reach(member),{halfArc}=Game.roles.Warden
      ctx.save();ctx.translate(member.x,member.y);ctx.rotate(member.swing?member.swingDir:member.dir)
      ctx.beginPath();ctx.moveTo(0,0);ctx.arc(0,0,reach,-halfArc,halfArc);ctx.closePath()
      ctx.fillStyle=member.swing?'#ffdf542c':'#7fd6ff0d';ctx.fill()
      ctx.strokeStyle=member.swing?'#ffe35a':'#7fd6ff66';ctx.lineWidth=member.swing?3:1;ctx.stroke()
      if(member.swing){
        const sweep=halfArc*(1-member.swing/frames(4))
        ctx.beginPath();ctx.arc(0,0,reach-9,Math.max(-halfArc,sweep-.9),sweep)
        ctx.strokeStyle='#fff6b2';ctx.lineWidth=8;ctx.stroke()
        ctx.rotate(sweep);rect(16,-3,75,6,'#90cdfb');rect(77,-17,19,34,'#b6efff');rect(82,-17,6,34,'#ffdf54')
      }
      ctx.restore()
    }
    for(const shot of state.shots){
      ctx.save();ctx.translate(shot.x,shot.y);ctx.rotate(shot.dir)
      if(shot.preview)ctx.globalAlpha=.7
      rect(-19,-2,22,4,shot.lit?'#ffe135':colors[shot.role]);disc(0,0,shot.role==='Mage'||shot.lit?6:3,'#ffefaa')
      ctx.restore()
    }
    for(const unit of [...state.enemies,...state.heroes])actor(unit,time,unit===hero,state.tick)
    for(const event of state.effects){
      if(event.kind==='shatter'){
        ctx.globalAlpha=event.time/frames(12)
        for(let step=0;step<7;step++){
          const spot=Game.offset(event,step*.898+event.id,event.r*(1-event.time/frames(13)))
          rect(spot.x,spot.y,4,4,step%2?'#ffe66e':'#f8607c')
        }
        ctx.globalAlpha=1;continue
      }
      const color=event.kind==='strike'?'#ff395b':Game.choruses.includes(event.kind)?'#dca4ff':Game.pairs[event.kind]?'#7dffeb':event.kind==='Bloom'?colors.Druid:event.kind==='Aegis'?colors.Warden:'#ffe456'
      ctx.globalAlpha=event.time/frames(12);disc(event.x,event.y,event.r*(1-event.time/frames(15)),color+'33',color,5)
      if(event.kind!=='strike'&&!['Bramble','Supernova'].includes(event.kind))text(event.kind,event.x,event.y+38,16,color);ctx.globalAlpha=1
    }
    if(preview){
      const dir=Game.angle(hero,preview),spot=hero.role==='Warden'?hero:Game.bound(Game.offset(hero,dir,Math.min(320,Game.dist(hero,preview))))
      ctx.save();ctx.translate(spot.x,spot.y);ctx.rotate(dir)
      if(hero.role==='Mage')rect(-19,-96,38,192,'#ffdb8377')
      else if(hero.role==='Druid'||hero.role==='Warden')disc(0,0,hero.role==='Druid'?Game.bloomRadius(hero):hero.items.includes('Bastion')?260:185,colors[hero.role]+'22',colors[hero.role])
      else{
        ctx.translate(-Game.dist(spot,hero),0)
        const spread=hero.items.includes('Volley')?4:3
        for(let step=-spread;step<=spread;step++){
          ctx.save();ctx.rotate(step*.135);rect(0,-1,260,2,'#89ffde99');ctx.restore()
        }
      }
      ctx.restore()
    }
    if(aim&&hero.hp){
      disc(aim.x,aim.y,9,'transparent','#ffebae')
      disc(aim.x,aim.y,2,'#fff6cc')
    }
    for(const zone of state.zones){
      disc(zone.x,zone.y,zone.r,zone.time<frames(8)?'#ff133b55':'#f4214326','#ff405a',3)
      disc(zone.x,zone.y,zone.r*Math.min(1,zone.time/frames(24)),'transparent','#ff9aa6')
      text('!',zone.x,zone.y+7,22,'#ff5665')
    }
    const labels=[]
    for(const entry of state.numbers){
      const hit=entry.kind==='hit',heal=entry.kind==='heal',block=entry.kind==='block'
      const label=block?'BLOCK':`${heal?'+':hit?'':'−'}${Math.ceil(entry.value)}`
      ctx.globalAlpha=Math.min(1,entry.time/frames(7))
      const left=entry.x+(hit?15:-15)
      let top=entry.y-46-(23-entry.time/frames(1))*1.5
      while(labels.some(pos=>Math.abs(pos.left-left)<44&&Math.abs(pos.top-top)<20))top-=21
      labels.push({left,top})
      const size=hit?17:22
      rect(left-label.length*size*.31-3,top-size+2,label.length*size*.62+6,size+3,'#080f21ab')
      text(label,left,top,size,block?'#8fe3ff':heal?'#85ff95':hit?'#ffe35a':'#ff6576')
      ctx.globalAlpha=1
    }
    ctx.restore()
    if(hero.hurt){ctx.strokeStyle=`rgba(255,42,65,${hero.hurt/frames(12)})`;ctx.lineWidth=12;ctx.strokeRect(0,62,960,438)}
    rect(0,0,960,62,'#181429ed');rect(0,500,960,40,'#181429ed')
    if(state.network)text(state.network,212,48,12,'#a4d5cf','left')
    if(state.blitz>state.tick){
      rect(12,100,142,24,'#100e23cd');text(`ϟ Blitz · ${Math.ceil((state.blitz-state.tick)/tickRate)}s`,20,117,14,'#ffe579','left')
    }
    if(state.chorus){
      const living=state.heroes.filter(member=>member.hp)
      const count=living.filter(member=>state.tick-member.lastHit<3*tickRate).length
      const remaining=state.chorusReady-state.tick
      const label=remaining>0?`${Math.ceil(remaining/tickRate)}s`:living.length<2?'Need ally':`${count}/${living.length} hits`
      rect(12,72,179,25,'#100e23cd');text(`${state.chorus} · ${label}`,20,89,13,'#dca4ff','left')
    }
    if(state.banner?.until>state.tick){
      ctx.globalAlpha=Math.min(1,(state.banner.until-state.tick)/frames(12))
      rect(315,72,330,49,'#130f29ee');text(state.banner.title,480,92,17,'#ffe584');text(state.banner.detail,480,111,14,'#e4e4ff');ctx.globalAlpha=1
    }else if(state.clock<3*tickRate){
      rect(293,72,374,26,'#130f29db');text(state.room===1?'Approach chests, then step on the gold drop':Game.rooms[state.room-1].hint,480,90,13,'#ede0ff')
    }
    text(`${hero.role}  ${hero.hp}/${hero.max}`,24,27,18,'#fff1c8','left');rect(24,37,178,8,'#493752');rect(24,37,178*hero.hp/hero.max,8,'#5fdfad')
    radar(state,hero)
    const boss=state.enemies.find(enemy=>enemy.boss)
    text(`${state.room}/9 · ${Game.rooms[state.room-1].name.toUpperCase()}`,480,26,18)
    if(boss){rect(345,36,270,9,'#483149');rect(345,36,270*boss.hp/boss.max,9,'#ff5965')}
    else{
      const left=Math.max(0,Math.ceil((Game.assaultTicks-state.clock)/tickRate))
      const timer=state.finale?'FINAL WAVE':`${Math.floor(left/60)}:${String(left%60).padStart(2,'0')}`
      text(`${state.route} · ${timer} · ${state.kills} slain`,480,47,13,'#d2bfd6')
      rect(345,55,270,3,'#473e62');rect(345,55,270*(1-left/120),3,'#87eace')
    }
    const cd=value=>value?`${(value/tickRate).toFixed(1)}s`:'Ready'
    text(`[Q] ${Game.roles[hero.role].skill}: ${cd(hero.cd)}    [Space] Dodge: ${cd(hero.dodge)}`,18,526,15,'#ffda91','left')
    text('Team hits',526,526,14,'#ffe35a');text('Enemy hits',646,526,14,'#ff6576');text('+ Heal',755,526,14,'#85ff95');text('Shield',865,526,14,'#8fe3ff')
    if(!hero.hp)text('Down • Survive the wave to return',480,278,22)
  }
  return {draw,camera,portrait:name=>sprites[name].toDataURL()}
})()

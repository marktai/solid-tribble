const http=require('node:http')
const fs=require('node:fs')
const {randomUUID}=require('node:crypto')
const {WebSocketServer}=require('ws')
const Game=require('./game')
const server=http.createServer((req,res)=>{
  const path=req.url.split('?')[0]
  const file=path==='/'?'index.html':path.slice(1)
  if(!['index.html','art.js','game.js','client.js'].includes(file))return res.writeHead(404).end()
  res.setHeader('Content-Type',file.endsWith('js')?'text/javascript':'text/html; charset=utf-8')
  res.end(fs.readFileSync(`${__dirname}/${file}`))
})
const rooms=new Map()
const sockets=new WebSocketServer({server,maxPayload:1024})
sockets.on('error',error=>{
  console.error(`Cannot host Emberfall: ${error.message}`)
  if(error.code==='EPERM')console.error('Run Play.command from macOS Terminal with permission to listen on the local network.')
  if(error.code==='EADDRINUSE')console.error('Port is busy. Stop the previous host or choose another PORT.')
  process.exitCode=1
})
function snapshot(state){
  const heroes=state.heroes.map(({input,...hero})=>hero)
  const shots=state.shots.map(({x,y,dir,role,lit})=>({x,y,dir,role,lit}))
  const enemies=state.enemies.map(({id,x,y,r,type,hp,max,dir,flash,burn,boss,elite,root,slow,markUntil,bloomUntil,walk,windup})=>({id,x,y,r,type,hp,max,dir,flash,burn,boss,elite,root,slow,markUntil,bloomUntil,walk,windup}))
  return JSON.stringify({state:{...state,heroes,enemies,shots}},(_,value)=>
    typeof value==='number'&&!Number.isInteger(value)?Math.round(value*1000)/1000:value)
}
sockets.on('connection',(socket,request)=>{
  const room=request.url.slice(1)
  if(!/^[a-z0-9-]{1,48}$/i.test(room)||!['http://'+request.headers.host,'https://'+request.headers.host].includes(request.headers.origin))return socket.close(1008,'Invalid room or origin')
  const timeout=setTimeout(()=>socket.close(1008,'Join timed out'),5000)
  let peer
  socket.on('error',()=>socket.terminate())
  socket.on('pong',()=>{if(peer?.socket===socket)peer.alive=true})
  socket.on('message',data=>{
    let msg
    try{msg=JSON.parse(data)}catch{return}
    if(!peer){
      clearTimeout(timeout)
      if(msg?.version!==6)return socket.close(1008,'Game updated. Refresh this tab.')
      if(!rooms.has(room)&&rooms.size>=32)return socket.close(1008,'Unavailable room')
      if(!rooms.has(room))rooms.set(room,{state:Game.newRun(),peers:[]})
      const {state,peers}=rooms.get(room)
      peer=peers.find(member=>member.token===msg.token)
      if(peer?.socket)peer.socket.close(1008,'Room resumed in another tab')
      if(!peer){
        const hero=Game.join(state)
        if(!hero)return socket.close(1008,'Party full or already playing')
        state.bots=Math.min(state.bots,4-state.heroes.length)
        peer={hero,state};peers.push(peer)
      }
      peer.socket=socket;peer.token=randomUUID();peer.hero.bot=false;peer.hero.input={};peer.hero.auto=false;peer.limit=0;peer.alive=true
      peer.hero.disconnected=false
      socket.send(JSON.stringify({id:peer.hero.id,token:peer.token,state}))
    }else if(peer.socket===socket&&peer.limit++<8)Game.command(peer.state,peer.hero,msg)
  })
  socket.on('close',code=>{
    clearTimeout(timeout)
    if(peer&&peer.socket===socket){
      peer.socket=null;peer.until=peer.state.tick+(code===4001?0:30*Game.tickRate);peer.hero.input={};peer.hero.auto=false;peer.hero.disconnected=true
      if(peer.state.phase==='lobby')peer.hero.ready=false
    }
  })
})
function update(){
  for(const [name,{state,peers}] of rooms){
    for(const peer of [...peers]){
      peer.limit=0
      if(peer.socket?.ping&&state.tick%(5*Game.tickRate)===0){
        if(!peer.alive)peer.socket.terminate()
        else if(peer.socket.readyState===1){peer.alive=false;peer.socket.ping()}
      }
      if(!peer.socket&&peer.until<=state.tick){
        peers.splice(peers.indexOf(peer),1)
        if(['lobby','result'].includes(state.phase))state.heroes=state.heroes.filter(hero=>hero!==peer.hero)
        else {peer.hero.bot=true;peer.hero.disconnected=false}
      }
    }
    if(!peers.length){rooms.delete(name);continue}
    if(state.phase==='result')state.heroes.sort((first,second)=>Number(first.bot)-Number(second.bot))
    Game.tick(state)
    const snapshotRate=state.phase==='fight'?30:10
    if(state.tick%(Game.tickRate/snapshotRate)===0){
      const frame=snapshot(state)
      for(const {socket} of peers)if(socket?.readyState===1&&socket.bufferedAmount<16384)socket.send(frame)
    }
  }
}
function startClock(){
  let next=performance.now()+Game.stepMs
  function run(){
    const now=performance.now()
    for(let count=0;count<5&&next<=now;count++){
      update()
      next+=Game.stepMs
    }
    if(next<=now)next=now+Game.stepMs
    setTimeout(run,Math.max(1,Math.ceil(next-performance.now())))
  }
  run()
}
if(require.main===module){
  server.listen(Number(process.env.PORT||8080),process.env.HOST||'127.0.0.1',()=>{
    console.log('Emberfall:',server.address(),`${Game.tickRate} Hz`)
    startClock()
  })
}
module.exports={sockets,update}

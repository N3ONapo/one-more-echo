extends RefCounted
const HTML := """<!doctype html>
<html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">
<meta name="theme-color" content="#201b2a"><title>又一声 · 四响匣</title>
<style>
*{box-sizing:border-box;touch-action:none;user-select:none;-webkit-user-select:none;-webkit-touch-callout:none;-webkit-tap-highlight-color:transparent}
:root{color-scheme:dark;--ink:#122129;--paper:#ffebc5;--jade:#89e1ce;--gold:#f5bf73}
body{margin:0;background:#101d25;color:var(--paper);font:16px system-ui}
main{height:100vh;height:100dvh;max-width:1080px;margin:auto;padding:max(10px,env(safe-area-inset-top)) max(14px,env(safe-area-inset-right)) max(12px,env(safe-area-inset-bottom)) max(14px,env(safe-area-inset-left));display:flex;flex-direction:column;gap:10px;background:radial-gradient(ellipse at 30% 0%,#23434a,transparent 70%)}
header,#status,#tools{display:flex;align-items:center;gap:10px}
header{min-height:44px}strong{font:700 21px serif;letter-spacing:2px}
#link{color:var(--jade);font-size:13px;margin-right:auto}
#tools{gap:7px}#tools button{font-size:14px;min-height:42px;padding:0 14px}
button{background:#263d46;color:inherit;border:1px solid #46616a;border-radius:13px;font:600 17px system-ui;min-height:46px;padding:6px 10px;box-shadow:inset 0 -3px #081c2544}
button:active,#hit.down{background:#b74432;transform:scale(.97)}
#menu,#play{flex:1;min-height:0}
#menu{display:grid;grid-template-columns:1.25fr 1fr;gap:6vw;align-items:center;padding:0 4%}
#choices{display:flex;flex-direction:column;gap:7px;max-height:100%;overflow-y:auto;touch-action:pan-y;padding:3px}
#choices button{touch-action:pan-y;flex-shrink:0;text-align:left;display:flex;align-items:center;gap:14px;padding:8px 16px}
#choices button:before{content:'◆';font-size:10px;color:#73928f}
#choices button.sel,#special{background:var(--paper);color:#51372c;border-color:#ffca7e}
#choices button.sel:before{color:#bf432d}
#choices button:only-child{min-height:86px;justify-content:center;font-size:21px}
#pad{display:grid;grid-template-columns:repeat(3,1fr);grid-template-rows:repeat(3,1fr) .85fr;gap:6px;width:min(100%,38vh);max-height:100%;aspect-ratio:1/1.22;justify-self:center}
#pad button{min-height:0;padding:0;font-size:19px}
#pad #ok{background:#bd4937;border-color:#e37c52;font-size:17px}
#pad #back{grid-column:1/4;font-size:15px}
#status{background:#0d1b22;padding:9px 15px;border-radius:12px;justify-content:center;gap:8px}
i{flex:1;max-width:56px;height:12px;background:#3b5157;border-radius:4px}
i.full{background:var(--gold);box-shadow:inset 0 -3px #ca7b43}i.gold{background:#fff5ac;box-shadow:0 0 13px #ffc24d}
#beat{width:12px;height:12px;transform:rotate(45deg);background:#79564f;margin:0 6px}
#count{font-size:14px;min-width:44px;text-align:right}
#play{display:grid;grid-template-columns:38% 1fr;grid-template-rows:40px 1fr;gap:9px}
#status{grid-column:1/3}
#stick,#right{position:relative;display:grid;place-items:center;border-radius:24px;border:1px solid #38515a;background:#162b34;overflow:hidden;min-height:0}
#ring{width:min(25vw,46vh);aspect-ratio:1;border:2px solid #54747a;border-radius:50%;display:grid;place-items:center;background:radial-gradient(#273f47 37%,transparent 38%,transparent 66%,#29464d 67%)}
#knob{width:55%;height:55%;background:#3e6267;border:2px solid #8fc3b5;border-radius:100%;display:grid;place-items:center;font-weight:600;box-shadow:0 6px 14px #091c24}
#look{position:absolute;inset:0;background:radial-gradient(ellipse at 57% 42%,#2a4850,transparent 70%);display:grid;place-items:center;color:#a7cfc6;font-size:15px;padding:0 8% 12% 0}
#look span{pointer-events:none;text-align:center}
#look span:before{content:'⌖';display:block;font:38px system-ui}
#right button{position:absolute;border-radius:50%;width:clamp(60px,17vh,86px);aspect-ratio:1;min-height:0;padding:0}
#hit{right:5%;bottom:7%;width:clamp(84px,28vh,140px)!important;background:#b6412f;border:2px solid #f0965d;font:700 24px serif;box-shadow:inset 0 -6px #842d29,0 0 0 5px #d15c3533}
#hit.down{background:#ea6a3d}
#load{top:6%;right:7%;color:var(--gold)}
#dodge{bottom:6%;right:41%}
#talk{left:5%;bottom:7%;color:var(--jade)}
#gyro[aria-pressed=true]{color:var(--ink);background:var(--jade)}
#note{position:fixed;left:5%;right:5%;bottom:16%;background:#fff0cb;color:#301e2a;padding:14px;border-radius:12px;pointer-events:none;text-align:center;z-index:3}
.off #link{color:#ff9077}.off #play,.off #menu,.off #tools{opacity:.35;pointer-events:none}
[hidden]{display:none!important}
@media(orientation:portrait){
 #menu{grid-template-columns:1fr;grid-template-rows:minmax(0,1fr) auto;gap:12px;padding:0}
 #pad{width:min(72vw,31vh);aspect-ratio:1/1.05}
 #play{grid-template-columns:1fr;grid-template-rows:38px 1fr 1fr}
 #status{grid-column:auto}#right{grid-row:2}#ring{width:min(45vw,24vh)}
 #right button{width:min(16vw,9vh)}#hit{width:min(27vw,14vh)!important}
 #tools button{padding:0 8px;font-size:13px}#tools{gap:4px}
 header:has(#tools:not([hidden])) strong{display:none}
}
@media(max-height:420px){main{gap:6px;padding-top:5px;padding-bottom:7px}#choices{gap:5px}#choices button{min-height:44px;padding:5px 13px}#pad{width:min(100%,56vh)}#play{grid-template-rows:30px 1fr;gap:6px}#status{padding:4px}#right button{width:clamp(50px,16vh,72px)}#hit{width:clamp(75px,26vh,110px)!important}}
</style>
<main>
<header><strong id="title">四响匣</strong><span id="link">正在配对…</span><div id="tools" hidden><button id="gyro" aria-pressed="false">开启体感</button><button id="map" data-c="route_map">路线</button><button data-c="pause_game">Ⅱ 暂停</button></div></header>
<div id="note" role="status" hidden></div>
<div id="menu"><div id="choices"></div><div id="pad">
<button style="grid-column:2" data-key="up" aria-label="上">▲</button>
<button style="grid-column:1" data-key="left" aria-label="左">◀</button>
<button id="ok" data-key="accept">确认</button><button data-key="right" aria-label="右">▶</button>
<button style="grid-column:2" data-key="down" aria-label="下">▼</button>
<button id="back" data-key="back">↩ 返回</button>
</div></div>
<div id="play" hidden>
<div id="status"><span id="beat"></span><i></i><i></i><i></i><i></i><span id="count">— / 4</span></div>
<div id="stick"><div id="ring"><div id="knob">移动</div></div></div>
<div id="right">
<div id="look"><span>滑动转向</span></div>
<button id="hit">出手</button><button id="load" data-c="toggle_box">补匣</button><button id="dodge" data-c="dodge">闪避</button><button id="talk" data-c="interact">交互</button>
</div></div>
</main>
<script>
const $=id=>document.getElementById(id),key=location.hash.slice(1)
let ws,online=false,last=0,beat=-1,mode='',move='',retry
function send(msg){if(online && ws.readyState===1 && ws.bufferedAmount<4096)ws.send(msg)}
function offline(){
 stopGyro();revision=-1;online=false;move='';document.body.className='off';$('link').textContent=key?'连接中 · 请保持同一 Wi-Fi':'请重新扫码'
 for(const reset of resets)reset()
}
function connect(){
 offline();if(!key)return
 ws=new WebSocket((location.protocol==='https:'?'wss://':'ws://')+location.hostname+':'+(location.port?Number(location.port)+1:444)+'/')
 ws.onopen=()=>{last=Date.now();ws.send(key)}
 ws.onclose=()=>{offline();clearTimeout(retry);retry=setTimeout(connect,1100)}
 ws.onmessage=e=>{
  const s=JSON.parse(e.data);last=Date.now();online=true;document.body.className=''
  if(mode!==s.mode){for(const reset of resets)reset();prev=0}
  mode=s.mode
  const playing=mode==='playing'
  $('menu').hidden=playing;$('play').hidden=$('tools').hidden=!playing
  $('link').textContent='● 已连接'
  $('title').textContent=playing?'四响匣':s.menu?.title||'换场中'
  if(!playing){renderMenu(s.menu);return}
  $('map').hidden=!s.map
  $('hit').textContent=s.explore?'交互':'出手'
  $('talk').hidden=!!s.explore
  $('load').hidden=!!s.explore&&!s.tea
  $('load').textContent=s.explore?'试拍':'补匣'
  $('look').firstElementChild.textContent=s.explore?'滑动环顾':'滑动瞄准 · 轻点出手'
  $('count').textContent=s.loading?'补匣中':s.slots.length+' / 4'
  document.querySelectorAll('i').forEach((el,i)=>el.className=i>=s.slots.length?'':s.slots[i]?'gold':'full')
  if(beat!==s.beat && s.beat>=0)$('beat').animate([{background:'#a1ffe7',boxShadow:'0 0 16px #76ffcc'},{background:'#79564f'}],260)
  beat=s.beat
 }
}
let revision=-1
function menuKey(key,rev=revision){if(mode!=='playing')send('menu '+rev+' '+key)}
for(const b of document.querySelectorAll('[data-key]'))b.onclick=()=>menuKey(b.dataset.key)
function renderMenu(m){
 const list=$('choices')
 if(!m){list.replaceChildren();revision=-1;return}
 if(revision!==m.rev){
  revision=m.rev;list.replaceChildren()
  const add=(text,cmd)=>{
   const b=document.createElement('button');b.textContent=text
   b.onclick=()=>menuKey(cmd,m.rev);list.append(b);return b
  }
  m.items.forEach((text,i)=>add(text,i))
  if(m.special)add(m.special,mode==='opening'?'space':m.special==='下一项'?'next':'accept').id='special'
  if(mode==='opening')add('跳过序幕','accept')
  if(!list.children.length)add('继续','accept')
  $('back').hidden=m.title==='主菜单'||m.title==='又一声'
  $('ok').textContent=mode==='opening'?'跳过':'确认'
  list.scrollTop=0
 }
 for(const [i,b] of Array.from(list.children).entries()){
  if(i===m.focus&&!b.classList.contains('sel'))b.scrollIntoView({block:'nearest'})
  b.classList.toggle('sel',i===m.focus)
 }
}
const resets=[]
function pad(el,start,drag,end){
 let id=null
 function reset(e){if(id!==null){id=null;end(e)}}
 resets.push(reset)
 el.onpointerdown=e=>{if(id!==null||!online)return;id=e.pointerId;el.setPointerCapture(id);start(e)}
 el.onpointermove=e=>{if(e.pointerId===id)drag(e)}
 el.onpointerup=el.onpointercancel=el.onlostpointercapture=e=>{if(e.pointerId===id)reset(e)}
}
const noop=()=>{}
for(const b of document.querySelectorAll('[data-c]'))pad(b,()=>send(b.dataset.c),noop,noop)
let fired=false,origin=0
function strike(){if(!fired){fired=true;if(mode==='playing')send($('talk').hidden?'interact':'primary')}}
pad($('hit'),e=>{
 fired=false;origin=e.clientY;$('hit').classList.add('down')
 if(origin<$('hit').getBoundingClientRect().bottom-$('hit').clientHeight*.30)strike()
},e=>{if(origin-e.clientY>24)strike()},e=>{
 if(e?.type==='pointerup')strike()
 $('hit').classList.remove('down')
})
let x,y,travel,started
pad($('look'),e=>{x=e.clientX;y=e.clientY;travel=0;started=performance.now()},e=>{
 const dx=e.clientX-x,dy=e.clientY-y;x=e.clientX;y=e.clientY;travel+=Math.hypot(dx,dy);send('look '+dx*3+' '+dy*3)
},e=>{
 if(e?.type==='pointerup'&&travel<7&&performance.now()-started<240&&mode==='playing')send('primary')
})
function steer(e){
 const r=$('ring').getBoundingClientRect(),dx=e.clientX-r.left-r.width/2,dy=e.clientY-r.top-r.height/2
 const radius=r.width*.32,len=Math.hypot(dx,dy),scale=len<radius*.13?Infinity:Math.max(radius,len),a=dx/scale,b=dy/scale
 $('knob').style.transform='translate('+a*radius+'px,'+b*radius+'px)'
 move='move '+a.toFixed(3)+' '+b.toFixed(3);send(move)
}
pad($('stick'),steer,steer,()=>{move='';$('knob').style.transform='';send('move 0 0')})
setInterval(()=>{if(move)send(move)},110)
setInterval(()=>{if(ws?.readyState===1 && Date.now()-last>3200)ws.close();else send('ping')},850)
document.oncontextmenu=e=>e.preventDefault()
let active=false,attempt=0,prev=0,watch,notice,lastSample=0
function inform(text){
 $('note').textContent=text;$('note').hidden=false;clearTimeout(notice)
 notice=setTimeout(()=>$('note').hidden=true,3800)
}
function stopGyro(){
 attempt++;active=false;prev=0;clearInterval(watch)
 window.removeEventListener('devicemotion',motion)
 $('gyro').textContent='开启体感';$('gyro').setAttribute('aria-pressed','false')
}
function motion(e){
 const r=e.rotationRate
 if(!r||!Number.isFinite(r.beta)||!Number.isFinite(r.gamma))return
 const now=performance.now(),dt=(now-prev)/1000
 lastSample=now
 if(!active){
  active=true;$('gyro').textContent='关闭体感';$('gyro').setAttribute('aria-pressed','true')
  inform('体感已开启 · 转动手机微调，滑动仍可用')
 }
 const ready=prev>0;prev=now
 if(!ready||dt<=0||dt>.1||mode!=='playing'||document.hidden)return
 const angle=(screen.orientation?.angle??window.orientation??0)*Math.PI/180
 const c=Math.cos(angle),s=Math.sin(angle)
 const pitch=r.beta*c-r.gamma*s,yaw=r.gamma*c+r.beta*s
 const pixels=v=>Math.abs(v)<1.2?0:Math.max(-48,Math.min(48,v*dt*8))
 const dx=pixels(-yaw),dy=pixels(-pitch)
 if(dx||dy)send('look '+dx.toFixed(2)+' '+dy.toFixed(2))
}
$('gyro').onclick=async()=>{
 if(active||$('gyro').textContent==='检测中'){stopGyro();inform('已关闭体感，继续滑动瞄准');return}
 if(!online){inform('请先连接游戏');return}
 if(!window.isSecureContext){inform('此 Wi-Fi 页面不支持体感。可继续触控，或在电脑选择 USB 体感连接。');return}
 const sensor=window.DeviceMotionEvent
 if(!sensor){inform('浏览器未提供体感，请继续滑动瞄准');return}
 const id=++attempt
 $('gyro').textContent='检测中'
 try{
  if(typeof sensor.requestPermission==='function' && await sensor.requestPermission()!=='granted')throw Error()
  if(id!==attempt||!online||document.hidden)return
  lastSample=performance.now()
  window.addEventListener('devicemotion',motion)
  watch=setInterval(()=>{if(performance.now()-lastSample>2000){stopGyro();inform('未收到陀螺仪数据，已恢复触控')}},500)
 }catch{if(id===attempt){stopGyro();inform('未授权体感，仍可使用触控')}}
}
document.onvisibilitychange=()=>{if(document.hidden){stopGyro();for(const reset of resets)reset()}}

window.onpagehide=()=>ws?.close()
connect()
</script></html>"""

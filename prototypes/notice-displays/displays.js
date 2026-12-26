{
const U=['very_low','low','normal','high','emergency'],UN={very_low:'Very low',low:'Low',normal:'Normal',high:'High',emergency:'Emergency'};
const CATS={combat:'Combat',group:'Group',loot:'Loot',money:'Sales and money',quests:'Quests',world:'Rares and world events',skills:'Skills and reputation',supplies:'Supplies and cooldowns',addons:'Addon messages',other:'Other'};
const NOTES=[['Swing timer','combat','high','Enemy casts Shadow Bolt','Interrupt is ready'],['DontDoThat','combat','emergency','You are pulling a second group',''],['Raid helper','group','normal','2 players are not ready','Food is missing'],['KeepThat','loot','low','Kept 4 Runecloth','12 short of your goal'],['SellThat','money','normal','3 auctions sold','You earned 4g 20s'],['Quest guide','quests','normal','Quest ready to turn in','Goldshire'],['Rare finder','world','high','Rare seen nearby','Silverpine Forest'],['Trainer list','skills','low','2 new skills to train',''],['ClosestVendor','supplies','normal','You are low on water','4 left'],['Bag addon','addons','low','A new version is available',''],['Test addon','other','normal','Something else','']];
const SPOTS=[[50,30],[18,34],[82,44],[18,6],[50,74],[82,72],[18,66]];
const fresh=()=>({shared:{x:82,y:4,size:100,see:90},displays:{},cats:{},addons:{},open:null,mode:'ok',busy:false});
let S=fresh(),old=null;
const $=s=>document.querySelector(s),esc=s=>String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/"/g,'&quot;');
const save=()=>{old=JSON.stringify(S)},say=t=>{$('#said').textContent=t;$('#undo').hidden=!old};
const cat=c=>S.cats[c]||{},where=c=>S.displays[cat(c).display]?cat(c).display:null;
const catOf=n=>S.addons[n[0]]?.cat||n[1];
const users=id=>Object.keys(CATS).filter(c=>where(c)===id);
const title=id=>id?users(id).map(c=>CATS[c]).join(', '):Object.keys(S.displays).length?'Everything else':'All notices';
function level(n){const m=cat(catOf(n)).max;return m&&U.indexOf(n[2])>U.indexOf(m)?m:n[2]}
function screen(){
 const box=$('#screen');box.innerHTML='<div class="ui" style="left:10px;top:10px">Your character</div><div class="ui" style="left:50%;translate:-50% 0;bottom:8px">Action bars</div><div class="ui" style="left:10px;bottom:8px;width:210px;height:74px">Chat</div><div class="hero"></div>';
 for(const id of [null,...Object.keys(S.displays)]){
  const d=id?S.displays[id]:S.shared,look=id&&d.own?d:S.shared;
  const all=NOTES.filter(n=>where(catOf(n))===id&&!cat(catOf(n)).muted&&!S.addons[n[0]]?.muted).sort((a,b)=>U.indexOf(level(b))-U.indexOf(level(a)));
  const el=document.createElement('div');el.className='place';el.tabIndex=0;el.setAttribute('role','group');el.setAttribute('aria-label',title(id)+'. Drag, or use the arrow keys, to move');
  el.style.cssText='left:'+d.x+'%;top:'+d.y+'%;scale:'+look.size/100;
  el.innerHTML='<b>'+esc(title(id))+'</b><div style="opacity:'+look.see/100+'">'+all.slice(0,S.busy?3:2).map(n=>'<div class="toast '+level(n)+'"><i></i><div class="ic">'+esc(n[0][0])+'</div><div><p>'+esc(n[3])+'</p><p>'+esc(n[4]||n[0])+'</p></div></div>').join('')+'</div>'+(all.length?'':'<small>Nothing is shown here</small>');
  const put=(x,y)=>{d.x=Math.max(8,Math.min(92,x));d.y=Math.max(0,Math.min(88,y));el.style.left=d.x+'%';el.style.top=d.y+'%'};
  if(S.mode==='ok'){
   el.onpointerdown=e=>{save();el.setPointerCapture(e.pointerId);const r=box.getBoundingClientRect(),x=d.x,y=d.y,a=e.clientX,b=e.clientY;el.onpointermove=m=>put(x+(m.clientX-a)/r.width*100,y+(m.clientY-b)/r.height*100);el.onpointerup=()=>{el.onpointermove=el.onpointerup=null;if(d.x!==x||d.y!==y)say(title(id)+': moved')}};
   el.onkeydown=e=>{const k={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[e.key];if(k){e.preventDefault();save();put(d.x+k[0],d.y+k[1]);say(title(id)+': moved')}};
  }
  box.append(el);
 }
}
const seg=(act,now,list)=>'<div class="seg">'+list.map(([v,t])=>'<button data-a="'+act+'" data-v="'+esc(v)+'" aria-pressed="'+(v===now)+'">'+esc(t)+'</button>').join('')+'</div>';
const slide=(id,what,label,v,a,b)=>'<div class="row"><em>'+label+'</em><input type="range" aria-label="'+label+'" data-r="'+what+'" data-d="'+(id||'')+'" min="'+a+'" max="'+b+'" step="5" value="'+v+'"><output>'+v+'%</output></div>';
function state(c){const k=cat(c),out=[];if(k.muted)return 'Muted';const id=where(c);if(id){const o=users(id).filter(x=>x!==c).map(x=>CATS[x]);out.push(o.length?'With '+o.join(', '):'Own place')}if(k.max)out.push('At most '+UN[k.max].toLowerCase());return out.join(' · ')||'With all others'}
function details(c){
 const k=cat(c),id=where(c),d=S.displays[id],others=Object.keys(S.displays).filter(x=>x!==id||users(x).length>1);
 let h='<div class="row"><em>Show on screen</em>'+seg('mute',k.muted?'1':'0',[['0','Yes'],['1','Mute']])+'</div>';
 if(k.muted)return h+'<p class="dim">Muted notices are still saved. Find them in the history with “Show hidden”.</p>';
 const alone=id&&users(id).length===1;
 h+='<div class="row"><em>Where</em>'+seg('where',alone?'new':id||'',[['','With all others'],['new','Own place'],...others.map(x=>[x,'With '+users(x).filter(y=>y!==c).map(y=>CATS[y]).join(', ')])])+'</div>';
 if(d){h+='<div class="row"><em>Look</em>'+seg('own',d.own?'1':'0',[['0','Like all notices'],['1','Its own']])+'</div>';if(d.own)h+=slide(id,'size','Size',d.size,60,160)+slide(id,'see','Opacity',d.see,30,100)}
 return h+'<div class="row"><em>Highest urgency</em><select data-m="'+c+'" aria-label="Highest urgency"><option value="">As sent</option>'+U.slice(0,4).map(u=>'<option value="'+u+'"'+(k.max===u?' selected':'')+'>'+UN[u]+'</option>').join('')+'</select></div>';
}
function page(){
 if(S.mode==='none'){$('#main').innerHTML='<h2>On screen</h2><p class="warn">None of your addons sends shared notices yet, so there is nothing to place. The history works as before.</p>';return}
 let h='<h2>On screen</h2>'+(S.mode==='newer'?'<p class="warn">A newer version of LibThatThat saved these settings. You can see them here, but not change them. Update MissedThat to change them.</p>':'');
 h+='<fieldset'+(S.mode==='newer'?' disabled':'')+'><h3>All notices</h3>'+slide('','size','Size',S.shared.size,60,160)+slide('','see','Opacity',S.shared.see,30,100);
 h+='<h3>By category</h3>'+Object.keys(CATS).map(c=>'<button class="cat" data-c="'+c+'" aria-expanded="'+(S.open===c)+'">'+CATS[c]+'<span class="'+(where(c)||cat(c).muted?'own':'')+'">'+esc(state(c))+'</span><span>'+(S.open===c?'−':'+')+'</span></button>'+(S.open===c?'<div class="body">'+details(c)+'</div>':'')).join('');
 h+='<h3 style="margin-top:22px">By addon</h3>'+['SellThat','KeepThat','DontDoThat','ClosestVendor'].map(a=>{const n=NOTES.find(x=>x[0]===a);return '<div class="row"><em>'+a+'</em><select data-s="'+a+'" aria-label="Category of '+a+'"><option value="">As sent ('+CATS[n[1]]+')</option>'+Object.keys(CATS).map(c=>'<option value="'+c+'"'+(S.addons[a]?.cat===c?' selected':'')+'>'+CATS[c]+'</option>').join('')+'</select>'+seg('addon:'+a,S.addons[a]?.muted?'1':'0',[['0','Show'],['1','Mute']])+'</div>'}).join('');
 if(Object.keys(S.displays).length)h+='<div class="row" style="margin-top:22px"><button data-a="reset" data-v="">Put everything back in one place</button><span class="dim">Mutes and limits stay.</span></div>';
 $('#main').innerHTML=h+'</fieldset>';
}
function tidy(){for(const id of Object.keys(S.displays))if(!users(id).length)delete S.displays[id]}
function draw(){tidy();page();screen()}
function set(c,f){S.cats[c]={...cat(c),...f}}
function separate(c){const taken=Object.values(S.displays),spot=SPOTS.find(([x,y])=>[S.shared,...taken].every(d=>Math.abs(d.x-x)>20||Math.abs(d.y-y)>20))||[50,40];const id='d'+Date.now()+c;S.displays[id]={x:spot[0],y:spot[1],size:S.shared.size,see:S.shared.see,own:false};set(c,{display:id})}
const keepFocus=f=>{const a=document.activeElement,q=a?.dataset?.a?'[data-a="'+a.dataset.a+'"][data-v="'+a.dataset.v+'"]':a?.dataset?.c?'[data-c="'+a.dataset.c+'"]':null;f();if(q)document.querySelector(q)?.focus()};
$('#main').onclick=e=>{const b=e.target.closest('button');if(!b)return;keepFocus(()=>{
 if(b.dataset.c){S.open=S.open===b.dataset.c?null:b.dataset.c;return draw()}
 const {a,v}=b.dataset,c=S.open;save();
 if(a==='mute'){set(c,{muted:v==='1'});say(CATS[c]+(v==='1'?': muted':': shown again'))}
 else if(a==='where'){if(v==='new')separate(c);else set(c,{display:v||null});tidy();say(CATS[c]+': '+state(c).toLowerCase())}
 else if(a==='own'){S.displays[where(c)].own=v==='1';say(CATS[c]+(v==='1'?': its own look':': looks like all notices'))}
 else if(a==='reset'){S.displays={};say('Everything is in one place again')}
 else if(a.startsWith('addon:')){const n=a.slice(6);S.addons[n]={...S.addons[n],muted:v==='1'};say(n+(v==='1'?': muted':': shown again'))}
 draw()})};
$('#main').oninput=e=>{const t=e.target;if(!t.dataset.r)return;const d=t.dataset.d?S.displays[t.dataset.d]:S.shared;d[t.dataset.r]=+t.value;t.nextElementSibling.textContent=t.value+'%';screen()};
$('#main').onpointerdown=e=>{if(e.target.dataset.r)save()};
$('#main').onchange=e=>{const t=e.target;if(t.dataset.r)return say('Saved');save();if(t.dataset.m){set(t.dataset.m,{max:t.value||null});say(CATS[t.dataset.m]+': '+(t.value?'at most '+UN[t.value].toLowerCase():'as sent'))}
 if(t.dataset.s){S.addons[t.dataset.s]={...S.addons[t.dataset.s],cat:t.value||null};say(t.dataset.s+': '+(t.value?CATS[t.value]:'as sent'))}draw()};
$('#undo').onclick=()=>{S=JSON.parse(old);old=null;draw();say('Undone')};
const TRY={'Start again':()=>{S=fresh()},'Combat in the middle':()=>{S=fresh();separate('combat');const d=S.displays[where('combat')];d.own=true;d.size=125;S.open='combat'},'Three places':()=>{S=fresh();separate('combat');separate('loot');set('money',{display:where('loot')});S.open='money'},'Many notices':()=>{S.busy=!S.busy},'No addon sends notices':()=>{S=fresh();S.mode='none'},'Settings from a newer version':()=>{S=fresh();separate('combat');S.mode='newer'}};
for(const t in TRY){const b=document.createElement('button');b.textContent=t;b.onclick=()=>{old=null;TRY[t]();draw();say(t)};$('#try').append(b)}
draw();say('');
}

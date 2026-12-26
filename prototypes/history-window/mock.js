{
const U=['very_low','low','normal','high','emergency'],UN={very_low:'Very low',low:'Low',normal:'Normal',high:'High',emergency:'Emergency'};
const TY={event:'Event',question:'Question',error:'Error',status:'Addon status',update:'Update available',reply:'Command reply'};
const TH=['Loot','Sales and money','Quests','Rares and world events','Combat','Group','Skills and reputation','Supplies and cooldowns','Addon messages'];
const SRC={ltt:['LibThatThat notices','Addons that use the shared notices. The most exact source.'],chat:['Chat lines','Lines addons print to chat. Never player chat or whispers.'],popup:['Pop-up questions','Windows from addons that ask you something.'],aceconsole:['AceConsole messages','Gives a reliable addon name.'],error:['Error text','Short lines near the top of the screen.'],raid:['Raid warnings','Large text in the middle of the screen.'],libsink:['LibSink messages','A few addons use this.'],libtoast:['LibToast messages','Few addons use this.']};
const HOW={ltt:'LibThatThat notice',chat:'Chat line',popup:'Pop-up question',aceconsole:'Chat line through AceConsole',error:'Error text',raid:'Raid warning',libsink:'LibSink message',libtoast:'LibToast message'};
const COL={SellThat:'#8a6a1f',KeepThat:'#2f6b52',DontDoThat:'#8a3030',ClosestVendor:'#3b5f86',Questie:'#9a7a12',Auctionator:'#5b4a8a',DBM:'#7d2a2a',Spy:'#8c4a1c',Bagnon:'#4c6b2f',SilverDragon:'#5a6a78'};
let n=0;const E=(ago,addon,how,type,urg,title,text='',o={})=>({id:++n,ago,addon,how,type,urg,title,text,times:o.times||[ago],...o});
const seed=()=>[
E(2,'SellThat','ltt','event','normal','3 auctions sold','You earned 4g 20s. Mail is waiting.',{theme:'Sales and money',shown:'Shown on screen'}),
E(6,'DBM','raid','event','high','Molten Blast soon','',{theme:'Combat'}),
E(9,'KeepThat','ltt','event','low','Kept 4 Runecloth','You are 12 short of your goal.',{theme:'Supplies and cooldowns',shown:'Waited for combat, then shown'}),
E(14,'SilverDragon','libsink','event','high','Rare seen: Gorefang','Silverpine Forest, 57, 24',{theme:'Rares and world events'}),
E(18,'ClosestVendor','ltt','event','very_low','Repair vendor nearby','Innkeeper Allison sells food too.',{theme:'Supplies and cooldowns',shown:'Never shown. The screen was busy.'}),
E(21,'Bagnon','popup','question','normal','Reset all bag settings?','This cannot be undone.'),
E(26,'Questie','aceconsole','status','normal','Quest data finished loading','',{times:[26,71,133]}),
E(33,null,'chat','event','normal','Your reagents are running low','Fewer than 5 Symbols of Kings left.'),
E(38,'DontDoThat','ltt','event','emergency','You are about to delete a kept item','Truefaith Vestments',{shown:'Shown on screen'}),
E(96,'Auctionator','chat','event','normal','Scan complete','12,480 auctions checked.',{theme:'Sales and money',times:[96,210,388]}),
E(104,'Spy','error','event','high','Enemy player detected','',{theme:'Combat',times:[104,109,111,118]}),
E(140,'Questie','chat','update','low','A new version of Questie is available','Get it from your addon manager.'),
E(151,'DBM','chat','reply','normal','DBM commands: /dbm lock, /dbm unlock, /dbm pull','You typed /dbm help.'),
E(420,'SellThat','ltt','event','normal','2 auctions expired','Bolt of Runecloth, Mooncloth',{theme:'Sales and money',shown:'Shown on screen'}),
E(1510,'Bagnon','chat','error','normal','Could not sort the bank','Open the bank and try again.'),
E(1530,'Auctionator','chat','status','low','Prices older than 7 days were removed','')];
const pool=[['SellThat','ltt','event','normal','1 auction sold','Arcanite Bar, 38g',{theme:'Sales and money',shown:'Shown on screen'}],['Spy','error','event','high','Enemy player detected','',{theme:'Combat'}],['KeepThat','ltt','event','low','Kept 2 Mageweave Cloth','Goal reached.',{shown:'Waited for combat, then shown'}],[null,'chat','event','normal','Flask runs out in 5 minutes','']];
let S;const fresh=()=>({all:seed(),looked:45,open:true,by:'time',q:'',type:'',urg:'',addon:'',theme:'',hidden:false,sel:null,page:'list',rules:{},off:{},shut:{},scope:'addon',undo:null,p:0});
S=fresh();
const $=s=>document.querySelector(s),esc=s=>String(s??'').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/"/g,'&quot;');
const like=e=>(e.addon||'?')+'|'+e.title.replace(/[0-9]+/g,'#');
const rule=(e,k)=>S.rules[like(e)]?.[k]??S.rules[e.addon||'?']?.[k];
const urg=e=>rule(e,'urg')||e.urg,theme=e=>rule(e,'theme')??e.theme??'';
const why=e=>rule(e,'mute')?'Hidden by your rule':e.type==='reply'?'Command reply':'';
const isNew=e=>e.ago<S.looked;
const when=a=>a<1?'now':a<60?Math.round(a)+' min ago':a<1440?Math.floor(a/60)+' h ago':'yesterday';
const name=e=>e.addon||'Unknown addon';
function match(e){const q=S.q.trim().toLowerCase();return (S.hidden||!why(e))&&(!S.type||e.type===S.type)&&(!S.urg||U.indexOf(urg(e))>=U.indexOf(S.urg))&&(!S.addon||name(e)===S.addon)&&(!S.theme||theme(e)===S.theme)&&(!q||(e.title+' '+e.text+' '+name(e)+' '+theme(e)).toLowerCase().includes(q))}
function rows(list){const out=[];for(const e of list){if(rule(e,'group')===false&&e.times.length>1)for(const t of e.times)out.push({...e,ago:t,times:[t],key:e.id+'-'+t});else out.push({...e,key:String(e.id)})}return out.sort((a,b)=>a.ago-b.ago)}
function row(e){const h=why(e),d=[e.text,h].filter(Boolean).join(' · ');
 return '<button class="r '+urg(e)+(isNew(e)?' new':'')+(h?' hid':'')+'" id="r'+e.key+'" data-id="'+e.id+'" aria-pressed="'+(S.sel===e.id)+'"><i></i><span class="ic" style="background:'+(COL[e.addon]||'#444')+'">'+esc((e.addon||'?')[0])+'</span><span><p class="t">'+(isNew(e)?'<span class="dot" role="img" aria-label="New"></span>':'')+esc(e.title)+(e.times.length>1?' <span class="d">×'+e.times.length+'</span>':'')+'</p><p class="d">'+(esc(d)||'&nbsp;')+'</p></span><span class="m">'+esc(name(e))+'<br>'+when(e.ago)+'</span></button>'}
const opt=(v,l,c)=>'<option value="'+esc(v)+'"'+(v===c?' selected':'')+'>'+esc(l)+'</option>';
const pick=(id,label,all,list,c)=>'<select id="'+id+'" aria-label="'+label+'">'+opt('',all,c)+list.map(([v,l])=>opt(v,l,c)).join('')+'</select>';
const filtered=()=>S.type||S.urg||S.addon||S.theme||S.q;
function body(){const shown=rows(S.all.filter(match));
 if(!S.all.length)return '<div class="none"><h3>Nothing recorded yet</h3>Notices from your addons will appear here. They are kept for 7 days.</div>';
 if(!shown.length)return '<div class="none"><h3>No notices match</h3><button data-do="clear">Clear search and filters</button></div>';
 if(S.by==='addon'){const g={};for(const e of shown)(g[name(e)]??=[]).push(e);
  return Object.entries(g).map(([k,l])=>{const nw=l.filter(isNew).length;return '<button class="grp" data-grp="'+esc(k)+'" aria-expanded="'+!S.shut[k]+'">'+(S.shut[k]?'▸ ':'▾ ')+esc(k)+' ('+l.length+(nw?', '+nw+' new':'')+')</button>'+(S.shut[k]?'':l.map(row).join(''))}).join('')}
 let out='',cut=false,anyNew=shown.some(isNew);for(const e of shown){if(!cut&&!isNew(e)){cut=true;out+='<div class="sep">'+(anyNew?'You last looked here':'Nothing new since you last looked')+'</div>'}out+=row(e)}return out}
function drawer(){const e=S.all.find(x=>x.id===S.sel);if(!e)return '';const key=S.scope==='like'?like(e):(e.addon||'?'),r=S.rules[key]||{};
 const seg=(k,list,cur)=>'<div class="seg" role="group">'+list.map(([v,l])=>'<button id="s-'+k+'-'+v+'" data-rule="'+k+'" data-val="'+v+'" aria-pressed="'+(String(cur)===v)+'">'+l+'</button>').join('')+'</div>';
 return '<div class="dr" role="region" aria-label="Notice details"><button data-do="back">Back to list</button><h3>'+esc(e.title)+'</h3>'+(e.text?'<p>'+esc(e.text)+'</p>':'')+'<p class="dim">'+(e.addon?'From '+esc(e.addon):'The sender could not be found')+'. '+HOW[e.how]+'.</p><p class="dim">'+TY[e.type]+', '+UN[urg(e)].toLowerCase()+' urgency'+(theme(e)?', '+esc(theme(e)):'')+'.</p>'+(e.shown?'<p class="dim">'+esc(e.shown)+'</p>':'')+'<p class="dim">Seen '+e.times.map(when).join(', ')+'.</p>'
 +'<h4>Your rules</h4>'+(e.addon?'<div class="seg" role="group"><button data-scope="addon" aria-pressed="'+(S.scope==='addon')+'">Everything from '+esc(e.addon)+'</button><button data-scope="like" aria-pressed="'+(S.scope==='like')+'">Only lines like this</button></div>':'<p class="dim">Applies to lines like this, because the sender is unknown.</p>')
 +'<span class="lab">In the history</span>'+seg('mute',[['false','Show'],['true','Hide']],!!r.mute)
 +'<span class="lab">Repeats</span>'+seg('group',[['true','Group'],['false','List each one']],r.group!==false)
 +'<label class="lab" for="rurg">Urgency</label>'+pick('rurg','Urgency','As sent ('+UN[e.urg].toLowerCase()+')',U.map(u=>[u,UN[u]]),r.urg||'')
 +'<label class="lab" for="rtheme">Category</label>'+pick('rtheme','Category',e.theme?'As set ('+e.theme+')':'None',TH.map(t=>[t,t]),r.theme||'')
 +(e.how==='ltt'?'<p class="dim" style="margin-top:14px">To change what appears on screen, use the shared notice settings in LibThatThat.</p>':'')+'</div>'}
function settings(){return '<div class="set list"><button data-do="list">Back to history</button><h3>What to record</h3>'+Object.entries(SRC).map(([k,[a,b]])=>'<label><input type="checkbox" id="src-'+k+'" data-src="'+k+'"'+(S.off[k]?'':' checked')+'><span>'+a+'<small>'+b+'</small></span></label>').join('')+'<h3 style="margin-top:20px">Kept on this computer</h3><p>'+S.all.length+' of 5,000 notices. Older than 7 days are removed. Player chat, whispers and protected text are never saved.</p><button data-do="wipe">Delete history for this character</button></div>'}
function render(keep){const f=document.activeElement?.id,sl=document.activeElement?.selectionStart,top=$('.list')?.scrollTop||0;
 const vis=S.all.filter(e=>!why(e)),nw=vis.filter(isNew),hid=S.all.length-vis.length;
 $('#win').hidden=!S.open;$('#closed').hidden=S.open;$('#badge').textContent=nw.length||'';$('#launcher').setAttribute('aria-label',nw.length+' new notices. '+(S.open?'Close':'Open')+' MissedThat');
 $('#count').textContent=nw.length?nw.length+' new':'Nothing new';
 if(S.page==='set'){$('#main').innerHTML=settings();$('.list').scrollTop=top;return}
 const urgent=nw.filter(e=>U.indexOf(urg(e))>2).length,qs=nw.filter(e=>e.type==='question').length,ads=new Set(nw.map(name)).size;
 const addons=[...new Set(S.all.map(name))].sort(),themes=[...new Set(S.all.map(theme).filter(Boolean))].sort();
 $('#main').innerHTML=(nw.length?'<div class="sum">Since you last looked, '+when(S.looked)+': <b>'+nw.length+' new</b> from '+ads+' addon'+(ads===1?'':'s')+(urgent?', <b>'+urgent+' urgent</b>':'')+(qs?', '+qs+' question'+(qs===1?'':'s'):'')+'</div>':'')
 +'<div class="tools"><input type="search" id="q" placeholder="Search" aria-label="Search" value="'+esc(S.q)+'"><button id="bt" data-by="time" aria-pressed="'+(S.by==='time')+'">By time</button><button id="ba" data-by="addon" aria-pressed="'+(S.by==='addon')+'">By addon</button>'
 +pick('fa','Addon','All addons',addons.map(a=>[a,a]),S.addon)+pick('ft','Type','All types',Object.entries(TY),S.type)+pick('fu','Urgency','Any urgency',U.slice(1).map(u=>[u,UN[u]+(u==='emergency'?'':' or higher')]),S.urg)+pick('fh','Category','All categories',themes.map(t=>[t,t]),S.theme)+(filtered()?'<button data-do="clear" id="clr">Clear</button>':'')+'</div>'
 +'<div class="list" id="list">'+body()+'</div><div class="foot">'+(S.undo?'<span>'+esc(S.undo.text)+'</span><button data-do="undo">Undo</button>':'<span>'+(hid?hid+' hidden: command replies and your rules':'Nothing is hidden')+'</span>'+(hid?'<button id="hid" data-do="hidden" aria-pressed="'+S.hidden+'">'+(S.hidden?'Hide them':'Show hidden')+'</button>':''))+'</div>'+drawer();
 if(keep!==false)$('.list').scrollTop=top;if(f&&document.getElementById(f)){const el=document.getElementById(f);el.focus({preventScroll:true});if(f==='q'&&sl!=null)el.setSelectionRange(sl,sl)}
 window.claude?.hot?.snapshot?.(()=>S)}
function setRule(k,v){const e=S.all.find(x=>x.id===S.sel),key=S.scope==='like'||!e.addon?like(e):e.addon,old=JSON.stringify(S.rules);const r=S.rules[key]??={};if(v===''||v===undefined)delete r[k];else r[k]=v;
 const who=key===e.addon?e.addon:'Lines like this';S.undo={rules:old,text:k==='mute'?(v?who+' hidden from the history':who+' shown again'):'Rule saved'};render()}
const say=t=>$('#said').textContent=t;
function arrive(k){const o=pool[S.p++%pool.length];if(S.off[o[1]]){say(SRC[o[1]][0]+' are turned off, so a notice was not recorded.');return}const old=S.all.find(e=>e.addon===o[0]&&e.title===o[4]);if(old){old.ago=0;old.times.unshift(0)}else S.all.push(E(0,...o.slice(0,6),{...o[6]}));say('A notice arrived.')}
const shut=()=>{S.open=false;S.looked=0;S.sel=null;S.undo=null};
const tries={'A notice arrives':()=>{for(const e of S.all){e.ago+=1;e.times=e.times.map(t=>t+1)}S.looked+=1;arrive()},'Come back 2 hours later':()=>{shut();for(const e of S.all){e.ago+=120;e.times=e.times.map(t=>t+120)}S.looked=120;for(let i=0;i<4;i++)arrive();S.all.slice(-3).forEach((e,i)=>{if(e.ago===0){e.ago=12+i*31;e.times[0]=e.ago}});S.open=true;S.page='list';say('You closed the window, and came back 2 hours later.')},'Nothing new':()=>{S.looked=0;S.open=true;S.page='list';say('You already looked at everything.')},'First login, empty':()=>{S=fresh();S.all=[];say('A new character with no history.')},'Long text':()=>{for(const e of S.all){e.ago+=1;e.times=e.times.map(t=>t+1)}S.looked+=1;S.all.push(E(0,'KeepThat','ltt','event','normal','Diese sehr lange Überschrift passt nicht in eine einzige Zeile des Fensters und wird gekürzt','Der vollständige Text steht in den Einzelheiten. '.repeat(4),{shown:'Shown on screen'}));S.open=true;S.page='list';say('A long German notice arrived. Open it to read all of it.')},'Start over':()=>{S=fresh();say('')}};
$('#try').innerHTML=Object.keys(tries).map(k=>'<button data-try="'+k+'">'+k+'</button>').join('');
const acts={back(){const id=S.sel;S.sel=null;render();document.querySelector('[data-id="'+id+'"]')?.focus()},list(){S.page='list';render()},clear(){S.q=S.type=S.urg=S.addon=S.theme='';render()},hidden(){S.hidden=!S.hidden;render()},undo(){S.rules=JSON.parse(S.undo.rules);S.undo=null;render()},wipe(){S.all=[];S.page='list';S.sel=null;render();say('In the game this asks you to confirm first.')}};
document.addEventListener('click',ev=>{const b=ev.target.closest('button');if(!b)return;const d=b.dataset;
 if(d.try){tries[d.try]();render()}else if(d.do)acts[d.do]();
 else if(d.id){S.sel=S.sel===+d.id?null:+d.id;S.scope=S.all.find(e=>e.id===+d.id).addon?'addon':'like';S.undo=null;render()}
 else if(d.by){S.by=d.by;render(false)}else if(d.grp){S.shut[d.grp]=!S.shut[d.grp];render()}
 else if(d.scope){S.scope=d.scope;render()}else if(d.rule)setRule(d.rule,d.val==='true');
 else if(b.id==='gear'){S.page=S.page==='set'?'list':'set';S.sel=null;render()}else if(b.id==='close'){shut();render();$('#launcher').focus()}
 else if(b.id==='launcher'){if(S.open)shut();else{S.open=true;S.page='list'}render()}});
document.addEventListener('input',ev=>{if(ev.target.id==='q'){S.q=ev.target.value;render(false)}});
document.addEventListener('change',ev=>{const t=ev.target,m={fa:'addon',ft:'type',fu:'urg',fh:'theme'}[t.id];if(m){S[m]=t.value;render(false)}else if(t.id==='rurg')setRule('urg',t.value);else if(t.id==='rtheme')setRule('theme',t.value);else if(t.dataset.src){S.off[t.dataset.src]=!t.checked}});
document.addEventListener('keydown',ev=>{if(ev.key==='Escape'&&S.open){if(S.sel)acts.back();else if(S.page==='set')acts.list();else{shut();render()}}});
render();window.claude?.hot?.ready?.(d=>{if(d?.all){S=d;n=Math.max(0,...S.all.map(e=>e.id));render()}});
}

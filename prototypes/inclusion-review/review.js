{
const groups={open:['Needs your answer','My suggestion is shown. Nothing here is final.'],never:['Never saved','These lines never reach your history, so no filter can bring them back.'],later:['Not in the first version','Left out for now. Nothing blocks adding them.'],in:['Recorded','What you will see in the history window.']};
const fate={never:'Never saved',hidden:'Saved, hidden until you ask',later:'Later',in:'Shown'};
const id=t=>t.toLowerCase().replace(/[^a-z0-9]+/g,'-');
const KEY='missedthat-review-1';let state={},view='all';
const esc=s=>s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/"/g,'&quot;');
const $=s=>document.querySelector(s);
function save(){try{localStorage.setItem(KEY,JSON.stringify(state))}catch(e){}window.claude?.hot?.snapshot?.(()=>({state,view}))}
function nav(){const n=items.filter(i=>i[0]==='open'&&!state[id(i[1])]?.v).length;
 $('#nav').innerHTML=[['all','All'],['open','Needs answer ('+n+')'],['never','Never saved'],['later','Later'],['in','Recorded']].map(([k,l])=>'<button id="f-'+k+'" data-view="'+k+'" aria-pressed="'+(view===k)+'">'+l+'</button>').join('')+'<button id="copy">Copy my answers</button>'}
function row(i){const k=id(i[1]),s=state[k]||{},b=(v,c)=>'<button class="'+c+'" data-k="'+k+'" data-v="'+v+'" aria-pressed="'+(s.v===v)+'">'+v+'</button>';
 return '<article><div><h3>'+esc(i[1])+'</h3><p class="eg">'+esc(i[3])+'</p>'+(i[4]?'<p>'+esc(i[4])+'</p>':'')+(i[5]?'<p><b>The catch:</b> '+esc(i[5])+'</p>':'')+'<p class="by"><span class="fate">'+fate[i[2]]+'</span> · '+esc(i[6])+'</p></div><div class="pick" role="group" aria-label="'+esc(i[1])+'">'+b('Agree','')+b('Change','no')+'<input id="n-'+k+'" data-n="'+k+'" aria-label="Note for '+esc(i[1])+'" placeholder="Note" value="'+esc(s.n||'')+'"></div></article>'}
function list(){$('#list').innerHTML=Object.keys(groups).filter(g=>view==='all'||view===g).map(g=>'<h2>'+groups[g][0]+'</h2><p>'+groups[g][1]+'</p>'+items.filter(i=>i[0]===g).map(row).join('')).join('')}
function text(){const a=items.filter(i=>{const s=state[id(i[1])];return s&&(s.v||s.n)}).map(i=>{const s=state[id(i[1])];return '- '+i[1]+': '+(s.v||'Note')+(s.n?' ('+s.n+')':'')});
 const left=items.filter(i=>i[0]==='open'&&!state[id(i[1])]?.v).map(i=>i[1]);
 return ['MissedThat review',...(a.length?a:['- No answers yet']),...(left.length?['Not answered: '+left.join(', ')]:[])].join(String.fromCharCode(10))}
document.addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;
 if(b.dataset.view){view=b.dataset.view;nav();list();$('#f-'+view).focus();save()}
 else if(b.dataset.k){const s=state[b.dataset.k]??={};s.v=s.v===b.dataset.v?'':b.dataset.v;for(const x of b.parentNode.querySelectorAll('button'))x.setAttribute('aria-pressed',x.dataset.v===s.v);nav();save()}
 else if(b.id==='copy'){const t=text(),show=()=>{const o=$('#out');o.hidden=$('#outl').hidden=false;o.value=t;o.focus();o.select()};
  (navigator.clipboard?.writeText(t)||Promise.reject()).then(()=>{b.textContent='Copied';setTimeout(nav,1500)},show)}});
document.addEventListener('input',e=>{const k=e.target.dataset?.n;if(k){(state[k]??={}).n=e.target.value;save()}});
function start(d){try{state=d?.state||JSON.parse(localStorage.getItem(KEY))||{}}catch(e){}view=d?.view||'all';nav();list()}
start();window.claude?.hot?.ready?.(d=>{if(d?.state)start(d)});
}

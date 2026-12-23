/* Stage 20 — optional expand/collapse controls for long feature sections. */
(()=>{'use strict';
const STORE='blessyl_s20_section_states_v1';
const read=()=>{try{return JSON.parse(localStorage.getItem(STORE)||'{}')}catch(_){return {}}};
const write=(s)=>{try{localStorage.setItem(STORE,JSON.stringify(s))}catch(_){}};
const selectors=['.market-section','.subcard','.intelligence-card','.s20-seller-group','.s20-content > .card','.wishlist-panel','.seller-callout','.order-card','.s18-card'];
const textOf=(el)=>{const h=el.querySelector(':scope > .section-heading, :scope > .section-title, :scope > h2, :scope > h3, :scope > h4, :scope > .order-card-head');if(!h)return '';return (h.innerText||h.textContent||'').replace(/\s+/g,' ').trim().slice(0,90)};
function enhance(el){
 if(!el||el.dataset.s20CollapseReady)return;
 const title=textOf(el);if(!title)return;
 // Avoid collapsing login forms or the overall role dashboard shell.
 if(el.id==='welcomePanel'||el.id==='customerPanel'||el.id==='adminPanel'||el.id==='selectedBusinessPanel'||el.id==='workspacePanel')return;
 const head=el.querySelector(':scope > .section-heading, :scope > .section-title, :scope > h2, :scope > h3, :scope > h4, :scope > .order-card-head');if(!head)return;
 el.dataset.s20CollapseReady='1';el.classList.add('s20-collapsible');
 const key=el.id||`${el.className.toString().split(' ').filter(Boolean).sort().join('.')}:${title}`;
 el.dataset.s20CollapseKey=key;
 const states=read();const collapsed=states[key]===true;
 const btn=document.createElement('button');btn.type='button';btn.className='s20-collapse-toggle';btn.setAttribute('aria-controls',`s20-collapse-${Math.random().toString(36).slice(2,9)}`);
 const contentId=btn.getAttribute('aria-controls');btn.setAttribute('aria-expanded',String(!collapsed));btn.setAttribute('aria-label',(collapsed?'Expand ':'Collapse ')+title);btn.title=btn.getAttribute('aria-label');
 btn.innerHTML=`<span class="s20-collapse-label">${collapsed?'Expand':'Collapse'}</span><span class="s20-collapse-chevron" aria-hidden="true">${collapsed?'＋':'−'}</span>`;
 // Keep the heading visible and put the toggle at its far edge.
 head.classList.add('s20-collapse-heading');head.append(btn);
 const content=document.createElement('div');content.className='s20-collapse-body';content.id=contentId;
 const nodes=[...el.childNodes].filter(n=>n!==head);
 nodes.forEach(n=>content.append(n));el.append(content);
 if(collapsed)el.classList.add('s20-is-collapsed');
 btn.addEventListener('click',()=>{const next=!el.classList.contains('s20-is-collapsed');el.classList.toggle('s20-is-collapsed',next);btn.setAttribute('aria-expanded',String(!next));btn.setAttribute('aria-label',(next?'Expand ':'Collapse ')+title);btn.title=btn.getAttribute('aria-label');btn.querySelector('.s20-collapse-label').textContent=next?'Expand':'Collapse';btn.querySelector('.s20-collapse-chevron').textContent=next?'＋':'−';const current=read();current[key]=next;write(current)});
}
function scan(){selectors.forEach(sel=>document.querySelectorAll(sel).forEach(enhance));}
function init(){scan();const mo=new MutationObserver(()=>scan());mo.observe(document.body,{childList:true,subtree:true});}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',init);else init();
})();

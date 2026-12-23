/* Stage 20 — role-specific dashboard navigation. Preserves existing feature modules and IDs. */
(()=>{'use strict';
const $=id=>document.getElementById(id);
const hidden=(el,on)=>{if(el)el.classList.toggle('hidden',!!on)};
function shell(host,role,title,subtitle,items){
 if(!host||host.dataset.s20Ready)return;host.dataset.s20Ready='1';
 const layout=document.createElement('div');layout.className='s20-layout';
 const side=document.createElement('aside');side.className='s20-sidebar';
 side.innerHTML=`<div class="s20-brand"><img src="assets/blessyl-logo.webp" alt=""><span><b>BLESSYL</b><small>SMART MARKET</small></span></div><div class="s20-role">${role}</div><nav class="s20-nav" aria-label="${role} navigation"></nav><div class="s20-side-foot">Your workspace<br><small>Organised for easier work</small></div>`;
 const main=document.createElement('div');main.className='s20-main';
 const head=document.createElement('header');head.className='s20-topbar';head.innerHTML=`<div><small>${role.toUpperCase()} WORKSPACE</small><h1>${title}</h1><p>${subtitle}</p></div><div class="s20-top-actions"><span class="s20-secure">● Secure workspace</span></div>`;
 const content=document.createElement('div');content.className='s20-content';
 const original=[...host.children].filter(x=>x!==layout);
 original.forEach(x=>content.append(x));
 main.append(head,content);layout.append(side,main);host.append(layout);
 const nav=side.querySelector('nav');
 items.forEach((it,i)=>{const b=document.createElement('button');b.type='button';b.className='s20-nav-item'+(!i?' active':'');b.innerHTML=`<span class="s20-nav-icon">${it.icon}</span><span>${it.label}</span>`;b.addEventListener('click',()=>{nav.querySelectorAll('button').forEach(x=>x.classList.remove('active'));b.classList.add('active');it.go();});nav.append(b)});
}
function customer(){
 const host=$('customerPanel');if(!host||host.classList.contains('hidden')||host.dataset.s20Ready)return;
 const browse=()=> $('customerBrowseBtn')?.click();
 const cart=()=> $('customerCartBtn')?.click();
 const msgs=()=> $('customerMessagesBtn')?.click();
 const reviews=()=> $('customerReviewsBtn')?.click();
 shell(host,'Customer','Your shopping dashboard','Everything you need to shop and manage your purchases.',[
 {label:'Overview',icon:'⌂',go:()=>host.scrollIntoView({behavior:'smooth',block:'start'})},
 {label:'Browse marketplace',icon:'⌕',go:browse},{label:'My orders',icon:'▤',go:()=>$('customerOrders')?.scrollIntoView({behavior:'smooth',block:'center'})},
 {label:'Shopping cart',icon:'🛒',go:cart},{label:'Messages',icon:'✉',go:msgs},{label:'Reviews',icon:'★',go:reviews}
 ]);
}
function admin(){
 const host=$('adminPanel');if(!host||host.classList.contains('hidden')||host.dataset.s20Ready)return;
 const jump=id=>$(id)?.scrollIntoView({behavior:'smooth',block:'start'});
 shell(host,'Administrator','Platform control centre','Monitor and manage the Blessyl Smart Market ecosystem.',[
 {label:'Overview',icon:'⌂',go:()=>{jump('stage18AdminCentre');$('stage18AdminCentre [data-tab="overview"]')?.click()}},
 {label:'Seller applications',icon:'♙',go:()=>jump('applicationsList')},
 {label:'Seller shops',icon:'▣',go:()=>jump('adminShopsList')},
 {label:'Marketplace intelligence',icon:'▥',go:()=>jump('adminAnalyticsContent')},
 {label:'Product reviews',icon:'★',go:()=>jump('adminReviewModeration')},
 {label:'Marketplace orders',icon:'▤',go:()=>jump('adminOrders')},
 {label:'Marketplace control',icon:'⚙',go:()=>jump('stage18AdminCentre')}
 ]);
}
function seller(){
 const host=$('selectedBusinessPanel');if(!host||host.classList.contains('hidden')||host.dataset.s20SellerReady)return;
 host.dataset.s20SellerReady='1';
 const children=[...host.children];
 const groups={overview:[],shop:[],products:[],sales:[],promotions:[],intelligence:[],operations:[]};
 children.forEach((el,i)=>{
  const id=el.id||'',cl=(el.className||'').toString();
  if(i<=1||id==='stage17OperationsCentre'||cl.includes('workspace-heading'))groups.overview.push(el);
  else if(id==='sellerShopPanel')groups.shop.push(el);
  else if(id==='smartbizAnalyticsPanel')groups.intelligence.push(el);
  else if(id==='stage17Ops'||id.toLowerCase().includes('operations'))groups.operations.push(el);
  else if(id==='stage14SellerPanel')groups.promotions.push(el);
  else if(id==='movementList'||cl.includes('inventory')||id==='productList'||el.querySelector?.('#productForm'))groups.products.push(el);
  else if(cl.includes('sales')||el.querySelector?.('#saleForm'))groups.sales.push(el);
  else groups.products.push(el);
 });
 const area=document.createElement('div');area.className='s20-seller-area';
 const nav=document.createElement('div');nav.className='s20-seller-tabs';
 const body=document.createElement('div');body.className='s20-seller-view';
 const labels=[['overview','Overview','⌂'],['shop','Shop profile','▣'],['products','Products & inventory','▦'],['sales','Sales management','▤'],['promotions','Promotions','％'],['intelligence','Business intelligence','▥'],['operations','Operations centre','✓']];
 labels.forEach(([key,label,icon],i)=>{const b=document.createElement('button');b.type='button';b.textContent=icon+'  '+label;b.className='s20-tab'+(!i?' active':'');b.onclick=()=>show(key,b);nav.append(b)});
 Object.entries(groups).forEach(([key,els])=>{const section=document.createElement('section');section.className='s20-seller-group';section.dataset.group=key;els.forEach(el=>section.append(el));body.append(section)});
 function show(key,b){nav.querySelectorAll('button').forEach(x=>x.classList.remove('active'));b.classList.add('active');body.querySelectorAll('[data-group]').forEach(x=>hidden(x,x.dataset.group!==key));}
 area.append(nav,body);host.append(area);show('overview',nav.children[0]);
}
function apply(){
 if(window.SMARTBIZ_PROFILE?.account_type==='customer')customer();
 if(window.SMARTBIZ_PROFILE?.account_type==='admin')admin();
 if(window.SMARTBIZ_PROFILE?.account_type==='seller'&&window.SMARTBIZ_PROFILE?.seller_status==='approved')seller();
}
document.addEventListener('DOMContentLoaded',()=>{
 const mo=new MutationObserver(apply);['customerPanel','adminPanel','selectedBusinessPanel'].forEach(id=>{const e=$(id);if(e)mo.observe(e,{attributes:true,attributeFilter:['class']})});
 window.addEventListener('smartbiz:admin-ready',apply);window.addEventListener('smartbiz:business-selected',()=>{seller();const ops=$('stage17Ops'),target=document.querySelector('#selectedBusinessPanel [data-group="operations"]');if(ops&&target)target.append(ops)});
 setTimeout(apply,250);setTimeout(apply,1000);
});
})();
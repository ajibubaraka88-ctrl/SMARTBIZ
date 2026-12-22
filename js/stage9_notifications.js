(()=>{
 const $=id=>document.getElementById(id);let db=null,timer=null,uid=null;
 function init(){const c=window.SMARTBIZ_CONFIG;if(!c?.SUPABASE_URL||!c?.SUPABASE_ANON_KEY)return false;if(!db)db=window.supabase.createClient(c.SUPABASE_URL,c.SUPABASE_ANON_KEY);return true}
 function setBadge(id,n){const el=$(id);if(!el)return;const count=Number(n)||0;el.textContent=count>99?'99+':String(count);el.classList.toggle('hidden',count<1);}
 async function refresh(){if(!init())return;const {data:{user}}=await db.auth.getUser();if(!user){uid=null;['headerMessageBadge','customerMessageBadge','sellerMessageBadge','businessMessageBadge','sellerOrderBadge','businessOrderBadge','customerOrderBadge'].forEach(id=>setBadge(id,0));return}if(uid!==user.id)uid=user.id;
  const {count:messageCount,error:mErr}=await db.from('marketplace_messages').select('id',{count:'exact',head:true}).is('read_at',null).neq('sender_user_id',user.id);
  if(!mErr){setBadge('headerMessageBadge',messageCount);setBadge('customerMessageBadge',messageCount);setBadge('sellerMessageBadge',messageCount);setBadge('businessMessageBadge',messageCount)}
  const {count:orderCount,error:oErr}=await db.from('smartbiz_notifications').select('id',{count:'exact',head:true}).is('read_at',null);
  if(!oErr){setBadge('sellerOrderBadge',orderCount);setBadge('businessOrderBadge',orderCount);setBadge('customerOrderBadge',orderCount)}
 }
 async function markOrdersRead(){if(!init())return;const {data:{user}}=await db.auth.getUser();if(!user)return;await db.from('smartbiz_notifications').update({read_at:new Date().toISOString()}).eq('user_id',user.id).is('read_at',null);refresh();}
 function bind(){const customerPanel=$('customerPanel');if(customerPanel&&window.MutationObserver){new MutationObserver(()=>{if(!customerPanel.classList.contains('hidden'))setTimeout(markOrdersRead,500)}).observe(customerPanel,{attributes:true,attributeFilter:['class']});}const sellerOrders=$('sellerOrdersToggle'),businessOrders=$('openSellerOrdersFromBusiness'),customerOrders=$('customerPanel');[sellerOrders,businessOrders].forEach(b=>{if(b)b.addEventListener('click',()=>setTimeout(markOrdersRead,500))});if(customerOrders)customerOrders.addEventListener('click',e=>{if(e.target.closest('#customerBrowseBtn,#customerCartBtn,#customerMessagesBtn'))return;setTimeout(markOrdersRead,500)});const back=$('sellerOrdersBack');if(back)back.addEventListener('click',()=>setTimeout(refresh,400));}
 window.addEventListener('load',()=>{if(!init())return;bind();refresh();timer=setInterval(refresh,8000);db.auth.onAuthStateChange(()=>setTimeout(refresh,300));});window.SMARTBIZ_REFRESH_NOTIFICATIONS=refresh;window.addEventListener('beforeunload',()=>{if(timer)clearInterval(timer)});
})();

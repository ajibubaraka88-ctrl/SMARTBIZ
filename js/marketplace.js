(()=>{
 const $=id=>document.getElementById(id);let db=null,all=[];
 const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 function init(){const c=window.SMARTBIZ_CONFIG;if(!c?.SUPABASE_URL||!c?.SUPABASE_ANON_KEY)return false;db=window.supabase.createClient(c.SUPABASE_URL,c.SUPABASE_ANON_KEY);return true}
 function open(){document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));$('marketplacePanel').classList.remove('hidden');load();window.scrollTo({top:0,behavior:'smooth'})}
 function close(){ $('marketplacePanel').classList.add('hidden');const profile=window.SMARTBIZ_PROFILE;if(profile?.account_type==='customer')$('customerPanel').classList.remove('hidden');else if(profile?.account_type==='admin')$('adminPanel').classList.remove('hidden');else if(profile?.account_type==='seller'&&profile?.seller_status==='approved')$('workspacePanel').classList.remove('hidden');else if(profile?.account_type==='seller')$('sellerPanel').classList.remove('hidden');else $('marketplacePanel').classList.remove('hidden') }
 function setSearch(q){$('marketSearch').value=q;$('marketCategory').value='';render();$('marketProductList').scrollIntoView({behavior:'smooth',block:'start'})}
 async function load(){const box=$('marketProductList');box.innerHTML='';$('emptyMarketNote').classList.add('hidden');$('marketMessage').textContent='Loading products...';if(!db&&!init()){$('marketMessage').textContent='Marketplace configuration is missing.';return}
  const {data,error}=await db.from('products').select('id,business_id,name,category,description,image_url,selling_price,quantity,unit').eq('is_active',true).eq('is_published',true).order('created_at',{ascending:false}).limit(200);
  if(error){$('marketMessage').textContent=error.message;return}if(!data?.length){all=[];window.SMARTBIZ_MARKET_PRODUCTS=all;window.dispatchEvent(new CustomEvent('smartbiz:market-loaded',{detail:{products:all}}));render();$('marketMessage').textContent='No published products yet';$('emptyMarketNote').classList.remove('hidden');return}
  const ids=[...new Set(data.map(x=>x.business_id))];const shops=await db.from('seller_shops').select('business_id,shop_name,slug,category,location,phone,logo_url').in('business_id',ids);
  if(shops.error){$('marketMessage').textContent=shops.error.message;return}
  const map=new Map((shops.data||[]).map(x=>[x.business_id,x]));all=data.filter(x=>map.has(x.business_id)).map(x=>({...x,shop:map.get(x.business_id)}));
  const promoResult=await db.from('smartbiz_promotions').select('id,product_id,discount_type,discount_value,starts_at,ends_at,status').eq('status','active').lte('starts_at',new Date().toISOString()).gt('ends_at',new Date().toISOString());
  const promos=new Map((promoResult.data||[]).map(x=>[x.product_id,x]));
  all=all.map(p=>{const promo=promos.get(p.id);if(!promo)return p;const original=Number(p.selling_price);const discount=promo.discount_type==='percent'?original*Number(promo.discount_value)/100:Number(promo.discount_value);const sale=Math.max(0,Math.round((original-discount)*100)/100);return {...p,original_price:original,selling_price:sale,promotion:promo}});
  window.SMARTBIZ_MARKET_PRODUCTS=all;window.dispatchEvent(new CustomEvent('smartbiz:market-loaded',{detail:{products:all}}));
  const cats=[...new Set(all.map(x=>x.category||x.shop.category).filter(Boolean))].sort();$('marketCategory').innerHTML='<option value="">All categories</option>'+cats.map(x=>`<option value="${esc(x)}">${esc(x)}</option>`).join('');$('marketMessage').textContent=`${all.length} product${all.length===1?'':'s'} from approved BLESSYL SMART MARKET shops`;render();
 }

 async function wishlistRows(){
  const {data:{user}}=await db.auth.getUser();
  if(!user)return [];
  const {data,error}=await db.from('smartbiz_wishlist').select('id,product_id,created_at,products(id,business_id,name,category,description,image_url,selling_price,quantity,unit)').order('created_at',{ascending:false});
  if(error){$('wishlistMessage').textContent=error.message;return []}
  return (data||[]).filter(x=>x.products).map(x=>({...x.products,wishlist_id:x.id}));
 }
 async function refreshWishlist(){
  const rows=await wishlistRows();$('wishlistCount').textContent=rows.length;
  $('wishlistProducts').innerHTML=rows.length?rows.map(p=>`<div class="wishlist-row"><span>${esc(p.name)} · TZS ${Number(p.selling_price).toLocaleString()}</span><button data-wish-remove="${p.id}" type="button">Remove</button><button data-wish-buy="${p.id}" type="button" ${Number(p.quantity)<=0?'disabled':''}>Add to cart</button></div>`).join(''):'<p class="muted">You have not saved any products yet.</p>';
  $('wishlistProducts').querySelectorAll('[data-wish-remove]').forEach(b=>b.onclick=()=>toggleWishlist(b.dataset.wishRemove));
  $('wishlistProducts').querySelectorAll('[data-wish-buy]').forEach(b=>b.onclick=()=>buy(b.dataset.wishBuy));
 }
 async function toggleWishlist(id){
  const {data:{user}}=await db.auth.getUser();
  if(!user){alert('Please sign in or create a customer account to save products.');return}
  const {data:existing,error}=await db.from('smartbiz_wishlist').select('id').eq('product_id',id).maybeSingle();
  if(error){alert(error.message);return}
  if(existing){const r=await db.from('smartbiz_wishlist').delete().eq('id',existing.id);if(r.error)alert(r.error.message)}
  else {const r=await db.from('smartbiz_wishlist').insert({user_id:user.id,product_id:id});if(r.error)alert(r.error.message)}
  await refreshWishlist();render();
 }
 async function render(){const q=$('marketSearch').value.trim().toLowerCase(),cat=$('marketCategory').value,min=Number($('marketMinPrice')?.value||0),max=Number($('marketMaxPrice')?.value||0);let rows=all.filter(p=>(!cat||(p.category||p.shop.category)===cat)&&Number(p.selling_price)>=min&&(!max||Number(p.selling_price)<=max)&&[p.name,p.description,p.category,p.shop.shop_name,p.shop.location].join(' ').toLowerCase().includes(q));const sort=$('marketSort')?.value||'newest';if(sort==='price_asc')rows.sort((a,b)=>a.selling_price-b.selling_price);if(sort==='price_desc')rows.sort((a,b)=>b.selling_price-a.selling_price);if(sort==='name')rows.sort((a,b)=>a.name.localeCompare(b.name));const {data:{user}}=await db.auth.getUser();let saved=new Set();if(user){const w=await db.from('smartbiz_wishlist').select('product_id');if(!w.error)saved=new Set((w.data||[]).map(x=>x.product_id));}const box=$('marketProductList');if(!rows.length){box.innerHTML=all.length?'<div class="market-empty">No products match your search. Try another keyword or category.</div>':'';return}
  box.innerHTML=rows.map(p=>`<article class="market-product">${p.image_url?`<img src="${esc(p.image_url)}" alt="${esc(p.name)}" loading="lazy" onerror="this.style.display='none'">`:'<div class="market-no-image">Photo coming soon</div>'}<div class="market-product-body"><span class="market-category">${esc(p.category||p.shop.category||'General')}</span><h3>${esc(p.name)}</h3>${p.promotion?`<span class="stage14-discount-tag">${p.promotion.discount_type==='percent'?`${Number(p.promotion.discount_value)}% OFF`:`SAVE TZS ${Number(p.original_price-p.selling_price).toLocaleString()}`}</span><div><span class="stage14-old-price">TZS ${Number(p.original_price).toLocaleString()}</span><strong class="market-price stage14-sale-price">TZS ${Number(p.selling_price).toLocaleString()}</strong></div>`:`<strong class="market-price">TZS ${Number(p.selling_price).toLocaleString()}</strong>`}<div class="sb-rating-summary" data-rating-product="${p.id}">☆ No reviews yet</div><p class="muted">${Number(p.quantity)>0?`${Number(p.quantity)} ${esc(p.unit||'piece')} available`:'Currently out of stock'}</p><div class="market-shop"><b>${esc(p.shop.shop_name)}</b><small>${esc(p.shop.location)}</small></div><details><summary>Product details</summary><p>${esc(p.description||'No additional product description.')}</p><p>Contact shop: ${esc(p.shop.phone)}</p></details><button class="buy-product" data-buy="${p.id}" ${Number(p.quantity)<=0?'disabled':''}>${Number(p.quantity)>0?'Add to cart':'Out of stock'}</button><button class="wishlist-toggle" data-wishlist="${p.id}" type="button">${saved.has(p.id)?'♥ Saved':'♡ Save'}</button><button class="message-seller-btn" data-message="${p.id}" type="button">Message seller</button><button class="review-product-btn" data-review-product="${p.id}" type="button">⭐ Ratings & reviews</button></div></article>`).join('');
  box.querySelectorAll('[data-buy]').forEach(b=>b.onclick=()=>buy(b.dataset.buy));
  box.querySelectorAll('[data-wishlist]').forEach(b=>b.onclick=()=>toggleWishlist(b.dataset.wishlist));
  box.querySelectorAll('[data-message]').forEach(b=>b.onclick=()=>window.SMARTBIZ_MESSAGE_SELLER?.(b.dataset.message));
  window.SMARTBIZ_REFRESH_REVIEW_SUMMARIES?.();window.dispatchEvent(new CustomEvent('smartbiz:market-rendered'));
 }
 async function buy(id){if(window.SMARTBIZ_ADD_TO_CART){window.SMARTBIZ_ADD_TO_CART(id);return}alert('Shopping cart is loading. Please try again.');}
 window.SMARTBIZ_MARKET_RELOAD=load;
 $('browseMarketBtn').onclick=open;$('customerBrowseBtn').onclick=open;$('marketRefresh').onclick=load;$('marketSearch').oninput=render;$('marketCategory').onchange=render;$('marketMinPrice').oninput=render;$('marketMaxPrice').oninput=render;$('marketSort').onchange=render;$('openWishlistBtn').onclick=async()=>{ $('wishlistPanel').classList.toggle('hidden');await refreshWishlist();};$('backFromMarket').onclick=close;
 $('heroSearchForm').onsubmit=e=>{e.preventDefault();setSearch($('heroSearchInput').value)};
 $('categoryTiles').querySelectorAll('[data-category]').forEach(b=>b.onclick=()=>{
  const wanted=b.dataset.category.trim().toLowerCase();
  const aliases={
   'food & groceries':['food','grocery','groceries'],
   'phones & electronics':['phone','phones','electronics','electronic'],
   'fashion & clothing':['fashion','clothing','clothes','apparel'],
   'home & furniture':['home','furniture','household'],
   'beauty & personal care':['beauty','personal care','cosmetics'],
   'automotive':['automotive','auto','car','vehicle','spare parts']
  };
  const terms=aliases[wanted]||[wanted];
  const options=[...$('marketCategory').options].filter(o=>o.value);
  const match=options.find(o=>terms.some(t=>o.value.trim().toLowerCase()===t||o.text.trim().toLowerCase()===t))
   ||options.find(o=>terms.some(t=>o.value.toLowerCase().includes(t)||o.text.toLowerCase().includes(t)));
  $('marketSearch').value='';$('marketCategory').value=match?match.value:'';
  render();$('marketProductList').scrollIntoView({behavior:'smooth',block:'start'});
 });
 window.addEventListener('smartbiz:auth-changed',refreshWishlist);
 $('headerAccountBtn').onclick=()=>{const p=window.SMARTBIZ_PROFILE;if(p){document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));const target=p.account_type==='customer'?'customerPanel':p.account_type==='admin'?'adminPanel':p.account_type==='seller'?(p.seller_status==='approved'?'workspacePanel':'sellerPanel'):'welcomePanel';$(target)?.classList.remove('hidden');window.scrollTo({top:0,behavior:'smooth'});return}document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));$('welcomePanel').classList.remove('hidden');$('loginTab').click();$('email').focus()};
 $('becomeSellerBtn').onclick=()=>{document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));$('welcomePanel').classList.remove('hidden');$('signupTab').click();$('accountType').value='seller';$('fullName').focus()};
 if(location.hash==='#marketplace')open();
})();

(()=>{
 const $=id=>document.getElementById(id);let db=null,all=[];
 const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 function init(){const c=window.SMARTBIZ_CONFIG;if(!c?.SUPABASE_URL||!c?.SUPABASE_ANON_KEY)return false;db=window.supabase.createClient(c.SUPABASE_URL,c.SUPABASE_ANON_KEY);return true}
 function open(){document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));$('marketplacePanel').classList.remove('hidden');load();window.scrollTo({top:0,behavior:'smooth'})}
 function close(){ $('marketplacePanel').classList.add('hidden');const profile=window.SMARTBIZ_PROFILE;if(profile?.account_type==='customer')$('customerPanel').classList.remove('hidden');else $('welcomePanel').classList.remove('hidden') }
 function setSearch(q){$('marketSearch').value=q;$('marketCategory').value='';render();$('marketProductList').scrollIntoView({behavior:'smooth',block:'start'})}
 async function load(){const box=$('marketProductList');box.innerHTML='';$('emptyMarketNote').classList.add('hidden');$('marketMessage').textContent='Loading products...';if(!db&&!init()){$('marketMessage').textContent='Marketplace configuration is missing.';return}
  const {data,error}=await db.from('products').select('id,business_id,name,category,description,image_url,selling_price,quantity,unit').eq('is_active',true).eq('is_published',true).order('created_at',{ascending:false}).limit(200);
  if(error){$('marketMessage').textContent=error.message;return}if(!data?.length){all=[];render();$('marketMessage').textContent='No published products yet';$('emptyMarketNote').classList.remove('hidden');return}
  const ids=[...new Set(data.map(x=>x.business_id))];const shops=await db.from('seller_shops').select('business_id,shop_name,slug,category,location,phone,logo_url').in('business_id',ids);
  if(shops.error){$('marketMessage').textContent=shops.error.message;return}
  const map=new Map((shops.data||[]).map(x=>[x.business_id,x]));all=data.filter(x=>map.has(x.business_id)).map(x=>({...x,shop:map.get(x.business_id)}));window.SMARTBIZ_MARKET_PRODUCTS=all;
  const cats=[...new Set(all.map(x=>x.category||x.shop.category).filter(Boolean))].sort();$('marketCategory').innerHTML='<option value="">All categories</option>'+cats.map(x=>`<option value="${esc(x)}">${esc(x)}</option>`).join('');$('marketMessage').textContent=`${all.length} product${all.length===1?'':'s'} from approved SmartBiz shops`;render();
 }
 function render(){const q=$('marketSearch').value.trim().toLowerCase(),cat=$('marketCategory').value;const rows=all.filter(p=>(!cat||(p.category||p.shop.category)===cat)&&[p.name,p.category,p.shop.shop_name,p.shop.location].join(' ').toLowerCase().includes(q));const box=$('marketProductList');if(!rows.length){box.innerHTML=all.length?'<div class="market-empty">No products match your search. Try another keyword or category.</div>':'';return}
  box.innerHTML=rows.map(p=>`<article class="market-product">${p.image_url?`<img src="${esc(p.image_url)}" alt="${esc(p.name)}" loading="lazy" onerror="this.style.display='none'">`:'<div class="market-no-image">Photo coming soon</div>'}<div class="market-product-body"><span class="market-category">${esc(p.category||p.shop.category||'General')}</span><h3>${esc(p.name)}</h3><strong class="market-price">TZS ${Number(p.selling_price).toLocaleString()}</strong><div class="sb-rating-summary" data-rating-product="${p.id}">☆ No reviews yet</div><p class="muted">${Number(p.quantity)>0?`${Number(p.quantity)} ${esc(p.unit||'piece')} available`:'Currently out of stock'}</p><div class="market-shop"><b>${esc(p.shop.shop_name)}</b><small>${esc(p.shop.location)}</small></div><details><summary>Product details</summary><p>${esc(p.description||'No additional product description.')}</p><p>Contact shop: ${esc(p.shop.phone)}</p></details><button class="buy-product" data-buy="${p.id}" ${Number(p.quantity)<=0?'disabled':''}>${Number(p.quantity)>0?'Add to cart':'Out of stock'}</button><button class="message-seller-btn" data-message="${p.id}" type="button">Message seller</button><button class="review-product-btn" data-review-product="${p.id}" type="button">⭐ Ratings & reviews</button></div></article>`).join('');
  box.querySelectorAll('[data-buy]').forEach(b=>b.onclick=()=>buy(b.dataset.buy));
  box.querySelectorAll('[data-message]').forEach(b=>b.onclick=()=>window.SMARTBIZ_MESSAGE_SELLER?.(b.dataset.message));
  window.SMARTBIZ_REFRESH_REVIEW_SUMMARIES?.();
 }
 async function buy(id){if(window.SMARTBIZ_ADD_TO_CART){window.SMARTBIZ_ADD_TO_CART(id);return}alert('Shopping cart is loading. Please try again.');}
 $('browseMarketBtn').onclick=open;$('customerBrowseBtn').onclick=open;$('marketRefresh').onclick=load;$('marketSearch').oninput=render;$('marketCategory').onchange=render;$('backFromMarket').onclick=close;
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
 $('headerAccountBtn').onclick=()=>{document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));$('welcomePanel').classList.remove('hidden');$('loginTab').click();$('email').focus()};
 $('becomeSellerBtn').onclick=()=>{document.querySelectorAll('main>section').forEach(x=>x.classList.add('hidden'));$('welcomePanel').classList.remove('hidden');$('signupTab').click();$('accountType').value='seller';$('fullName').focus()};
 if(location.hash==='#marketplace')open();
})();

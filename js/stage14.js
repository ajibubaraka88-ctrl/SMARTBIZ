(()=>{
 const $=id=>document.getElementById(id);let db=null;
 const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 const money=n=>'TZS '+Number(n||0).toLocaleString(undefined,{maximumFractionDigits:2});
 function init(){if(db)return true;const c=window.SMARTBIZ_CONFIG;if(!c?.SUPABASE_URL||!c?.SUPABASE_ANON_KEY)return false;db=window.supabase.createClient(c.SUPABASE_URL,c.SUPABASE_ANON_KEY);return true}
 function localIso(v){return new Date(v).toISOString()}
 async function loadSeller(){if(!init())return;const businessId=window.SMARTBIZ_ACTIVE_BUSINESS_ID;if(!businessId)return;
  const product=$('stage14Product');product.innerHTML='<option value="">Loading products...</option>';
  const {data:products,error:pe}=await db.from('products').select('id,name,selling_price,is_active').eq('business_id',businessId).eq('is_active',true).order('name');
  if(pe){$('stage14SellerMessage').textContent=pe.message;return}
  product.innerHTML='<option value="">Choose a product</option>'+(products||[]).map(p=>`<option value="${p.id}">${esc(p.name)} · ${money(p.selling_price)}</option>`).join('');
  const {data,error}=await db.from('smartbiz_promotions').select('id,product_id,discount_type,discount_value,starts_at,ends_at,status,products(name,selling_price)').eq('business_id',businessId).order('created_at',{ascending:false});
  if(error){$('stage14SellerPromotions').textContent=error.message;return}
  $('stage14SellerPromotions').innerHTML=(data||[]).length?(data||[]).map(x=>card(x,false)).join(''):'<p class="muted">You have not created any promotions yet.</p>';
  $('stage14SellerPromotions').querySelectorAll('[data-promo-action]').forEach(b=>b.onclick=()=>changeStatus(b.dataset.id,b.dataset.promoAction));
 }
 function card(x,admin){const product=x.products?.name||'Product';const status=x.status;return `<article class="stage14-promo-card"><div class="stage14-promo-head"><div><b>${esc(product)}</b><p class="muted">${x.discount_type==='percent'?`${Number(x.discount_value)}% discount`:`${money(x.discount_value)} discount`} · ${esc(x.shop_name||'')}</p></div><span class="stage14-status">${esc(status.toUpperCase())}</span></div><p><b>Period:</b> ${new Date(x.starts_at).toLocaleString()} – ${new Date(x.ends_at).toLocaleString()}</p>${admin?`<p class="muted">Seller: ${esc(x.seller_name||'BLESSYL SMART MARKET seller')} · ${esc(x.business_name||'')}</p>`:`<div class="stage14-promo-actions">${status==='active'?`<button type="button" data-id="${x.id}" data-promo-action="paused">Pause</button>`:''}${status==='paused'?`<button type="button" data-id="${x.id}" data-promo-action="active">Resume</button>`:''}${status!=='ended'?`<button type="button" data-id="${x.id}" data-promo-action="ended">End campaign</button>`:''}</div>`}</article>`}
 async function changeStatus(id,status){const {error}=await db.from('smartbiz_promotions').update({status}).eq('id',id);if(error){$('stage14SellerMessage').textContent=error.message;return}$('stage14SellerMessage').textContent='Promotion updated.';await loadSeller();window.SMARTBIZ_MARKET_RELOAD?.()}
 async function create(e){e.preventDefault();if(!init())return;const businessId=window.SMARTBIZ_ACTIVE_BUSINESS_ID;if(!businessId){$('stage14SellerMessage').textContent='Open a business workspace first.';return}
  const starts=new Date($('stage14Starts').value),ends=new Date($('stage14Ends').value),value=Number($('stage14DiscountValue').value),type=$('stage14DiscountType').value;
  if(!Number.isFinite(starts.getTime())||!Number.isFinite(ends.getTime())||ends<=starts){$('stage14SellerMessage').textContent='Choose a valid start and end time. The end must be after the start.';return}
  if(!Number.isFinite(value)||value<=0|| (type==='percent'&&value>90)){$('stage14SellerMessage').textContent='Enter a valid discount. Percentage discounts must be 90% or less.';return}
  const btn=$('stage14CreateBtn');btn.disabled=true;$('stage14SellerMessage').textContent='Creating promotion...';
  const {error}=await db.from('smartbiz_promotions').insert({business_id:businessId,product_id:$('stage14Product').value,discount_type:type,discount_value:value,starts_at:localIso(starts),ends_at:localIso(ends),status:'active'});
  btn.disabled=false;if(error){$('stage14SellerMessage').textContent=error.message;return}$('stage14PromotionForm').reset();$('stage14SellerMessage').textContent='Promotion created. It will display during its scheduled period.';await loadSeller();window.SMARTBIZ_MARKET_RELOAD?.();
 }
 async function loadAdmin(){if(!init())return;const box=$('stage14AdminPromotions');if(!box)return;box.textContent='Loading promotions...';const {data,error}=await db.from('smartbiz_promotions').select('id,product_id,business_id,discount_type,discount_value,starts_at,ends_at,status,products(name),businesses(name)').order('created_at',{ascending:false}).limit(200);if(error){box.textContent=error.message;return}box.innerHTML=(data||[]).length?(data||[]).map(x=>card({...x,shop_name:x.businesses?.name,business_name:x.businesses?.name},true)).join(''):'<p class="muted">No seller promotions have been created yet.</p>';}
 $('stage14PromotionForm').onsubmit=create;$('stage14RefreshSeller').onclick=loadSeller;$('stage14RefreshAdmin').onclick=loadAdmin;
 window.addEventListener('smartbiz:business-selected',loadSeller);window.addEventListener('smartbiz:admin-ready',loadAdmin);
 window.SMARTBIZ_LOAD_ADMIN_PROMOTIONS=loadAdmin;window.SMARTBIZ_MARKET_RELOAD=()=>document.getElementById('marketRefresh')?.click();
 if(window.SMARTBIZ_ACTIVE_BUSINESS_ID)loadSeller();if(window.SMARTBIZ_PROFILE?.account_type==='admin')loadAdmin();
})();

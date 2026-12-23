(()=>{
let client=null,user=null,mode='login',lang='en',business=null,products=[];
const $=id=>document.getElementById(id);
const words={
 en:{login:'Log in',signup:'Create account',welcome:'Welcome back',signupTitle:'Create your account',loginDesc:'Log in to open your BLESSYL SMART MARKET workspace.',signupDesc:'Use your email address to get started.',logout:'Log out',loading:'Loading...',empty:'No businesses yet. Create your first workspace.',open:'Open workspace',created:'Business workspace created.',setup:'Add your Supabase URL and Publishable Key in js/config.js.',businessNext:'Your business workspace is ready.',change:'Change workspace',productSaved:'Product saved successfully.',stockSaved:'Stock updated successfully.',noProducts:'No products yet. Add your first product.',low:'LOW STOCK',ok:'In stock',searchEmpty:'No matching products found.',movementsEmpty:'No stock movements yet.',confirmDelete:'Delete this product? This cannot be undone.',delete:'Delete',edit:'Edit'
 },
 sw:{login:'Ingia',signup:'Fungua akaunti',welcome:'Karibu tena',signupTitle:'Fungua akaunti yako',loginDesc:'Ingia ili kufungua eneo lako la BLESSYL SMART MARKET.',signupDesc:'Tumia barua pepe yako kuanza.',logout:'Toka',loading:'Inapakia...',empty:'Bado huna biashara. Tengeneza eneo lako la kwanza.',open:'Fungua eneo',created:'Eneo la biashara limetengenezwa.',setup:'Weka Supabase URL na Publishable Key kwenye js/config.js.',businessNext:'Eneo lako la biashara liko tayari.',change:'Badilisha biashara',productSaved:'Bidhaa imehifadhiwa.',stockSaved:'Stoo imesasishwa.',noProducts:'Bado hakuna bidhaa. Ongeza bidhaa yako ya kwanza.',low:'STOO NDOGO',ok:'Ipo stoo',searchEmpty:'Hakuna bidhaa zilizopatikana.',movementsEmpty:'Bado hakuna historia ya mabadiliko ya stoo.',confirmDelete:'Unataka kufuta bidhaa hii?',delete:'Futa',edit:'Hariri'
 }};
const t=k=>words[lang][k]||k;
const escapeHTML=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function msg(id,s){$(id).textContent=s}
function init(){const c=window.SMARTBIZ_CONFIG;if(!c||!c.SUPABASE_URL||!c.SUPABASE_ANON_KEY||c.SUPABASE_URL.includes('PASTE_')||c.SUPABASE_ANON_KEY.includes('PASTE_'))return false;client=window.supabase.createClient(c.SUPABASE_URL,c.SUPABASE_ANON_KEY);window.SMARTBIZ_CLIENT=client;return true}
function authMode(m){mode=m;$('loginTab').classList.toggle('active',m==='login');$('signupTab').classList.toggle('active',m==='signup');$('authTitle').textContent=t(m==='login'?'welcome':'signupTitle');$('authDescription').textContent=t(m==='login'?'loginDesc':'signupDesc');$('authSubmit').textContent=t(m);$('password').autocomplete=m==='login'?'current-password':'new-password';$('fullNameWrap').classList.toggle('hidden',m==='login');$('accountTypeWrap').classList.toggle('hidden',m==='login')}
async function workspace(u){
 user=u;
 $('welcomePanel').classList.add('hidden');
 $('customerPanel').classList.add('hidden');
 $('marketplacePanel').classList.add('hidden');
 $('sellerPanel').classList.add('hidden');
 $('adminPanel').classList.add('hidden');
 $('workspacePanel').classList.add('hidden');
 $('logoutBtn').classList.remove('hidden');
 $('selectedBusinessPanel').classList.add('hidden');
 business=null; window.SMARTBIZ_ACTIVE_BUSINESS_ID=null; window.SMARTBIZ_GET_BUSINESS_ID=()=>null; $('selectedBusinessPanel').dataset.businessId='';
 const {data:profile,error}=await client.from('profiles').select('id,email,full_name,account_type,seller_status,is_suspended').eq('id',u.id).single();
 if(error||!profile){$('welcomePanel').classList.remove('hidden');msg('authMessage','Your account profile could not be loaded. Check that the Stage 5 SQL migration completed.');return}
 window.SMARTBIZ_PROFILE=profile;
 $('headerAccountBtn').textContent='My dashboard';
 if(profile.is_suspended){
   await client.auth.signOut();
   $('welcomePanel').classList.remove('hidden');
   $('logoutBtn').classList.add('hidden');
   msg('authMessage','This BLESSYL SMART MARKET account is currently suspended. Please contact BLESSYL SMART MARKET support or an administrator.');
   return;
 }
 if(profile.account_type==='admin'){
   $('adminPanel').classList.remove('hidden');
   await loadSellerApplications();
   window.SMARTBIZ_LOAD_ADMIN_ANALYTICS?.();
   window.dispatchEvent(new CustomEvent('smartbiz:admin-ready'));
 }else if(profile.account_type==='seller'){
   if(profile.seller_status==='approved'){
     $('workspacePanel').classList.remove('hidden');
     $('sellerPanel').classList.add('hidden');
     $('businessManagement').classList.remove('hidden');
     $('sellerWorkspaceNotice').textContent='Your seller account is approved. Manage your existing business workspace below.';
     await loadBusinesses();
   }else{
     $('sellerPanel').classList.remove('hidden');
     await loadSellerApplicationStatus(profile);
   }
 }else{
   $('customerPanel').classList.remove('hidden');
   $('customerWelcome').textContent=`Welcome${profile.full_name?' '+profile.full_name:''}. Your customer account is active.`;
 }
 // A fresh visit or deployment always opens the public marketplace, never a remembered private workspace.
 ['customerPanel','sellerPanel','adminPanel','workspacePanel'].forEach(id=>$(id)?.classList.add('hidden'));
 $('marketplacePanel')?.classList.remove('hidden');
 window.dispatchEvent(new CustomEvent('smartbiz:public-home-ready'));
}
function loginView(){
 user=null;business=null;window.SMARTBIZ_PROFILE=null;
 $('headerAccountBtn').textContent='Sign in / Join';
 ['workspacePanel','customerPanel','sellerPanel','adminPanel'].forEach(id=>$(id).classList.add('hidden'));
 $('welcomePanel').classList.add('hidden');
 $('marketplacePanel')?.classList.remove('hidden');
 $('logoutBtn').classList.add('hidden');
}
async function loadBusinesses(){const box=$('businessList');box.textContent=t('loading');const {data,error}=await client.from('business_members').select('business_id,businesses(id,name,business_type,currency)').eq('user_id',user.id);if(error){box.textContent=error.message;return}box.innerHTML='';const rows=(data||[]).filter(x=>x.businesses);if(!rows.length){box.textContent=t('empty');return}rows.forEach(row=>{const b=row.businesses,div=document.createElement('div'),name=document.createElement('strong'),meta=document.createElement('p'),btn=document.createElement('button');name.textContent=b.name;meta.textContent=b.business_type+' · '+b.currency;btn.textContent=t('open');btn.onclick=()=>selectBusiness(b);div.className='business-row';div.append(name,meta,btn);box.append(div)})}
async function selectBusiness(b){business=b;window.SMARTBIZ_ACTIVE_BUSINESS_ID=b.id;window.SMARTBIZ_BUSINESS_CURRENCY=b.currency||'TZS';window.SMARTBIZ_GET_BUSINESS_ID=()=>window.SMARTBIZ_ACTIVE_BUSINESS_ID||null;$('selectedBusinessPanel').dataset.businessId=b.id;$('selectedBusinessPanel').classList.remove('hidden');$('selectedBusinessName').textContent=b.name;$('selectedBusinessDetails').textContent=b.business_type+' · '+b.currency;$('selectedBusinessPanel').scrollIntoView({behavior:'smooth'});await loadShopProfile();await loadProducts();await loadMovements();await loadSales();window.dispatchEvent(new CustomEvent('smartbiz:business-selected',{detail:{businessId:b.id}}))}
function money(v){return new Intl.NumberFormat(undefined,{minimumFractionDigits:2,maximumFractionDigits:2}).format(Number(v||0))}

function updateSalePrice(){
 const p=products.find(x=>x.id===$('saleProduct').value);
 if(p && !$('saleUnitPrice').dataset.userEdited) $('saleUnitPrice').value=Number(p.selling_price).toFixed(2);
 const qty=Math.max(0,Number($('saleQuantity').value||0)),price=Math.max(0,Number($('saleUnitPrice').value||0));
 $('saleTotal').textContent=business.currency+' '+money(qty*price);
}
function slugify(value){return String(value||'shop').toLowerCase().normalize('NFKD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9]+/g,'-').replace(/^-+|-+$/g,'').slice(0,55)||'shop'}
async function loadShopProfile(){
 if(!business||!user)return;
 const {data,error}=await client.from('seller_shops').select('id,shop_name,slug,category,description,phone,email,location,logo_url,shop_status').eq('business_id',business.id).maybeSingle();
 if(error){msg('shopMessage',error.message);return}
 $('shopForm').dataset.shopId=data?.id||'';
 $('shopName').value=data?.shop_name||business.name||'';
 $('shopCategory').value=data?.category||'Retail';
 $('shopPhone').value=data?.phone||'';
 $('shopLocation').value=data?.location||'';
 $('shopEmail').value=data?.email||'';
 $('shopLogoUrl').value=data?.logo_url||'';
 $('shopDescription').value=data?.description||'';
 $('shopStatus').textContent=data?.shop_status==='ready'?'Profile saved':'Not set up';
 msg('shopMessage',data?`Saved shop profile · private URL slug: ${data.slug}`:'Complete the details and save your shop profile.');
}
async function loadSellerShops(){
 const box=$('adminShopsList');if(!box)return;box.textContent='Loading seller shops...';
 const {data,error}=await client.from('seller_shops').select('id,shop_name,slug,category,phone,email,location,shop_status,created_at,seller_user_id').order('updated_at',{ascending:false}).limit(100);
 if(error){box.textContent=error.message;return}
 if(!data?.length){box.textContent='No seller shop profiles have been created yet.';return}
 box.innerHTML=data.map(x=>`<article class="application-card"><div class="application-head"><div><strong>${escapeHTML(x.shop_name)}</strong><p>${escapeHTML(x.category)} · ${escapeHTML(x.shop_status.toUpperCase())}</p></div><small>${new Date(x.created_at).toLocaleDateString()}</small></div><p><b>Location:</b> ${escapeHTML(x.location)} · <b>Phone:</b> ${escapeHTML(x.phone)}</p><p><b>Shop URL slug:</b> ${escapeHTML(x.slug)}</p><p class="muted">Seller account: ${escapeHTML(x.seller_user_id)}</p></article>`).join('');
}
async function loadSales(){
 if(!business)return;
 const box=$('salesList');box.textContent='Loading sales...';
 const {data,error}=await client.from('sales').select('id,customer_name,payment_method,total_amount,created_at')
  .eq('business_id',business.id).order('created_at',{ascending:false}).limit(20);
 if(error){box.textContent=error.message;return}
 const rows=data||[];
 $('salesCount').textContent=String(rows.length);
 const total=rows.reduce((sum,s)=>sum+Number(s.total_amount||0),0);
 $('salesRevenue').textContent=business.currency+' '+money(total);
 if(!rows.length){box.textContent='No sales recorded yet.';return}
 const labels={cash:'Cash',mobile_money:'Mobile money',bank_transfer:'Bank transfer',credit:'Credit'};
 box.innerHTML=rows.map(s=>`<article class="sale-record"><div><strong>${escapeHTML(s.customer_name||'Walk-in customer')}</strong><small>${escapeHTML(labels[s.payment_method]||s.payment_method)} · ${new Date(s.created_at).toLocaleString()}</small></div><b>${escapeHTML(business.currency)} ${money(s.total_amount)}</b></article>`).join('');
}


async function loadSellerApplicationStatus(profile){
 const form=$('sellerApplicationForm');
 const {data,error}=await client.from('seller_applications').select('id,status,admin_notes,business_name').eq('user_id',user.id).maybeSingle();
 if(error){msg('sellerApplicationMessage',error.message);return}
 if(profile.seller_status==='pending'){
   $('sellerStatusTitle').textContent='Application under review';
   $('sellerStatusText').textContent='Your seller application has been submitted. BLESSYL SMART MARKET administrators will review it.';
   form.classList.add('hidden');
 }else if(profile.seller_status==='rejected'){
   $('sellerStatusTitle').textContent='Application not approved';
   $('sellerStatusText').textContent=(data?.admin_notes?('Admin note: '+data.admin_notes+' — '):'')+'Please contact BLESSYL SMART MARKET support if you need help with your application.';
   form.classList.add('hidden');
 }else{
   $('sellerStatusTitle').textContent='Apply to become a seller';
   $('sellerStatusText').textContent='Complete your business details. Your shop will not be listed publicly until BLESSYL SMART MARKET approves your application.';
   form.classList.remove('hidden');
 }
}
async function loadSellerApplications(){
 const box=$('applicationsList');box.textContent='Loading seller applications...';
 const {data,error}=await client.from('seller_applications')
  .select('id,user_id,business_name,business_type,phone,location,description,status,admin_notes,created_at,profiles!seller_applications_user_id_fkey(email,full_name)')
  .order('created_at',{ascending:false}).limit(100);
 if(error){box.textContent=error.message;return}
 if(!data?.length){box.textContent='No seller applications have been submitted yet.';return}
 box.innerHTML=data.map(a=>{
   const p=a.profiles||{},status=a.status;
   const actions=status==='pending'?`<div class="application-actions"><button data-approve="${a.id}" class="primary small-button">Approve seller</button><button data-reject="${a.id}" class="danger">Reject</button></div>`:'';
   return `<article class="application-card">
    <div class="application-head"><div><strong>${escapeHTML(a.business_name)}</strong><p>${escapeHTML(a.business_type)} · ${escapeHTML(status.toUpperCase())}</p></div><small>${new Date(a.created_at).toLocaleDateString()}</small></div>
    <p><b>Applicant:</b> ${escapeHTML(p.full_name||'Name not provided')} · ${escapeHTML(p.email||'')}</p>
    <p><b>Phone:</b> ${escapeHTML(a.phone)} · <b>Location:</b> ${escapeHTML(a.location)}</p>
    <p>${escapeHTML(a.description||'No business description provided.')}</p>
    ${a.admin_notes?`<p class="muted"><b>Admin note:</b> ${escapeHTML(a.admin_notes)}</p>`:''}${actions}
   </article>`;
 }).join('');
 box.querySelectorAll('[data-approve]').forEach(b=>b.onclick=()=>reviewApplication(b.dataset.approve,'approved'));
 box.querySelectorAll('[data-reject]').forEach(b=>b.onclick=()=>reviewApplication(b.dataset.reject,'rejected'));
}
async function reviewApplication(id,decision){
 const note=prompt(decision==='approved'?'Optional approval note:':'Reason for rejection (recommended):','');
 const {error}=await client.rpc('review_seller_application',{
   application_id_input:id,decision_input:decision,admin_notes_input:note||null
 });
 if(error){msg('adminMessage',error.message);return}
 msg('adminMessage',`Seller application ${decision}.`);
 await loadSellerApplications();
}

function renderProducts(){const list=$('productList'),q=$('productSearch').value.trim().toLowerCase();const filtered=products.filter(p=>[p.name,p.sku,p.category].join(' ').toLowerCase().includes(q));$('productSummary').textContent=`${products.length} product(s) · ${products.reduce((n,p)=>n+Number(p.quantity),0)} total units in stock`;if(!filtered.length){list.textContent=products.length?t('searchEmpty'):t('noProducts');return}list.innerHTML=filtered.map(p=>`<article class="product-card"><div class="product-top"><div><strong>${escapeHTML(p.name)}</strong><div class="muted">${escapeHTML(p.sku||'No SKU')} · ${escapeHTML(p.category||'Uncategorised')}</div></div><span class="stock-pill ${Number(p.quantity)<=Number(p.low_stock_threshold)?'low':''}">${Number(p.quantity)<=Number(p.low_stock_threshold)?t('low'):t('ok')}</span></div><div class="product-stats"><span>Cost<br><b>${escapeHTML(business.currency)} ${money(p.cost_price)}</b></span><span>Price<br><b>${escapeHTML(business.currency)} ${money(p.selling_price)}</b></span><span>Stock<br><b>${Number(p.quantity)} ${escapeHTML(p.unit)}</b></span></div><div class="product-actions"><span class="publish-state">${p.is_published?'Published publicly':'Private'}</span><button data-edit="${p.id}">${t('edit')}</button><button class="danger" data-delete="${p.id}">${t('delete')}</button></div></article>`).join('');list.querySelectorAll('[data-delete]').forEach(btn=>btn.onclick=()=>deleteProduct(btn.dataset.delete));list.querySelectorAll('[data-edit]').forEach(btn=>btn.onclick=()=>editProduct(btn.dataset.edit))}
async function loadProducts(){const {data,error}=await client.from('products').select('*').eq('business_id',business.id).eq('is_active',true).order('name');if(error){$('productList').textContent=error.message;return}products=data||[];renderProducts();const options=products.length?products.map(p=>`<option value="${p.id}">${escapeHTML(p.name)} (${p.quantity} ${escapeHTML(p.unit)})</option>`).join(''):'<option value="">Add a product first</option>';$('stockProduct').innerHTML=options;$('saleProduct').innerHTML=options;updateSalePrice()}
async function loadMovements(){const box=$('movementList');const {data,error}=await client.from('stock_movements').select('id,quantity_change,reason,created_at,products(name,unit)').eq('business_id',business.id).order('created_at',{ascending:false}).limit(10);if(error){box.textContent=error.message;return}if(!data?.length){box.textContent=t('movementsEmpty');return}box.innerHTML=data.map(m=>`<div class="movement-row"><span><b>${escapeHTML(m.products?.name||'Product')}</b><small>${escapeHTML(m.reason||'Stock adjustment')} · ${new Date(m.created_at).toLocaleString()}</small></span><strong class="${m.quantity_change>0?'positive':'negative'}">${m.quantity_change>0?'+':''}${m.quantity_change}</strong></div>`).join('')}
function setProductImagePreview(url){const wrap=$('productImagePreviewWrap'),img=$('productImagePreview');if(url){img.src=url;wrap.classList.remove('hidden')}else{img.removeAttribute('src');wrap.classList.add('hidden')}}
 function clearProductForm(){$('productForm').reset();$('productCost').value='0';$('productQuantity').value='0';$('productThreshold').value='5';$('productImageUrl').value='';$('productImageFile').value='';setProductImagePreview('');$('productPublished').checked=false;$('productForm').dataset.editId=''}
async function deleteProduct(id){if(!confirm(t('confirmDelete')))return;const {error}=await client.from('products').update({is_active:false}).eq('id',id).eq('business_id',business.id);if(error){msg('productMessage',error.message);return}msg('productMessage','Product archived.');await loadProducts()}
function editProduct(id){const p=products.find(x=>x.id===id);if(!p)return;$('productName').value=p.name;$('productSku').value=p.sku||'';$('productImageUrl').value=p.image_url||'';$('productImageFile').value='';setProductImagePreview(p.image_url||'');$('productPublished').checked=!!p.is_published;$('productCategory').value=p.category||'';$('productCost').value=p.cost_price;$('productPrice').value=p.selling_price;$('productQuantity').value=p.quantity;$('productThreshold').value=p.low_stock_threshold;$('productUnit').value=p.unit;$('productForm').dataset.editId=id;$('productMessage').textContent='Edit the details and save. Stock quantity should be changed using Adjust stock.';$('productQuantity').disabled=true;$('productForm').scrollIntoView({behavior:'smooth'})}
$('loginTab').onclick=()=>authMode('login');$('signupTab').onclick=()=>authMode('signup');
$('authForm').onsubmit=async e=>{e.preventDefault();if(!client&&!init()){msg('authMessage',t('setup'));return}const email=$('email').value.trim(),password=$('password').value;$('authSubmit').disabled=true;const r=mode==='signup'?await client.auth.signUp({email,password,options:{data:{full_name:$('fullName').value.trim(),account_type:$('accountType').value}}}):await client.auth.signInWithPassword({email,password});$('authSubmit').disabled=false;if(r.error){msg('authMessage',r.error.message);return}if(mode==='signup'&&!r.data.session){msg('authMessage','Account created. Check your email to confirm, then log in.');return}if(r.data.user)await workspace(r.data.user)};

$('sellerApplicationForm').onsubmit=async e=>{
 e.preventDefault();if(!user)return;
 const btn=$('sellerApplyBtn');btn.disabled=true;
 const {error}=await client.from('seller_applications').insert({
   user_id:user.id,
   business_name:$('sellerBusinessName').value.trim(),
   business_type:$('sellerBusinessType').value,
   phone:$('sellerPhone').value.trim(),
   location:$('sellerLocation').value.trim(),
   description:$('sellerDescription').value.trim()||null,
   status:'pending'
 });
 btn.disabled=false;
 if(error){msg('sellerApplicationMessage',error.message);return}
 msg('sellerApplicationMessage','Application submitted successfully. Your shop is waiting for BLESSYL SMART MARKET approval.');
 await workspace(user);
};
$('refreshApplicationsBtn').onclick=loadSellerApplications;

$('shopForm').onsubmit=async e=>{
 e.preventDefault();if(!business||!user)return;
 const btn=$('saveShopBtn');btn.disabled=true;
 const shopName=$('shopName').value.trim();
 const payload={business_id:business.id,seller_user_id:user.id,shop_name:shopName,slug:slugify(shopName)+'-'+business.id.slice(0,6),category:$('shopCategory').value,phone:$('shopPhone').value.trim(),location:$('shopLocation').value.trim(),email:$('shopEmail').value.trim()||null,logo_url:$('shopLogoUrl').value.trim()||null,description:$('shopDescription').value.trim()||null,shop_status:'ready',updated_at:new Date().toISOString()};
 let result;
 if($('shopForm').dataset.shopId)result=await client.from('seller_shops').update(payload).eq('business_id',business.id).eq('seller_user_id',user.id);
 else result=await client.from('seller_shops').insert(payload);
 btn.disabled=false;
 if(result.error){msg('shopMessage',result.error.message);return}
 msg('shopMessage','Shop profile saved successfully. It is not publicly listed yet.');$('shopStatus').textContent='Profile saved';$('shopForm').dataset.shopId='saved';
};
$('refreshShopsBtn').onclick=loadSellerShops;
$('businessForm').onsubmit=async e=>{e.preventDefault();const button=e.submitter;button.disabled=true;const {data,error}=await client.rpc('create_business',{business_name:$('businessName').value.trim(),business_type_input:$('businessType').value,currency_input:$('businessCurrency').value});button.disabled=false;if(error){msg('businessMessage',error.message);return}msg('businessMessage',t('created'));$('businessForm').reset();await loadBusinesses();const r=await client.from('businesses').select('id,name,business_type,currency').eq('id',data).single();if(r.data)selectBusiness(r.data)};
 $('productImageFile').onchange=()=>{const file=$('productImageFile').files?.[0];if(!file){setProductImagePreview($('productImageUrl').value.trim());return}if(!['image/jpeg','image/png','image/webp','image/gif'].includes(file.type)||file.size>5*1024*1024){$('productImageFile').value='';setProductImagePreview('');msg('productMessage','Choose a JPG, PNG, WEBP or GIF image no larger than 5 MB.');return}setProductImagePreview(URL.createObjectURL(file));msg('productMessage','Photo selected. It will upload when you save the product.');};
 $('productImageUrl').oninput=()=>{if(!$('productImageFile').files?.length)setProductImagePreview($('productImageUrl').value.trim())};
 $('clearProductImageBtn').onclick=()=>{$('productImageFile').value='';$('productImageUrl').value='';setProductImagePreview('')};
 async function uploadProductPhoto(file){if(!user?.id||!business?.id)throw new Error('Please sign in to your approved seller account first.');const ext=({'image/jpeg':'jpg','image/png':'png','image/webp':'webp','image/gif':'gif'})[file.type];if(!ext||file.size>5*1024*1024)throw new Error('Choose a supported image no larger than 5 MB.');const unique=(window.crypto?.randomUUID?crypto.randomUUID():`${Date.now()}-${Math.random().toString(36).slice(2)}`);const path=`${user.id}/${business.id}/${unique}.${ext}`;const {error}=await client.storage.from('product-images').upload(path,file,{cacheControl:'3600',contentType:file.type,upsert:false});if(error)throw error;const {data}=client.storage.from('product-images').getPublicUrl(path);if(!data?.publicUrl)throw new Error('Photo uploaded but its public URL could not be created.');return data.publicUrl;}
 $('productForm').onsubmit=async e=>{e.preventDefault();if(!business)return;const btn=e.submitter;btn.disabled=true;const editId=$('productForm').dataset.editId;let imageUrl=$('productImageUrl').value.trim()||null;const photo=$('productImageFile').files?.[0];if(photo){try{msg('productMessage','Uploading product photo...');imageUrl=await uploadProductPhoto(photo)}catch(err){btn.disabled=false;msg('productMessage',`Photo upload failed: ${err.message||err}`);return}}const payload={business_id:business.id,name:$('productName').value.trim(),sku:$('productSku').value.trim()||null,image_url:imageUrl,is_published:$('productPublished').checked,category:$('productCategory').value.trim()||null,cost_price:Number($('productCost').value),selling_price:Number($('productPrice').value),low_stock_threshold:Number($('productThreshold').value),unit:$('productUnit').value};let result;if(editId)result=await client.from('products').update(payload).eq('id',editId).eq('business_id',business.id);else{payload.quantity=Number($('productQuantity').value);result=await client.from('products').insert(payload)}btn.disabled=false;if(result.error){msg('productMessage',result.error.message);return}$('productQuantity').disabled=false;clearProductForm();msg('productMessage',t('productSaved'));await loadProducts()};
$('stockForm').onsubmit=async e=>{e.preventDefault();if(!business)return;const btn=e.submitter;btn.disabled=true;const {data,error}=await client.rpc('adjust_product_stock',{product_id_input:$('stockProduct').value,quantity_change_input:Number($('stockAmount').value)*($('stockAction').value==='add'?1:-1),reason_input:$('stockReason').value.trim()||'Manual adjustment'});btn.disabled=false;if(error){msg('stockMessage',error.message);return}$('stockForm').reset();msg('stockMessage',t('stockSaved'));await loadProducts();await loadMovements()};

$('saleProduct').onchange=()=>{$('saleUnitPrice').dataset.userEdited='';updateSalePrice()};
$('saleQuantity').oninput=updateSalePrice;
$('saleUnitPrice').oninput=()=>{$('saleUnitPrice').dataset.userEdited='1';updateSalePrice()};
$('saleForm').onsubmit=async e=>{
 e.preventDefault();if(!business)return;
 const btn=$('recordSaleBtn');btn.disabled=true;
 const productId=$('saleProduct').value,quantity=Number($('saleQuantity').value),unitPrice=Number($('saleUnitPrice').value);
 if(!productId||!Number.isInteger(quantity)||quantity<1||!Number.isFinite(unitPrice)||unitPrice<0){msg('saleMessage','Check the product, quantity and selling price.');btn.disabled=false;return}
 const {data,error}=await client.rpc('record_business_sale',{
  business_id_input:business.id,
  customer_name_input:$('saleCustomer').value.trim()||null,
  payment_method_input:$('salePayment').value,
  notes_input:$('saleNotes').value.trim()||null,
  items_input:[{product_id:productId,quantity:quantity,unit_price:unitPrice}]
 });
 btn.disabled=false;
 if(error){msg('saleMessage',error.message);return}
 $('saleForm').reset();$('saleQuantity').value='1';$('saleUnitPrice').dataset.userEdited='';msg('saleMessage','Sale recorded successfully. Stock has been reduced.');
 await loadProducts();await loadMovements();await loadSales();
};
$('refreshSalesBtn').onclick=loadSales;

$('productSearch').oninput=renderProducts;$('refreshProductsBtn').onclick=async()=>{await loadProducts();await loadMovements();await loadSales()};$('changeWorkspaceBtn').onclick=()=>{$('selectedBusinessPanel').classList.add('hidden');business=null;window.SMARTBIZ_ACTIVE_BUSINESS_ID=null;window.SMARTBIZ_GET_BUSINESS_ID=()=>null;$('selectedBusinessPanel').dataset.businessId='';window.scrollTo({top:0,behavior:'smooth'})};
$('logoutBtn').onclick=async()=>{await client.auth.signOut();loginView()};$('languageBtn').onclick=()=>{lang=lang==='en'?'sw':'en';$('languageBtn').textContent=lang==='en'?'Kiswahili':'English';authMode(mode);if(user)loadBusinesses()};
$('year').textContent=new Date().getFullYear();authMode(mode);if(init()){client.auth.getSession().then(({data})=>{if(data.session)workspace(data.session.user)});client.auth.onAuthStateChange((event,session)=>{if(session)workspace(session.user);else if(user)loginView()})}
})();

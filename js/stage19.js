/* BLESSYL SMART MARKET Stage 19 — Security, Performance & Quality Assurance */
(()=>{
 'use strict';
 const $=id=>document.getElementById(id);
 const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 let db=null, busy=false;
 function mount(){
  const host=$('adminPanel'); if(!host||$('stage19HealthCentre'))return;
  const section=document.createElement('section'); section.id='stage19HealthCentre'; section.className='subcard s19-wrap';
  section.innerHTML=`<div class="s19-head"><div><small>STAGE 19 · SECURITY & QUALITY</small><h2>Platform Health & Security Centre</h2><p class="muted">Run practical checks on account session, database protection and platform responsiveness.</p></div><button type="button" id="s19Run">Run checks</button></div>
   <p id="s19Message" class="message" role="status">Ready to run platform checks.</p>
   <div class="s19-cards" id="s19Summary"><article><b>—</b><span>Session</span></article><article><b>—</b><span>Database</span></article><article><b>—</b><span>RLS checks</span></article><article><b>—</b><span>Response time</span></article></div>
   <div class="s19-grid"><article><h3>Security configuration</h3><div id="s19Security"><p class="muted">Run checks to inspect Row Level Security on core tables.</p></div></article><article><h3>Connectivity & performance</h3><div id="s19Performance"><p class="muted">Run checks to measure database response and connection status.</p></div></article></div>
   <div class="s19-note"><b>Important:</b> These are configuration and availability checks, not a complete penetration test or independent security certification. Do not share passwords, secret keys or service-role keys.</div>`;
  host.append(section); $('s19Run').addEventListener('click',run);
 }
 const msg=t=>{if($('s19Message'))$('s19Message').textContent=t};
 function summary(values){$('s19Summary').innerHTML=values.map(([v,l])=>`<article><b>${esc(v)}</b><span>${esc(l)}</span></article>`).join('');}
 async function run(){
  if(busy)return; busy=true; const btn=$('s19Run'); if(btn)btn.disabled=true;
  db=window.SMARTBIZ_CLIENT;
  if(!db){msg('Database client is not ready. Please refresh and sign in again.');busy=false;if(btn)btn.disabled=false;return;}
  msg('Running platform checks…'); const started=performance.now();
  let sessionLabel='Unknown', dbLabel='Checking', audit=[];
  try{
   const auth=await db.auth.getSession();
   if(auth.error)throw auth.error;
   sessionLabel=auth.data?.session?'Active':'No active session';
   const ping=await db.from('profiles').select('id',{head:true,count:'estimated'});
   if(ping.error)throw ping.error;
   dbLabel='Connected';
   const a=await db.rpc('smartbiz_stage19_security_audit');
   if(a.error)throw a.error;
   audit=Array.isArray(a.data)?a.data:[];
   const elapsed=Math.max(0,Math.round(performance.now()-started));
   const enabled=audit.filter(x=>x.exists&&x.rls_enabled).length;
   const total=audit.length;
   const missing=audit.filter(x=>!x.exists||!x.rls_enabled);
   summary([[sessionLabel,'Session'],[dbLabel,'Database'],[`${enabled}/${total}`,'Tables with RLS'],[`${elapsed} ms`,'Response time']]);
   $('s19Security').innerHTML=audit.map(x=>`<div class="s19-check"><div><b>${esc(x.table_name)}</b><small>${Number(x.policy_count||0)} policies</small></div><strong class="${x.exists&&x.rls_enabled?'s19-good':'s19-warn'}">${!x.exists?'NOT FOUND':x.rls_enabled?'RLS ENABLED':'RLS DISABLED'}</strong></div>`).join('')||'<p>No audit results returned.</p>';
   const policyTotal=audit.reduce((n,x)=>n+Number(x.policy_count||0),0);
   $('s19Performance').innerHTML=`<div class="s19-check"><div><b>Database connection</b><small>Authenticated profile query</small></div><strong class="s19-good">CONNECTED</strong></div><div class="s19-check"><div><b>Session status</b><small>Supabase authentication session</small></div><strong class="${sessionLabel==='Active'?'s19-good':'s19-warn'}">${esc(sessionLabel.toUpperCase())}</strong></div><div class="s19-check"><div><b>Policy coverage</b><small>${policyTotal} policies found across audited tables</small></div><strong>${policyTotal}</strong></div><div class="s19-check"><div><b>Database round trip</b><small>Profile connectivity check</small></div><strong>${elapsed} ms</strong></div>`;
   msg(missing.length?`Checks completed. Attention: ${missing.length} audited table(s) are missing or have RLS disabled. Review with a developer before launch.`:'Checks completed. RLS is enabled on all audited tables. Review individual policies before public launch.');
  }catch(e){
   const elapsed=Math.max(0,Math.round(performance.now()-started));
   summary([[sessionLabel,'Session'],['Check failed','Database'],['Unavailable','RLS checks'],[`${elapsed} ms`,'Elapsed']]);
   $('s19Security').innerHTML='<p class="s19-warn">Security audit could not be completed. Run the Stage 19 SQL migration, then refresh. Details: '+esc(e.message||String(e))+'</p>';
   $('s19Performance').innerHTML='<p class="s19-warn">A database check failed. Confirm your connection and sign-in status.</p>';
   msg('Some checks could not finish: '+(e.message||String(e)));
  }finally{busy=false;if(btn)btn.disabled=false;}
 }
 function start(){if(window.SMARTBIZ_PROFILE?.account_type!=='admin')return;mount();}
 document.addEventListener('DOMContentLoaded',()=>{window.addEventListener('smartbiz:admin-ready',start);if(window.SMARTBIZ_PROFILE?.account_type==='admin')start();});
})();

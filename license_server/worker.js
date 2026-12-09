const cors = {"Access-Control-Allow-Origin":"*","Access-Control-Allow-Methods":"GET,POST,OPTIONS","Access-Control-Allow-Headers":"Content-Type,Authorization"};
const json = (data, status=200) => new Response(JSON.stringify(data), {status,headers:{...cors,"Content-Type":"application/json; charset=utf-8"}});
const html = `<!doctype html><html lang="ar" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>لوحة تفعيل ماجدحساباتي</title><style>body{font-family:Arial;background:#0e1917;color:#eef8f4;margin:0;padding:20px}.wrap{max-width:900px;margin:auto}h2{color:#e0b65b}input,button,select{padding:12px;border-radius:10px;border:0;margin:5px}input{min-width:220px}button{background:#087f70;color:white;font-weight:bold;cursor:pointer}.card{background:#1b2926;padding:15px;border-radius:15px;margin:12px 0}.muted{color:#a8c0b9}.row{display:flex;gap:8px;flex-wrap:wrap;align-items:center}.code{font-family:monospace;direction:ltr}</style><div class="wrap"><h2>لوحة تحكم ماجدحساباتي</h2><p class="muted">أدخل مفتاح الإدارة السري لعرض طلبات التفعيل وإدارة الاشتراكات.</p><input id="key" type="password" placeholder="مفتاح الإدارة السري"><button onclick="loadReq()">دخول / تحديث</button><div id="msg"></div><div id="items"></div><script>
async function api(path,method='GET',body){let k=document.getElementById('key').value;let r=await fetch('/admin/api/'+path,{method,headers:{'Authorization':'Bearer '+k,'Content-Type':'application/json'},body:body?JSON.stringify(body):undefined});let d=await r.json();if(!r.ok)throw Error(d.error||'فشل الطلب');return d}
async function loadReq(){let box=document.getElementById('items'),msg=document.getElementById('msg');try{let d=await api('requests');msg.textContent='طلبات التفعيل: '+d.requests.length;box.innerHTML='';d.requests.forEach(x=>{let e=document.createElement('div');e.className='card';e.innerHTML='<b>رمز الطلب: <span class="code"></span></b><p class="muted code"></p><div class="row"><select><option value="monthly">شهري</option><option value="yearly">سنوي</option><option value="free">مجاني دائم</option><option value="free30">مجاني 30 يوم</option></select><button>تفعيل</button><button style="background:#854b42">رفض الطلب</button></div>';e.querySelectorAll('span')[0].textContent=x.request_code;e.querySelectorAll('p')[0].textContent=x.device_id;e.querySelectorAll('button')[0].onclick=async()=>{try{await api('activate','POST',{deviceId:x.device_id,plan:e.querySelector('select').value});await loadReq()}catch(z){alert(z.message)}};e.querySelectorAll('button')[1].onclick=async()=>{try{await api('reject','POST',{deviceId:x.device_id});await loadReq()}catch(z){alert(z.message)}};box.appendChild(e)})}catch(e){msg.textContent=e.message}}
</script></div></html>`;
export default {
 async fetch(req, env) {
  if(req.method==='OPTIONS') return new Response(null,{headers:cors});
  const u=new URL(req.url), p=u.pathname;
  if(p==='/' || p==='/admin') return new Response(html,{headers:{'Content-Type':'text/html; charset=utf-8'}});
  if(p==='/v1/status' && req.method==='GET') {
   const device=u.searchParams.get('device'); if(!device) return json({error:'device required'},400);
   const row=await env.DB.prepare('SELECT plan,status,expires_at FROM licenses WHERE device_id=?').bind(device).first();
   if(!row || row.status!=='active') return json({active:false,status:'not_active'});
   const expired=row.expires_at && Date.parse(row.expires_at)<=Date.now();
   if(expired){await env.DB.prepare("UPDATE licenses SET status='expired' WHERE device_id=?").bind(device).run();return json({active:false,status:'expired'});}
   return json({active:true,plan:row.plan,expiresAt:row.expires_at});
  }
  if(p==='/v1/request' && req.method==='POST') {
   const b=await req.json(); if(!b.deviceId) return json({error:'deviceId required'},400);
   const code='MJ-'+crypto.randomUUID().replaceAll('-','').slice(0,10).toUpperCase();
   await env.DB.prepare('INSERT INTO activation_requests(device_id,request_code,created_at,app_version) VALUES(?,?,?,?) ON CONFLICT(device_id) DO UPDATE SET request_code=excluded.request_code,created_at=excluded.created_at,app_version=excluded.app_version').bind(b.deviceId,code,new Date().toISOString(),String(b.version||'5')).run();
   return json({requestCode:code});
  }
  if(p.startsWith('/admin/api/')) {
   if(!env.ADMIN_KEY || req.headers.get('Authorization')!=='Bearer '+env.ADMIN_KEY) return json({error:'غير مصرح'},401);
   const action=p.slice('/admin/api/'.length);
   if(action==='requests' && req.method==='GET') {const r=await env.DB.prepare('SELECT device_id,request_code,created_at FROM activation_requests ORDER BY created_at DESC').all();return json({requests:r.results||[]});}
   if(action==='activate' && req.method==='POST') {
    const b=await req.json(); if(!b.deviceId || !['monthly','yearly','free','free30'].includes(b.plan)) return json({error:'بيانات غير صحيحة'},400);
    const now=new Date(), exp=b.plan==='free'?null:new Date(now.getTime()+(b.plan==='monthly'?30:b.plan==='yearly'?365:30)*86400000).toISOString();
    await env.DB.prepare('INSERT INTO licenses(device_id,plan,status,activated_at,expires_at) VALUES(?,?,?,?,?) ON CONFLICT(device_id) DO UPDATE SET plan=excluded.plan,status=\'active\',activated_at=excluded.activated_at,expires_at=excluded.expires_at').bind(b.deviceId,b.plan,'active',now.toISOString(),exp).run();
    await env.DB.prepare('DELETE FROM activation_requests WHERE device_id=?').bind(b.deviceId).run();return json({ok:true,expiresAt:exp});
   }
   if(action==='reject' && req.method==='POST'){const b=await req.json();await env.DB.prepare('DELETE FROM activation_requests WHERE device_id=?').bind(b.deviceId).run();return json({ok:true});}
  }
  return json({error:'Not found'},404);
 }
};

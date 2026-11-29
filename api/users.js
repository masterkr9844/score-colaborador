const URL='https://lzzivhanlesjyjckhspk.supabase.co';
module.exports=async(req,res)=>{
res.setHeader('Cache-Control','no-store');
if(req.method!=='POST')return res.status(405).json({error:'Método inválido'});
const secret=process.env.SUPABASE_SERVICE_ROLE_KEY;
if(!secret)return res.status(503).json({error:'Configure a chave privada no Vercel.'});
const call=async(path,method='GET',body,token=secret)=>{const r=await fetch(URL+path,{method,headers:{apikey:secret,Authorization:'Bearer '+token,'Content-Type':'application/json',Prefer:'return=representation'},...(body===undefined?{}:{body:JSON.stringify(body)})});const t=await r.text();const d=t?JSON.parse(t):null;if(!r.ok)throw Error(d?.message||d?.msg||d?.error_description||'Falha no Supabase');return d};
try{
const token=(req.headers.authorization||'').replace(/^Bearer /,'');if(!token)return res.status(401).json({error:'Entre novamente'});
const me=await call('/auth/v1/user','GET',undefined,token);
const p=await call('/rest/v1/score_users?id=eq.'+encodeURIComponent(me.id)+'&select=role');if(p[0]?.role!=='admin')return res.status(403).json({error:'Acesso negado'});
const {action,id,name,email,password,role}=req.body||{};
const path='/auth/v1/admin/users';
const profilePath='/rest/v1/score_users';
if(action==='list'){const profiles=await call(profilePath+'?select=*');const users=[];for(let page=1;page<=100;page++){const r=await call(path+'?page='+page+'&per_page=100');users.push(...r.users);if(r.users.length<100)break;}return res.json({users:users.map(u=>({id:u.id,self:u.id===me.id,email:u.email?.endsWith('@score.invalid')?'':u.email,name:profiles.find(p=>p.id===u.id)?.name||'',role:profiles.find(p=>p.id===u.id)?.role||'',blocked:!!u.banned_until&&new Date(u.banned_until)>new Date()}))});}
if(action==='create'){if(!name?.trim()||(email&&!email.includes('@'))||typeof password!=='string'||password.length<12||!['admin','leader'].includes(role))throw Error('Preencha os dados; senha mínima de 12 caracteres.');const existing=await call(profilePath+'?select=name');if(existing.some(p=>p.name.trim().toLowerCase()===name.trim().toLowerCase()))throw Error('Nome de usuário já utilizado');const loginEmail=email?.trim()||require('crypto').randomUUID()+'@score.invalid';const u=await call(path,'POST',{email:loginEmail,password,email_confirm:true});try{await call(profilePath,'POST',{id:u.id,name:name.trim(),role});}catch(e){await call(path+'/'+u.id,'DELETE');throw e;}return res.json({ok:true});}
if(!/^[0-9a-f-]{36}$/i.test(id||''))throw Error('Não é permitido alterar sua própria conta nesta área.');
if(id===me.id&&(!['edit','password'].includes(action)||(action==='edit'&&role!=='admin')))throw Error('Sua conta deve permanecer ativa e administradora.');
if(action==='edit'){if(!name?.trim()||!['admin','leader'].includes(role))throw Error('Dados inválidos');const existing=await call(profilePath+'?select=id,name');if(existing.some(p=>p.id!==id&&p.name.trim().toLowerCase()===name.trim().toLowerCase()))throw Error('Nome de usuário já utilizado');if(email!==undefined){if(typeof email!=='string'||(email.trim()&&!email.includes('@')))throw Error('E-mail inválido');const current=await call(path+'/'+id);const next=email.trim()||(current.email?.endsWith('@score.invalid')?current.email:require('crypto').randomUUID()+'@score.invalid');if(next!==current.email)await call(path+'/'+id,'PUT',{email:next,email_confirm:true});}await call(profilePath+'?id=eq.'+id,'PATCH',{name:name.trim(),role});}
else if(action==='password'){if(typeof password!=='string'||password.length<12)throw Error('Senha mínima de 12 caracteres');await call(path+'/'+id,'PUT',{password});}
else if(action==='block'){await call(profilePath+'?id=eq.'+id,'DELETE');await call(path+'/'+id,'PUT',{ban_duration:'876000h'});}
else if(action==='unblock'){if(!name?.trim()||!['admin','leader'].includes(role))throw Error('Informe nome e perfil');await call(path+'/'+id,'PUT',{ban_duration:'none'});await call(profilePath,'POST',{id,name:name.trim(),role});}
else throw Error('Operação inválida');return res.json({ok:true});
}catch(e){return res.status(400).json({error:e.message});}
};
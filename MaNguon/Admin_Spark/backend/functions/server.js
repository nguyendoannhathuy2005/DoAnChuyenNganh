'use strict';
const https=require('node:https');
function serve(settings,handler){
 const server=https.createServer({...settings,minVersion:'TLSv1.2',requestTimeout:15000,headersTimeout:10000},async(req,res)=>{
   res.setHeader('Content-Type','application/json; charset=utf-8');
   res.setHeader('Cache-Control','no-store');
   const fail=status=>{res.statusCode=status;res.end(JSON.stringify({error:'Yêu cầu không hợp lệ.'}));};
   if(req.method!=='POST'||req.url!=='/adminV4'||req.headers.origin)return fail(403);
   if((req.headers['content-type']||'').split(';')[0]!=='application/json')return fail(415);
   try{
    let n=0;const chunks=[];
    for await(const bytes of req){n+=bytes.length;if(n>96000)return fail(413);chunks.push(bytes);}
    const rawBody=Buffer.concat(chunks);
    await handler({method:req.method,body:JSON.parse(rawBody),rawBody,get:k=>req.headers[k],is:t=>t==='application/json'},
       {set:(k,v)=>res.setHeader(k,v),status(code){res.statusCode=code;return this;},json:v=>res.end(JSON.stringify(v))});
   }catch{if(!res.headersSent)fail(400);else res.destroy();}
 });
 return server;
}
module.exports={serve};
if(require.main===module){
 const project='suc-khoe-tap-luyen-76e20';
 const env=process.env;
 const key=JSON.parse(require('node:fs').readFileSync(env.GOOGLE_APPLICATION_CREDENTIALS,'utf8'));
 if(key.project_id!==project||key.type!=='service_account'||!env.OWNER_UID)throw Error('Sai du an hoac thieu UID.');
 const {adminV4}=require('./index');
 const {getFirestore}=require('firebase-admin/firestore');
 const {getAuth}=require('firebase-admin/auth');
 const server=serve({pfx:Buffer.from(env.TLS_PFX,'base64'),passphrase:env.TLS_PASSWORD},adminV4);
 delete env.TLS_PFX;delete env.TLS_PASSWORD;
 server.on('error',e=>{console.error('Loi may chu',e.code);process.exit(1);});
 (async()=>{
  const user=await getAuth().getUser(env.OWNER_UID);
  const role=await getFirestore().collection('quan_tri').doc(env.OWNER_UID).get();
  if(user.disabled||role.get('hoat_dong')!==true)throw Error('role');
  server.listen(18743,'127.0.0.1',()=>console.log('ADMIN SPARK SAN SANG. Giu cua so nay mo. Ctrl+C de dung.'));
 })().catch(e=>{console.error('Kiem tra UID, hoat_dong, mang va quyen dich vu.',e.code||'role');process.exit(1);});
}

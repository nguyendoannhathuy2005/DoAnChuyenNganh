'use strict';
// Test the real request handler against isolated in-memory doubles. No network.
const assert=require('node:assert/strict'),test=require('node:test'),vm=require('node:vm'),fs=require('node:fs');
function sandbox(){
 const docs=new Map([['quan_tri/root',{hoat_dong:true}],['quan_tri/editor',{hoat_dong:true}]]);
 let seq=0;
 const ref=(path,id)=>({path,id,async get(){const d=docs.get(path);return {id,exists:!!d,data:()=>d,get:k=>d?.[k]};},update(r){docs.set(path,{...docs.get(path),...r});}});
 const db={collection:path=>({doc:(id='ref'+(++seq))=>ref(path+'/'+id,id)}),runTransaction:async cb=>cb({
  get:r=>r.get(),getAll:(...rs)=>Promise.all(rs.map(r=>r.get())),delete:r=>docs.delete(r.path),
  set:(r,d)=>docs.set(r.path,d),create:(r,d)=>docs.set(r.path,d)})};
 const users=new Map([['student',{disabled:false}]]);
 const auth={verifyIdToken:async(token,revoked)=>{assert.equal(revoked,true);if(token==='invalid')throw Error();return {uid:token};},getUser:async id=>users.get(id),
 updateUser:async(id,d)=>users.set(id,d),revokeRefreshTokens:async id=>{users.get(id).revoked=true;}};
 const mocks={'firebase-functions/v2/https':{onRequest:(_,fn)=>fn},'firebase-admin/app':{initializeApp(){}},'firebase-admin/auth':{getAuth:()=>auth},'firebase-admin/firestore':{getFirestore:()=>db,FieldValue:{serverTimestamp:()=>123},Timestamp:{fromMillis:v=>({toMillis:()=>v})}},'./domain':require('./domain')};
 const exp={};vm.runInNewContext(fs.readFileSync(__dirname+'/index.js','utf8'),{require:n=>mocks[n],exports:exp,process:{env:{OWNER_UID:'root'}},console});
 async function call(token,body,status=200){
   const res={code:200,set(){},status(n){this.code=n;return this;},json(v){this.v=v;}};
   await exp.adminV4({method:'POST',is:()=>true,rawBody:Buffer.from(JSON.stringify(body)),get:()=>token?'Bearer '+token:null,body},res);
   assert.equal(res.code,status,JSON.stringify(res.v));return res.v;
 }
 return {call,docs,users};
}
test('API từ chối token thiếu, vô hiệu, người thường và cấp quyền trái vai trò',async()=>{
 const {call}=sandbox();for(const uid of ['', 'invalid'])await call(uid,{op:'audit'},401);
 await call('student',{op:'publish'},403);await call('editor',{op:'users'},403);
 await call('editor',{op:'admin',target:'student',value:true},403);
 await call('root',{op:'disabled',target:'root',value:true},403);
});
test('API cấp, thu hồi, khóa, thu hồi phiên và mở khóa',async()=>{
 const {call,users}=sandbox();
 const role={op:'admin',target:'student',value:true};
 await call('root',role);await call('student',{op:'news'});
 await call('root',{...role,value:false});await call('student',{op:'news'},403);
 await call('root',{...role,op:'disabled'});assert.ok(users.get('student').revoked);
 await call('root',{...role,op:'disabled',value:false});assert.equal(users.get('student').disabled,false);
});
test('API sửa, ẩn, xung đột phiên bản và khôi phục',async()=>{
 const {call,docs}=sandbox();
 const row={id:'start',an:false,ten:'A',mo_ta:'B',months:6,band:2,phases:['easy','','','',''],pattern:'walk easy',accent:'march heel',cadence:2,links:['ht2_01']};
 const op={op:'save',id:row.id,kind:'j',rev:0,row};const path='thu_vien_v2/v4_start';
 await call('editor',op);const rev=docs.get(path).rev;
 await call('editor',op,409);await call('editor',{...op,rev,row:{...row,an:true}});
 assert.ok(docs.get(path).row.an);await call('editor',{...op,op:'reset',rev:docs.get(path).rev});assert.ok(!docs.has(path));
 assert.equal([...docs.keys()].filter(k=>k.startsWith('nhat_ky_quan_tri/')).length,3);
});
test('API phát và thu hồi bản tin',async()=>{
 const {call}=sandbox();
 await call('root',{op:'publish',active:true,title:'Tin mới',body:'Nội dung'});
 assert.equal((await call('root',{op:'news'})).title,'Tin mới');
 await call('root',{op:'publish',active:false});
 assert.equal((await call('root',{op:'news'})).active,false);
});

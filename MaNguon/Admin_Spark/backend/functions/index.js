'use strict';

const {initializeApp}=require('firebase-admin/app');
const {getAuth}=require('firebase-admin/auth');
const {getFirestore,FieldValue,Timestamp}=require('firebase-admin/firestore');
const {check,txt,authorize,prepare,metrics,builtin,validId}=require('./domain');
initializeApp({projectId:'suc-khoe-tap-luyen-76e20'});
const db=getFirestore(),auth=getAuth(),roles=db.collection('quan_tri'),lib=db.collection('thu_vien_v2');
const logs=db.collection('nhat_ky_quan_tri'),news=lib.doc('tin_chung');
const now=()=>FieldValue.serverTimestamp();
async function accounts(){
 const all=[];let page;
 do{
   const r=await auth.listUsers(1000,page);all.push(...r.users);page=r.pageToken;
   check(all.length<=10000,'Vượt giới hạn 10.000 tài khoản. Cần triển khai phân trang máy chủ.',413);
 }while(page);
 return all;
}
async function aggregate(group,...fields){
 const res=await db.collectionGroup(group).limit(2000).select(...fields).get();
 return res.docs.map(doc=>doc.data());
}
async function handle(uid,b){
 const owner=process.env.OWNER_UID, {op,target,value,kind,id}=b;
 const role=roles.doc(uid);
 const verify=s=>authorize(uid,owner,s.get('hoat_dong'),op,target);
 verify(await role.get());
 const entry=(action,obj)=>({actor:uid,action,target:obj,time:now()});
 const mutate=fn=>db.runTransaction(async t=>{verify(await t.get(role));await fn(t);return {ok:true};});
 switch(op){
 case 'users':{
   const [all,admins]=await Promise.all([accounts(),roles.where('hoat_dong','==',true).get()]);
   const active=new Set(admins.docs.map(d=>d.id));
   return {items:all.map(u=>({uid:u.uid,email:u.email||null,name:u.displayName||null,created:Date.parse(u.metadata.creationTime),admin:active.has(u.uid),disabled:u.disabled,owner:u.uid===owner}))};
 }
 case 'admin':case 'disabled':{
   check(typeof value==='boolean');
   const u=await auth.getUser(target);
   if(op==='admin'){
     check(!value||!u.disabled,'Mở khóa trước khi cấp quyền.');
     return mutate(async t=>{
       const r=roles.doc(target);
       check(((await t.get(r)).get('hoat_dong')===true)!==value,'Quyền đã thay đổi. Hãy tải lại.');
       t.set(r,{hoat_dong:value,sua_luc:now()},{merge:true});
       t.create(logs.doc(),entry(value?'Cấp quyền quản trị':'Thu hồi quyền',target));
     });
   }
   check(u.disabled!==value,'Trạng thái đã thay đổi. Hãy tải lại.');
   const log=logs.doc(),label=value?'Khóa tài khoản':'Mở khóa';
   await mutate(async t=>{t.create(log,entry('Yêu cầu '+label,target));});
   await auth.updateUser(target,{disabled:value});
   if(value)await auth.revokeRefreshTokens(target);
   await log.update({action:label,time:now()});return {ok:true};
 }
 case 'audit':{
   const r=await logs.orderBy('time','desc').limit(100).get();
   return {items:r.docs.map(d=>({...d.data(),time:d.get('time')?.toMillis()??null}))};
 }
 case 'stats':return metrics(...await Promise.all([accounts(),aggregate('lo_trinh_ca_nhan','lo_trinh_mau_id'),aggregate('buoi_tap','hoan_thanh','hoan_thanh_luc','bai_tap'),aggregate('trang_thai','ht3')]));
 case 'news':{
   const d=(await news.get()).data();
   return d?.active&&d.expires.toMillis()>Date.now()?{...d,expires:d.expires.toMillis()}:{active:false};
 }
 case 'publish':{
   check(typeof b.active==='boolean');
   return mutate(async t=>{
     const log=logs.doc();
     t.set(news,b.active?{key:log.id,active:true,title:txt(b.title,70),body:txt(b.body,240),expires:Timestamp.fromMillis(Date.now()+604800000)}:{active:false});
     t.create(log,entry(b.active?'Phát bản tin':'Thu hồi bản tin','Bản tin chung'));
   });
 }
 case 'save':case 'reset':{
   validId(kind,id);
   const doc=lib.doc('v4_'+id);
   return mutate(async t=>{
     const snapshot=await t.get(doc),old=snapshot.data();
     check((old?.rev??0)===b.rev,'Có thay đổi mới. Quay lại danh sách và mở lại mục này.',409);
     const revision=logs.doc(),base=builtin(kind,id);
     if(op==='reset'){
       check(base,'Chỉ nội dung gốc có thể đặt lại.');
       t.delete(doc);
       if(kind!=='j')t.delete(lib.doc(id));
       t.create(revision,entry('Khôi phục bản gốc',id));return;
     }
     const library=new Map();
     if(kind!=='x'){
       const refs=kind==='p'?b.row?.lich?.flatMap(day=>day.bai.map(x=>validId('x',x.id))):b.row?.links?.map(x=>validId('p',x));
       check(Array.isArray(refs)&&refs.length<=1620);
       const keys=[...new Set(refs)];check(keys.length<=200);
       if(keys.length)for(const s of await t.getAll(...keys.map(key=>lib.doc('v4_'+key)))){
          if(s.exists)library.set(s.id.slice(3),s.get('row'));
       }
     }
     const row=prepare(kind,id,b.row,library);
     const label=!base&&!old?'Thêm':row.an&&!old?.row.an?'Ẩn':!row.an&&old?.row.an?'Hiện lại':'Chỉnh sửa';
     t.set(doc,{kind,row,rev:revision.id,sua_luc:now()});
     t.create(revision,entry(label+' '+({p:'lộ trình',x:'bài tập',j:'hành trình'})[kind],id+' · '+row.ten));
   });
 }
 default:check(false,'Thao tác không hợp lệ.');
 }
}
exports.adminV4=async(req,res)=>{
 res.set('Cache-Control','no-store');
 try{
   check(req.method==='POST'&&req.is('application/json')&&req.body?.op,'Yêu cầu không hợp lệ.');
   check(req.rawBody.length<=96000,'Nội dung quá lớn.',413);
   const token=/^Bearer (\S+)$/.exec(req.get('authorization')||'')?.[1];
   check(token,'Vui lòng đăng nhập.',401);
   const user=await auth.verifyIdToken(token,true).catch(()=>null);
   check(user?.uid,'Phiên không hợp lệ. Hãy đăng nhập lại.',401);
   return res.json(await handle(user.uid,req.body));
 }catch(e){
   if(!e.expected)console.error('adminV4',e.code||'internal');
   return res.status(e.expected?e.status:500).json({error:e.expected?e.message:'Thao tác chưa được xác nhận. Kiểm tra dữ liệu và quyền dịch vụ trước khi thử lại.'});
 }
};

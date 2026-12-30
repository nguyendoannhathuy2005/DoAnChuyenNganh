'use strict';
const ids=require('./ids.json');
function check(ok,message='Dữ liệu không hợp lệ.',status=400){
 if(!ok)throw Object.assign(new Error(message),{status,expected:true});
}
function txt(s,n=800,empty=false){
 check(typeof s==='string'&&s.length<=n&&(empty||s.trim().length),'Kiểm tra nội dung và giới hạn ký tự.');
 return s.trim();
}
function num(n,min,max){check(Number.isInteger(n)&&n>=min&&n<=max,'Số ngoài phạm vi cho phép.');return n;}
function arr(a,min,max){check(Array.isArray(a)&&a.length>=min&&a.length<=max,'Kiểm tra số phần tử trong danh sách.');return a;}
function allowed(v,options){check(options.includes(v),'Giá trị không thuộc danh mục.');return v;}
const words=(v,min=1)=>arr(v,min,20).map(s=>txt(s,128));
const uniq=a=>[...new Set(a)];
function media(s,video=false){
 if(!video&&ids.images.includes(s))return s;
 let url;
 try{url=new URL(txt(s,2048));}catch{check(false,'Ảnh hoặc video phải dùng mã ảnh gốc hoặc liên kết HTTPS.');}
 const hosts=(process.env.MEDIA_HOSTS||'firebasestorage.googleapis.com').split(',').map(h=>h.trim().toLowerCase());
 check(url.protocol==='https:'&&!url.username&&!url.password&&!url.port&&hosts.includes(url.hostname),'Tên miền ảnh hoặc video chưa được cấp phép.');
 check(!video||/\.mp4$/i.test(url.pathname),'Liên kết phải trỏ trực tiếp tới tệp .mp4.');
 return url.href;
}
function builtin(k,id){return k==='x'?Object.hasOwn(ids.x,id):ids[k].includes(id);}
function validId(k,id){
 allowed(k,['x','p','j']);
 check(typeof id==='string'&&(builtin(k,id)||new RegExp('^'+k+'_[a-zA-Z0-9]{20}$').test(id)),'Mã không hợp lệ.');
 return id;
}
function prepare(k,id,r,library){
 validId(k,id);check(r?.id===id&&typeof r.an==='boolean');
 const out={id,an:r.an,ten:txt(r.ten,80)};
 if(k!=='j')out.do_kho=allowed(r.do_kho,['Người mới','Trung bình','Nâng cao']);
 if(k==='x'){
   check((r.lan===0)!==(r.giay===0),'Chọn số lần hoặc số giây.');
   Object.assign(out,{en:txt(r.en),chinh:words(r.chinh),phu:words(r.phu,0),dung_cu:txt(r.dung_cu,128),
     anh:arr(r.anh,2,2).map(s=>media(s)),buoc:arr(r.buoc,2,2).map(s=>txt(s)),video:r.video?media(r.video,true):'',
     hiep:num(r.hiep,1,10),lan:num(r.lan,0,200),giay:num(r.giay,0,900),nghi:num(r.nghi,0,600)});
   for(const key of ['tho','loi','an_toan','de','nguon'])out[key]=txt(r[key]);
 }else if(k==='p'){
   const ngay=num(r.ngay,1,90),phut=num(r.phut,1,180),muscles=[],tools=[];
   let prev=-1;
   const lich=arr(r.lich,1,90).map(d=>{
    prev=num(d.ngay,prev+1,ngay-1);
    return {ngay:prev,bai:arr(d.bai,1,18).map(b=>{
      const key=validId('x',b.id),ex=library.get(key)||ids.x[key];
      check(ex,'Không tìm thấy bài tập.');muscles.push(...ex.chinh);tools.push(ex.dung_cu);
      return {id:key,hiep:num(b.hiep,1,10)};
    })};
   });
   Object.assign(out,{ngay,phut,lich,tuan:Math.ceil(ngay/7),tong_phut:lich.length*phut,tan_suat:Math.min(7,Math.ceil(lich.length*7/ngay)),
    co:uniq(muscles),dung_cu:uniq(tools),nhom:txt(r.nhom),mo_ta:txt(r.mo_ta),dia_diem:allowed(r.dia_diem,['Tại nhà','Phòng gym','Ngoài trời']),
    anh:media(r.anh),nguon:arr(r.nguon,1,40).map(s=>txt(s,2048))});
 }else{
   const tags='easy walk move balance legs upper core cardio full light'.split(' ');
   const links=uniq(arr(r.links,0,8).map(v=>validId('p',v)));
   for(const v of links)check(ids.p.includes(v)||library.has(v),'Không tìm thấy lộ trình.');
   const pattern=txt(r.pattern,180).split(' ').map(t=>allowed(t,tags)).join(' ');
   const accent=arr(txt(r.accent,80).split(' '),2,2).map(t=>allowed(t,ids.moves)).join(' ');
   Object.assign(out,{links,pattern,accent,mo_ta:txt(r.mo_ta),months:allowed(r.months,[1,2,3,6,9,12,18,24]),band:num(r.band,-1,4),
     cadence:allowed(r.cadence,[1,2,3,6]),phases:arr(r.phases,5,5).map(v=>allowed(v,['',...tags]))});
 }
 check(Buffer.byteLength(JSON.stringify(out))<=45000,'Nội dung quá lớn. Hãy rút ngắn liên kết hoặc chia lịch.');
 return out;
}
function authorize(uid,owner,active,op,target){
 check(active===true,'Chưa có quyền quản trị.',403);
 if(['users','disabled','admin'].includes(op))check(owner&&uid===owner,'Chỉ chủ quản trị được thực hiện.',403);
 if(['disabled','admin'].includes(op))check(typeof target==='string'&&target.length>0&&target.length<=128&&!target.includes('/')&&target!==uid&&target!==owner,'Không thể thay đổi tài khoản này.',403);
}
function metrics(users,plans,sessions,states,now=Date.now()){
 const month=t=>new Date(t+25200000).toISOString().slice(0,7);
 const inc=(map,k)=>map.set(k,(map.get(k)||0)+1);
 const months=new Date(now+25200000),signup={},monthly={};
 for(let i=5;i>=0;i--){const k=month(Date.UTC(months.getUTCFullYear(),months.getUTCMonth()-i,1));signup[k]=monthly[k]=0;}
 const count=(obj,t)=>{if(Number.isFinite(t)&&Math.abs(t)<8e15&&Object.hasOwn(obj,month(t)))obj[month(t)]++;};
 let completed=0,journeys=0;
 const p=new Map(),x=new Map(),top=m=>Object.fromEntries([...m].sort((a,b)=>b[1]-a[1]).slice(0,5));
 for(const u of users)count(signup,Date.parse(u.metadata.creationTime));
 for(const r of plans)if(typeof r.lo_trinh_mau_id==='string'&&/^[a-zA-Z0-9_-]{1,80}$/.test(r.lo_trinh_mau_id))inc(p,r.lo_trinh_mau_id);
 for(const r of sessions)if(r.hoan_thanh===true){
  completed++;count(monthly,r.hoan_thanh_luc?.toMillis?.());
  if(Array.isArray(r.bai_tap))for(const id of new Set(r.bai_tap.map(b=>b?.id)))if(typeof id==='string'&&/^[a-zA-Z0-9_-]{1,80}$/.test(id))inc(x,id);
 }
 for(const r of states){
  if(typeof r.ht3!=='string')continue;
  try{const j=JSON.parse(r.ht3);if(!j?.goal||!j.logs)continue;journeys++;
   for(const [day,log]of Object.entries(j.logs))if(log?.full===true){completed++;count(monthly,Date.parse(day+'T00:00:00+07:00'));}
  }catch{}
 }
 return {signup,monthly,users:users.length,disabled:users.filter(u=>u.disabled).length,completed,journeys,plans:top(p),exercises:top(x),
 scope:'6 tháng gần nhất theo giờ Việt Nam. Tổng gồm buổi cá nhân và buổi trọn vẹn trong hành trình hiện lưu. Mỗi nhóm dữ liệu Firestore đọc tối đa 2.000 bản ghi theo thứ tự tài liệu. Đã đọc '+[plans.length,sessions.length,states.length].join(' / ')+' (lịch, buổi, trạng thái).'+([plans,sessions,states].some(a=>a.length>=2000)?' Có thể chỉ là một phần dữ liệu.':'')};
}
module.exports={check,txt,prepare,authorize,metrics,validId,builtin,ids};

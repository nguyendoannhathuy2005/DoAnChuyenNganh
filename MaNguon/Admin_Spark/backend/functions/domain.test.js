'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const {authorize,prepare,metrics,ids}=require('./domain');
const exercise={id:'575',ten:'Bài mẫu',en:'Sample',do_kho:'Người mới',an:false,chinh:['Cơ chính'],phu:[],anh:ids.images.slice(0,2),buoc:['A','B'],nguon:'Nguồn',dung_cu:'Ghế',lan:5,giay:0,hiep:1,nghi:20,tho:'a',loi:'b',an_toan:'c',de:'d'};
test('Từ chối tài khoản thường, tự khóa và tự cấp quyền',()=>{
 for(const op of ['save','users','audit','publish'])assert.throws(()=>authorize('a','o',false,op));
 for(const op of ['admin','disabled','users'])assert.throws(()=>authorize('a','o',true,op,'b'));
 for(const op of ['admin','disabled'])assert.throws(()=>authorize('o','o',true,op,'o'));
 authorize('o','o',true,'admin','a');authorize('a','o',true,'save');
});
test('Kiểm tra hình, video, dữ liệu và trường ngoài danh sách',()=>{
 for(const patch of [{anh:[]},{video:'http://localhost/file.mp4'},{video:'https://invalid.example/file.mp4'},{giay:10},{nghi:-1},{ten:'  '}])assert.throws(()=>prepare('x','575',{...exercise,...patch}));
 assert.equal(prepare('x','575',{...exercise,privileged:true}).privileged,undefined);
});
test('Tính buổi, thời gian, dụng cụ và chặn liên kết hỏng',()=>{
 const d={id:'ht2_01',ten:'A',an:false,do_kho:'Người mới',ngay:14,phut:20,dia_diem:'Tại nhà',anh:ids.images[0],mo_ta:'A',nhom:'B',nguon:['C'],lich:[{ngay:1,bai:[{id:'575',hiep:2}]}]};
 const r=prepare('p',d.id,d,new Map([['575',exercise]]));assert.equal(r.tong_phut,20);assert.deepEqual(r.dung_cu,['Ghế']);
 d.lich.push(d.lich[0]);assert.throws(()=>prepare('p',d.id,d,new Map()));
 d.lich.pop();d.lich[0].bai[0].id='x_12345678901234567890';assert.throws(()=>prepare('p',d.id,d,new Map()));
});
test('Cấu hình hành trình và tần suất BMI',()=>{
 const d={id:'start',an:true,ten:'A',mo_ta:'B',months:6,band:2,phases:['easy','','','',''],pattern:'walk easy',accent:'march heel',cadence:2,links:['ht2_01']};
 assert.equal(prepare('j','start',d,new Map()).months,6);
 assert.throws(()=>prepare('j','start',{...d,cadence:0},new Map()));
});
test('Thống kê tính trọn buổi, bỏ buổi dở và bài trùng, giờ Việt Nam',()=>{
 const t=Date.parse('2026-01-31T18:00:00Z');
 const r=metrics([{metadata:{creationTime:new Date(t).toUTCString()}}],[{lo_trinh_mau_id:'ht2_01'}],[{hoan_thanh:true,hoan_thanh_luc:{toMillis:()=>t},bai_tap:[{id:'25'},{id:'25'}]}],[{ht3:JSON.stringify({goal:'start',logs:{'2026-02-05':{full:true},'2026-02-06':{full:false}}})}],t);
 assert.equal(r.monthly['2026-02'],2);assert.equal(r.signup['2026-02'],1);assert.equal(r.exercises['25'],1);
});

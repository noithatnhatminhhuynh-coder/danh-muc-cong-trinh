-- 23/12/2026: cho chay lai cac viec xoa bi may con app thu muc 1.0 nhan nham ("Loai viec la: xoa")
update public.viec_thu_muc
   set tinh_trang = 'cho', loi = null, may = null
 where tinh_trang = 'loi' and loai = 'xoa' and loi like 'Loại việc lạ%';
select 'Cập nhật 04 xong' as ket_qua;

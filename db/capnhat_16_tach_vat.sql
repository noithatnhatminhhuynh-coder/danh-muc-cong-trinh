-- capnhat_16: DANH MUC tach Tong tien don hang (truoc VAT) / VAT / Tong cong nhu bang cong no.
-- Chi them 2 cot vao cuoi v_cong_trinh: tien_hang, tien_vat. gia_tri_hd (tong cong gom VAT) giu nguyen.
-- Khoan co quyet toan thi tinh theo quyet toan. Chay lai nhieu lan khong sao.
create or replace view public.v_cong_trinh as
select c.ma, c.ten_ngan, c.doi_tac, c.trang_thai, c.ngay_tao, c.khach_hang, c.dien_thoai, c.dia_chi,
  c.han_ban_giao, c.phu_trach, c.ghi_chu, c.cau_truc, c.ngay_hoan_thanh, c.duong_dan_cu, c.dung_luong_mb,
  c.thu_muc, c.cap_nhat_luc, c.cap_nhat_boi,
  c.ma || '_' || c.doi_tac || '_' || c.ten_ngan as ten_thu_muc,
  coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)) as duong_dan,
  d.ten as ten_doi_tac,
  t.da_xong, t.thu_tu as thu_tu_tt,
  dh.gia_tri_hd, dh.da_thu, dh.con_lai,
  (select count(*) from viec_thu_muc v where v.ma = c.ma and v.tinh_trang in ('cho','dang_lam')) as viec_cho,
  (select v.loi from viec_thu_muc v where v.ma = c.ma and v.tinh_trang = 'loi' order by v.id desc limit 1) as loi_thu_muc,
  dh.tien_hang, dh.tien_vat
from cong_trinh c
join doi_tac d on d.ma = c.doi_tac
join trang_thai t on t.ten = c.trang_thai
left join (
  select ma_ct, nullif(sum(tong_cong),0) as gia_tri_hd, nullif(sum(da_thu),0) as da_thu,
         case when sum(tong_cong) is null then null else sum(con_phai_thu) end as con_lai,
         nullif(sum(tong_cong - tien_vat),0) as tien_hang,
         case when coalesce(sum(tong_cong),0) = 0 then null else sum(tien_vat) filter (where tong_cong is not null) end as tien_vat
  from v_don_hang group by ma_ct
) dh on dh.ma_ct = c.ma;
alter view public.v_cong_trinh set (security_invoker = true);

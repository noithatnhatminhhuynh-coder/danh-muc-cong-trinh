-- 28/12/2026: CHI DOC. Dem so cong trinh lech thu muc (chi so dem). Chay bang quyen he thong nen khong qua kiem tra quan ly.
with c as (
  select c.ma, coalesce(c.thu_muc, public.thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)) as dm, c.trang_thai
  from public.cong_trinh c
), g as (
  select c.ma, count(*) as n, bool_or(v.duong_dan = c.dm) as dung, bool_or(v.trang_thai <> c.trang_thai) as khac_tt
  from c join public.v_thu_muc_that v on v.ma = c.ma group by c.ma
)
select json_build_object(
  'co_thu_muc', (select count(*) from g),
  'khong_thay_thu_muc', (select count(*) from public.cong_trinh) - (select count(*) from g),
  'hai_noi', (select count(*) from g where n > 1),
  'lech_trang_thai', (select count(*) from g where n = 1 and not dung and khac_tt),
  'lech_ten_cho', (select count(*) from g where n = 1 and not dung and not khac_tt)
) as ket_qua;

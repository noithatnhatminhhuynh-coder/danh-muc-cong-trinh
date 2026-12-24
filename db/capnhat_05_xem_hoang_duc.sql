-- 25/12/2026: CHI DOC, chi in ma va so dem (log Actions cong khai: khong in ten/khach/duong dan).
select json_build_object(
  'max2026', (select max(ma) from cong_trinh where ma like '2026-%'),
  'ma2026_tu085', (select string_agg(ma, ',' order by ma) from cong_trinh where ma like '2026-%' and ma >= '2026-085'),
  'max2025', (select max(ma) from cong_trinh where ma like '2025-%'),
  'co', (select string_agg(m||'='||(select count(*) from cong_trinh where ma=m)||'/dh'||(select count(*) from don_hang where ma_ct=m)||'/tt'||coalesce((select left(trang_thai,3) from cong_trinh where ma=m),'-'), ',')
         from unnest(array['2021-011','2023-045','2023-046','2025-013','2025-020','2025-063']) m),
  'viec_chua_xong', (select count(*) from viec_thu_muc where tinh_trang in ('cho','dang_lam','loi'))
) as ket_qua;

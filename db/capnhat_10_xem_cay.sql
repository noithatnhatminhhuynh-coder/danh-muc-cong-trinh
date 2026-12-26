-- 26/12/2026: CHI DOC. Kiem tra app thu muc da len 1.2 va gui cay chua (chi so dem, phien ban).
select json_build_object(
  'cay', (select count(*) from public.cay_thu_muc),
  'phien_ban_may', (select string_agg(coalesce(phien_ban,'?') || ' ' || to_char(lan_cuoi at time zone 'Asia/Ho_Chi_Minh','HH24:MI'), ', ') from public.may_thu_muc),
  'cay_luc', (select left(gia_tri, 16) from public.cai_dat where khoa = 'cay_cap_nhat')
) as ket_qua;

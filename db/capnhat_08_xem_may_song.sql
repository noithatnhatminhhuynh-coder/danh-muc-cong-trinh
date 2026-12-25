-- 25/12/2026: CHI DOC. Sau khi doi tai khoan may sang vai tro 'may': app thu muc con bao song khong (chi in so dem).
select json_build_object(
  'may_bao_song_3_phut', (select count(*) from public.may_thu_muc where lan_cuoi > now() - interval '3 minutes'),
  'tong_may', (select count(*) from public.may_thu_muc)
) as ket_qua;

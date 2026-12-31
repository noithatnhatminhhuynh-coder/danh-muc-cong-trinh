-- 31/12/2026: ds_lech_thu_muc chay ~0,9 giay moi lan web tai lai (vai_tro_toi() bi goi tung dong,
-- regexp_match chay 376 x 376 lan). Viet lai: kiem quyen 1 lan, tach ma thu muc 1 lan roi join bang ma.
-- Ket qua tra ve giu nguyen nhu ban cu. Chi quan ly goi duoc.
create or replace function public.ds_lech_thu_muc()
returns table(ma text, ten_ngan text, trang_thai text, thu_muc_dm text, thu_muc_that text, trang_thai_that text, so_noi integer, ds_noi text)
language plpgsql stable security definer set search_path to 'public' as $f$
declare v_luc timestamptz;
begin
  if coalesce(vai_tro_toi(), '') <> 'quan_ly' then return; end if;
  select coalesce((select gia_tri::timestamptz from cai_dat where khoa = 'cay_luc'), '-infinity'::timestamptz) into v_luc;
  return query
  with tm as materialized (
    select (regexp_match(k.ten, '^([0-9]{4}-[0-9]{3,})_'))[1] as ma_tm, k.duong_dan, t.ten as tt
    from cay_thu_muc k join trang_thai t on t.thu_muc = split_part(k.duong_dan, '\', 1)
    where k.ten ~ '^[0-9]{4}-[0-9]{3,}_'
      and (k.cha = t.thu_muc or (k.cap = 3 and split_part(k.cha, '\', 1) = t.thu_muc and k.cha ~ '\\[0-9]{4}$'))
  ),
  bo as materialized (
    select distinct w.ma from viec_thu_muc w where w.tinh_trang in ('cho','dang_lam','loi') or w.xong_luc > v_luc
  ),
  c as materialized (
    select c.ma, c.ten_ngan, c.trang_thai, coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)) as dm
    from cong_trinh c where not exists (select 1 from bo where bo.ma = c.ma)
  ),
  g as (
    select c.ma, c.ten_ngan, c.trang_thai, c.dm,
           min(tm.duong_dan) as that, min(tm.tt) as tt_that, count(*)::int as n,
           string_agg(tm.duong_dan, ' | ' order by tm.duong_dan) as ds, bool_or(tm.duong_dan = c.dm) as dung
    from c join tm on tm.ma_tm = c.ma
    group by c.ma, c.ten_ngan, c.trang_thai, c.dm
  )
  select g.ma, g.ten_ngan, g.trang_thai, g.dm, g.that, g.tt_that, g.n, g.ds from g where g.n > 1 or not g.dung order by g.ma;
end $f$;
revoke all on function public.ds_lech_thu_muc() from anon, public;
grant execute on function public.ds_lech_thu_muc() to authenticated;

select json_build_object('ham', 'ds_lech_thu_muc', 'xong', true) as ket_qua;

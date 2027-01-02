-- 02/01/2027: ban sao hang tuan cua trang TINH GIA (co von, loi). KHONG dua vao file tren OneDrive, chi giu trong Supabase,
-- chi quan ly doc duoc. Chup cung luc may xuong bao sao luu xong; giu 5 ban moi nhat.
create table if not exists public.sao_luu_rieng (
  luc     timestamptz primary key default now(),
  du_lieu jsonb not null
);
alter table public.sao_luu_rieng enable row level security;
drop policy if exists ql on public.sao_luu_rieng;
create policy ql on public.sao_luu_rieng for select to authenticated using (vai_tro_toi() = 'quan_ly');
revoke all on public.sao_luu_rieng from anon, authenticated;
grant select on public.sao_luu_rieng to authenticated;

create or replace function public.chup_sao_luu_rieng() returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into sao_luu_rieng(luc, du_lieu) values (clock_timestamp(), jsonb_build_object(
    'tinh_gia',      (select coalesce(jsonb_agg(to_jsonb(x)), '[]') from tinh_gia x),
    'tinh_gia_hinh', (select coalesce(jsonb_agg(to_jsonb(x)), '[]') from tinh_gia_hinh x),
    'gia_vat_tu',    (select coalesce(jsonb_agg(to_jsonb(x)), '[]') from gia_vat_tu x),
    'tinh_gia_dt',   (select coalesce(jsonb_agg(to_jsonb(x)), '[]') from tinh_gia_dt x)));
  delete from sao_luu_rieng where luc not in (select luc from sao_luu_rieng order by luc desc limit 5);
end $$;
revoke all on function public.chup_sao_luu_rieng() from public, anon, authenticated;

create or replace function public.bao_sao_luu(p_may text, p_file text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if vai_tro_toi() not in ('quan_ly', 'may') then raise exception 'Bạn không có quyền'; end if;
  if p_may is distinct from (select gia_tri from cai_dat where khoa = 'may_sao_luu') then
    raise exception 'Máy này không được giao sao lưu'; end if;
  perform chup_sao_luu_rieng();
  insert into cai_dat(khoa, gia_tri) values ('sao_luu_luc', now()::text), ('sao_luu_file', left(p_file, 200))
  on conflict (khoa) do update set gia_tri = excluded.gia_tri;
end $$;
select chup_sao_luu_rieng();
select 'xong' as ket_qua;

-- 26/12/2026: cay thu muc cua thu muc goc (Attachments) cho trang "THU MUC" tren app web.
-- App thu muc tren may quet cay thu muc (chi ten thu muc + so file) va gui len bang nay.
create table if not exists public.cay_thu_muc (
  duong_dan text primary key,          -- duong dan tuong doi tu thu muc goc, vd 03_DA HOAN THANH\2025
  ten       text not null,
  cha       text not null default '',  -- '' = nam ngay o thu muc goc
  cap       int  not null,
  so_file   int  not null default 0
);
create index if not exists cay_thu_muc_cha on public.cay_thu_muc(cha);
alter table public.cay_thu_muc enable row level security;
drop policy if exists doc on public.cay_thu_muc;
create policy doc on public.cay_thu_muc for select to authenticated using (vai_tro_toi() <> 'khong');
grant select on public.cay_thu_muc to authenticated;
revoke all on public.cay_thu_muc from anon;

-- App thu muc gui ca cay: p_ds = [{"d":"duong\\dan","f":so_file}, ...]; thay toan bo bang trong 1 giao dich
create or replace function public.nap_cay(p_may text, p_ds jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu','may') then raise exception 'Bạn không có quyền'; end if;
  if jsonb_typeof(p_ds) <> 'array' or jsonb_array_length(p_ds) = 0 then raise exception 'Cây thư mục trống'; end if;
  delete from cay_thu_muc where true;
  insert into cay_thu_muc(duong_dan, ten, cha, cap, so_file)
  select x.d,
         regexp_replace(x.d, '^.*\\', ''),
         coalesce(substring(x.d from '^(.*)\\[^\\]*$'), ''),
         length(x.d) - length(replace(x.d, '\', '')) + 1,
         coalesce(x.f, 0)
  from jsonb_to_recordset(p_ds) as x(d text, f int)
  where x.d is not null and x.d <> '' and x.d !~ '(^|\\)\.\.(\\|$)'
  on conflict (duong_dan) do nothing;
  get diagnostics n = row_count;
  insert into cai_dat(khoa, gia_tri) values ('cay_cap_nhat', to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY HH24:MI') || ' · ' || p_may)
  on conflict (khoa) do update set gia_tri = excluded.gia_tri;
  return n;
end $$;
revoke execute on function public.nap_cay(text, jsonb) from anon, public;
grant execute on function public.nap_cay(text, jsonb) to authenticated;

select json_build_object('bang', (select count(*) from public.cay_thu_muc)) as ket_qua;

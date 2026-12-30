-- 31/12/2026: trang BANG GIA: tung mon da bao theo doi tac, nap tu file bang tinh gia Excel chung.
-- Chi quan ly doc va sua. Chi luu gia BAO, khong luu gia von. File nay khong chua ten khach, ten cong trinh hay so tien.
create table if not exists public.bang_gia (
  id         bigint generated always as identity primary key,
  doi_tac    text not null,
  dong       int  not null,          -- dong trong file Excel
  ma_ct      text,                   -- ma du an ghi trong file; co the la ma tam CU-..
  cong_trinh text,
  phong      text,
  ten        text not null,
  mo_ta      text,
  kich_thuoc text,
  dvt        text,
  khoi_luong numeric,
  don_gia    numeric,
  thanh_tien numeric,
  bo         boolean not null default false
);
create index if not exists bang_gia_dt on public.bang_gia(doi_tac, dong);
create index if not exists bang_gia_ct on public.bang_gia(ma_ct);
alter table public.bang_gia enable row level security;
drop policy if exists ql on public.bang_gia;
create policy ql on public.bang_gia for select to authenticated using (vai_tro_toi() = 'quan_ly');
grant select on public.bang_gia to authenticated;
revoke insert, update, delete on public.bang_gia from authenticated;
revoke all on public.bang_gia from anon;

create table if not exists public.bang_gia_file (
  doi_tac text primary key, ten_file text, so_mon int not null, luc timestamptz not null default now(), ai text
);
alter table public.bang_gia_file enable row level security;
drop policy if exists ql on public.bang_gia_file;
create policy ql on public.bang_gia_file for select to authenticated using (vai_tro_toi() = 'quan_ly');
grant select on public.bang_gia_file to authenticated;
revoke insert, update, delete on public.bang_gia_file from authenticated;
revoke all on public.bang_gia_file from anon;

-- Nap 1 file: thay toan bo mon cua doi tac do, trong 1 lan
create or replace function public.nap_bang_gia(p_doi_tac text, p_dong jsonb, p_file text default null)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if vai_tro_toi() is distinct from 'quan_ly' then raise exception 'Chỉ quản lý nạp được bảng giá'; end if;
  if not exists (select 1 from doi_tac where ma = p_doi_tac) then raise exception 'Không có đối tác %', p_doi_tac; end if;
  if p_dong is null or jsonb_typeof(p_dong) <> 'array' or jsonb_array_length(p_dong) not between 1 and 5000 then raise exception 'Danh sách món trống hoặc quá dài'; end if;
  perform pg_advisory_xact_lock(hashtext('nap_bang_gia'));
  delete from bang_gia where doi_tac = p_doi_tac;
  insert into bang_gia(doi_tac, dong, ma_ct, cong_trinh, phong, ten, mo_ta, kich_thuoc, dvt, khoi_luong, don_gia, thanh_tien, bo)
  select p_doi_tac, x.dong, nullif(trim(x.ma_ct),''), x.cong_trinh, x.phong, coalesce(nullif(trim(x.ten),''),'(không tên)'), x.mo_ta, x.kich_thuoc, x.dvt, x.khoi_luong, x.don_gia, x.thanh_tien, coalesce(x.bo,false)
  from jsonb_array_elements(p_dong) t(v),
    jsonb_to_record(t.v) x(dong int, ma_ct text, cong_trinh text, phong text, ten text, mo_ta text, kich_thuoc text, dvt text, khoi_luong numeric, don_gia numeric, thanh_tien numeric, bo boolean);
  get diagnostics n = row_count;
  insert into bang_gia_file(doi_tac, ten_file, so_mon, luc, ai) values (p_doi_tac, p_file, n, now(), ten_toi())
  on conflict (doi_tac) do update set ten_file = excluded.ten_file, so_mon = excluded.so_mon, luc = excluded.luc, ai = excluded.ai;
  perform nk_ghi(null, 'tien', 'Nạp bảng giá ' || p_doi_tac, n || ' món' || coalesce(' · ' || p_file, ''), true);
  return n;
end $$;
revoke execute on function public.nap_bang_gia(text, jsonb, text) from anon, public;
grant execute on function public.nap_bang_gia(text, jsonb, text) to authenticated;

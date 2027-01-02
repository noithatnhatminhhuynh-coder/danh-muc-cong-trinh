-- 02/01/2027: trang PHAI TRA: no tien vat tu theo cua hang (nap tu Excel), cong tho theo thang, khoan tra theo dot.
-- Quan ly doc va sua; tai khoan may noi bo chi xem. File nay khong chua ten cua hang hay so tien.
create table if not exists public.phai_tra_ncc (
  ten  text primary key,
  trang text,                    -- trang Excel da tinh vao no cu
  dong  int not null default 0   -- phieu o trang do, bat dau tu dong nay tro len, da nam trong no cu: khong nap lai
);
create table if not exists public.phai_tra (
  id          bigint generated always as identity primary key,
  nhom        text not null check (nhom in ('vat_tu','tho','dot')),
  doi_tuong   text not null,     -- cua hang / 'Công thợ' / nguoi nhan
  noi_dung    text,
  ngay        date,              -- cong tho: ngay dau thang
  so_tien     numeric not null check (so_tien <> 0),
  ma_ct       text references public.cong_trinh(ma) on update cascade on delete set null,
  excel_trang text,
  excel_dong  int,
  ten_file    text,
  tao_luc     timestamptz not null default now(),
  tao_boi     text default ten_toi()
);
create index if not exists phai_tra_dt on public.phai_tra(nhom, doi_tuong);
create table if not exists public.tra_tien (
  id          bigint generated always as identity primary key,
  nhom        text not null check (nhom in ('vat_tu','tho','dot')),
  doi_tuong   text not null,
  phai_tra_id bigint references public.phai_tra(id) on delete cascade,
  ngay        date,
  so_tien     numeric not null check (so_tien > 0),
  hinh_thuc   text,
  ghi_chu     text,
  tao_luc     timestamptz not null default now(),
  tao_boi     text default ten_toi(),
  -- vat tu: tra vao no chung cua cua hang; cong tho, theo dot: tra cho dung khoan
  constraint tra_tien_dung_khoan check ((nhom = 'vat_tu') = (phai_tra_id is null))
);
create index if not exists tra_tien_khoan on public.tra_tien(phai_tra_id);

do $$
declare t text;
begin
  foreach t in array array['phai_tra_ncc','phai_tra','tra_tien'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists ql on public.%I', t);
    execute format('create policy ql on public.%I for all to authenticated using (vai_tro_toi() = %L) with check (vai_tro_toi() = %L)', t, 'quan_ly', 'quan_ly');
    execute format('drop policy if exists may_doc on public.%I', t);
    execute format('create policy may_doc on public.%I for select to authenticated using (vai_tro_toi() = %L)', t, 'may');
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;

-- Lich su. Phieu nap tu Excel chi ghi 1 dong chung trong nap_phai_tra
create or replace function public.nk_phai_tra() returns trigger
language plpgsql security definer set search_path = public as $$
declare r phai_tra := case when tg_op = 'DELETE' then old else new end;
begin
  if r.excel_trang is not null then return null; end if;
  if tg_op = 'UPDATE' and (old.doi_tuong, old.noi_dung, old.ngay, old.so_tien, old.ma_ct) is not distinct from (new.doi_tuong, new.noi_dung, new.ngay, new.so_tien, new.ma_ct) then return null; end if;
  perform nk_ghi(r.ma_ct, 'tien', case tg_op when 'INSERT' then 'Thêm khoản phải trả' when 'DELETE' then 'Xoá khoản phải trả' else 'Sửa khoản phải trả' end,
    concat_ws(' · ', r.doi_tuong, r.noi_dung, nk_tien(r.so_tien), case when tg_op = 'UPDATE' and old.so_tien <> new.so_tien then 'trước: ' || nk_tien(old.so_tien) end), true);
  return null;
end $$;
drop trigger if exists tr_nk_phai_tra on public.phai_tra;
create trigger tr_nk_phai_tra after insert or update or delete on public.phai_tra for each row execute function nk_phai_tra();

create or replace function public.nk_tra_tien() returns trigger
language plpgsql security definer set search_path = public as $$
declare r tra_tien := case when tg_op = 'DELETE' then old else new end;
begin
  perform nk_ghi((select ma_ct from phai_tra where id = r.phai_tra_id), 'tien', case tg_op when 'INSERT' then 'Trả tiền' when 'DELETE' then 'Xoá lần trả tiền' else 'Sửa lần trả tiền' end,
    concat_ws(' · ', r.doi_tuong, nk_tien(r.so_tien), to_char(r.ngay, 'DD/MM/YYYY'), r.hinh_thuc, r.ghi_chu, case when tg_op = 'UPDATE' and old.so_tien <> new.so_tien then 'trước: ' || nk_tien(old.so_tien) end), true);
  return null;
end $$;
drop trigger if exists tr_nk_tra_tien on public.tra_tien;
create trigger tr_nk_tra_tien after insert or update or delete on public.tra_tien for each row execute function nk_tra_tien();
revoke execute on function public.nk_phai_tra(), public.nk_tra_tien() from anon, public, authenticated;

-- Nap 1 cua hang: chi thay phieu cua cac trang Excel co trong file vua chon; trang nam cu va khoan go tay giu nguyen
create or replace function public.nap_phai_tra(p_doi_tuong text, p_trang text[], p_dong jsonb, p_file text default null)
returns int language plpgsql security definer set search_path = public as $$
declare n int; v_ten text := nullif(trim(p_doi_tuong), ''); v_tong numeric;
begin
  if vai_tro_toi() is distinct from 'quan_ly' then raise exception 'Chỉ quản lý nạp được'; end if;
  if v_ten is null or coalesce(array_length(p_trang, 1), 0) = 0 then raise exception 'Thiếu tên cửa hàng hoặc trang Excel'; end if;
  if p_dong is null or jsonb_typeof(p_dong) <> 'array' or jsonb_array_length(p_dong) > 3000 then raise exception 'Danh sách phiếu không hợp lệ'; end if;
  perform pg_advisory_xact_lock(hashtext('nap_phai_tra'));
  insert into phai_tra_ncc(ten) values (v_ten) on conflict do nothing;
  delete from phai_tra where nhom = 'vat_tu' and doi_tuong = v_ten and excel_trang = any(p_trang);
  insert into phai_tra(nhom, doi_tuong, noi_dung, ngay, so_tien, excel_trang, excel_dong, ten_file)
  select 'vat_tu', v_ten, x.noi_dung, x.ngay, x.so_tien, x.trang, x.dong, p_file
  from jsonb_to_recordset(p_dong) x(trang text, dong int, ngay date, noi_dung text, so_tien numeric)
  where x.trang = any(p_trang) and x.so_tien <> 0;
  get diagnostics n = row_count;
  select coalesce(sum(so_tien), 0) into v_tong from phai_tra where nhom = 'vat_tu' and doi_tuong = v_ten and excel_trang = any(p_trang);
  perform nk_ghi(null, 'tien', 'Nạp phiếu mua ' || v_ten, concat_ws(' · ', n || ' phiếu', nk_tien(v_tong), p_file), true);
  return n;
end $$;
revoke execute on function public.nap_phai_tra(text, text[], jsonb, text) from anon, public;
grant execute on function public.nap_phai_tra(text, text[], jsonb, text) to authenticated;

-- sao luu hang tuan: them 3 bang moi vao ham dang chay, phan con lai giu nguyen
do $$
declare v text := pg_get_functiondef('public.sao_luu()'::regprocedure);
begin
  if position('''phai_tra''' in v) = 0 then
    v := replace(v, '''cong_no_cho'',', '''cong_no_cho'',''phai_tra_ncc'',''phai_tra'',''tra_tien'',');
    if position('''phai_tra''' in v) = 0 then raise exception 'Khong them duoc bang vao sao_luu'; end if;
    execute v;
  end if;
end $$;
notify pgrst, 'reload schema';
select json_build_object('bang_moi', (select count(*) from pg_tables where schemaname = 'public' and tablename in ('phai_tra_ncc','phai_tra','tra_tien'))) as ket_qua;

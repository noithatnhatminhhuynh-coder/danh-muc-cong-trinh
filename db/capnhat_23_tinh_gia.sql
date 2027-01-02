-- 02/01/2027: trang TINH GIA (lam thu cho doi tac PA). Co gia von va loi nen CHI quan ly doc va sua,
-- tai khoan may noi bo khong doc duoc. Chot gia 1 cong trinh thi phan gia BAO moi chep sang bang_gia.
-- File nay khong chua gia vat tu, % loi hay ten cong trinh.
create table if not exists public.tinh_gia (
  id      bigint generated always as identity primary key,
  ma_ct   text not null,
  doi_tac text not null,
  thu_tu  numeric not null default 0,
  du_lieu jsonb not null default '{}',   -- cac o go tay; o khong co thi web tu tinh
  khoa    jsonb,                         -- gia vat tu va % loi luc chot, de sau nay doi gia khong lam doi mon da chot
  chot    boolean not null default false,
  phien   int not null default 1,        -- tang moi lan sua, de 2 may khong de len nhau
  sua_luc timestamptz not null default now()
);
create index if not exists tinh_gia_ct on public.tinh_gia(ma_ct, thu_tu);

create table if not exists public.tinh_gia_hinh (
  mon bigint primary key references public.tinh_gia(id) on delete cascade,
  anh text not null check (length(anh) < 1500000 and anh like 'data:image/%')
);

create table if not exists public.gia_vat_tu (
  id      bigint generated always as identity primary key,
  nhom    text not null check (nhom in ('van','acrylic','hau','ban_le','ray','tay_nam','khoa')),
  ten     text not null check (trim(ten) <> ''),
  gia     numeric,
  ghi_chu text,
  sua_luc timestamptz not null default now(),
  unique (nhom, ten)
);

create table if not exists public.tinh_gia_dt (doi_tac text primary key, loi numeric not null default 0 check (loi >= 0 and loi < 10));

do $$
declare t text;
begin
  foreach t in array array['tinh_gia','tinh_gia_hinh','gia_vat_tu','tinh_gia_dt'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists ql on public.%I', t);
    execute format('create policy ql on public.%I for all to authenticated using (vai_tro_toi() = %L) with check (vai_tro_toi() = %L)', t, 'quan_ly', 'quan_ly');
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- Mon da chot thi khong sua, khong xoa; chi doi duoc qua chot_tinh_gia
create or replace function public.tinh_gia_truoc() returns trigger language plpgsql set search_path = public as $$
begin
  if coalesce(current_setting('nm.chot', true), '') <> '1' then
    if tg_op = 'INSERT' then
      if new.chot or exists (select 1 from tinh_gia where ma_ct = new.ma_ct and chot) then raise exception 'Công trình này đã chốt giá. Bấm Mở chốt trước khi thêm món.'; end if;
    elsif old.chot then raise exception 'Món này đã chốt giá. Bấm Mở chốt rồi mới sửa.';
    elsif tg_op = 'UPDATE' and new.chot then raise exception 'Chốt giá phải bấm nút Chốt giá.'; end if;
  end if;
  if tg_op = 'DELETE' then return old; end if;
  if tg_op = 'UPDATE' then new.phien := old.phien + 1; end if;
  new.sua_luc := now(); return new;
end $$;
drop trigger if exists truoc on public.tinh_gia;
create trigger truoc before insert or update or delete on public.tinh_gia for each row execute function public.tinh_gia_truoc();

create or replace function public.tinh_gia_hinh_truoc() returns trigger language plpgsql set search_path = public as $$
begin
  if exists (select 1 from tinh_gia where id = coalesce(new.mon, old.mon) and chot) then raise exception 'Món này đã chốt giá. Bấm Mở chốt rồi mới sửa.'; end if;
  if tg_op = 'DELETE' then return old; end if; return new;
end $$;
drop trigger if exists truoc on public.tinh_gia_hinh;
create trigger truoc before insert or update or delete on public.tinh_gia_hinh for each row execute function public.tinh_gia_hinh_truoc();

-- bang_gia: phan biet mon nap tu Excel voi mon chot tren web, nap Excel khong xoa mon cua web
alter table public.bang_gia add column if not exists nguon text not null default 'excel';

create or replace function public.nap_bang_gia(p_doi_tac text, p_dong jsonb, p_file text default null)
returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if vai_tro_toi() is distinct from 'quan_ly' then raise exception 'Chỉ quản lý nạp được bảng giá'; end if;
  if not exists (select 1 from doi_tac where ma = p_doi_tac) then raise exception 'Không có đối tác %', p_doi_tac; end if;
  if p_dong is null or jsonb_typeof(p_dong) <> 'array' or jsonb_array_length(p_dong) not between 1 and 5000 then raise exception 'Danh sách món trống hoặc quá dài'; end if;
  perform pg_advisory_xact_lock(hashtext('nap_bang_gia'));
  delete from bang_gia where doi_tac = p_doi_tac and nguon = 'excel';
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

-- Chot / mo chot ca cong trinh. p_dong: [{id, phien, khoa, phong, ten, mo_ta, kich_thuoc, dvt, khoi_luong, don_gia, thanh_tien}]
create or replace function public.chot_tinh_gia(p_ma text, p_chot boolean, p_dong jsonb default '[]')
returns int language plpgsql security definer set search_path = public as $$
declare n int; co int; v_dt text; v_ten text; v_tong numeric;
begin
  if vai_tro_toi() is distinct from 'quan_ly' then raise exception 'Chỉ quản lý chốt được giá'; end if;
  perform pg_advisory_xact_lock(hashtext('tinh_gia:' || p_ma));
  select doi_tac, ten_ngan into v_dt, v_ten from cong_trinh where ma = p_ma;
  if v_dt is null then raise exception 'Không có công trình %', p_ma; end if;
  perform set_config('nm.chot', '1', true);
  if p_chot then
    if p_dong is null or jsonb_typeof(p_dong) <> 'array' or jsonb_array_length(p_dong) not between 1 and 2000 then raise exception 'Chưa có món nào để chốt'; end if;
    select count(*) into co from tinh_gia where ma_ct = p_ma;
    update tinh_gia g set chot = true, khoa = x.khoa
      from jsonb_to_recordset(p_dong) x(id bigint, phien int, khoa jsonb)
      where g.id = x.id and g.ma_ct = p_ma and g.phien = x.phien and not g.chot;
    get diagnostics n = row_count;
    if n <> co or n <> jsonb_array_length(p_dong) then raise exception 'Máy khác vừa sửa công trình này. Tải lại trang rồi chốt lại.'; end if;
    delete from bang_gia where ma_ct = p_ma and nguon = 'web';
    insert into bang_gia(doi_tac, dong, ma_ct, cong_trinh, phong, ten, mo_ta, kich_thuoc, dvt, khoi_luong, don_gia, thanh_tien, bo, nguon)
    select v_dt, (row_number() over (order by g.thu_tu, g.id))::int, p_ma, v_ten, x.phong, coalesce(nullif(trim(x.ten),''),'(không tên)'), x.mo_ta, x.kich_thuoc, x.dvt, x.khoi_luong, x.don_gia, x.thanh_tien, false, 'web'
    from jsonb_to_recordset(p_dong) x(id bigint, phong text, ten text, mo_ta text, kich_thuoc text, dvt text, khoi_luong numeric, don_gia numeric, thanh_tien numeric)
      join tinh_gia g on g.id = x.id;
    select coalesce(sum(thanh_tien), 0) into v_tong from bang_gia where ma_ct = p_ma and nguon = 'web';
    perform nk_ghi(p_ma, 'tien', 'Chốt giá tính trên web', n || ' món · tổng giá báo ' || nk_tien(v_tong), true);
  else
    update tinh_gia set chot = false, khoa = null where ma_ct = p_ma and chot;
    get diagnostics n = row_count;
    delete from bang_gia where ma_ct = p_ma and nguon = 'web';
    if n > 0 then perform nk_ghi(p_ma, 'tien', 'Mở chốt giá tính trên web', n || ' món', true); end if;
  end if;
  perform set_config('nm.chot', '', true);
  return n;
end $$;
revoke execute on function public.chot_tinh_gia(text, boolean, jsonb) from anon, public;
grant execute on function public.chot_tinh_gia(text, boolean, jsonb) to authenticated;
revoke execute on function public.tinh_gia_truoc(), public.tinh_gia_hinh_truoc() from anon, public, authenticated;
select 'xong' as ket_qua;

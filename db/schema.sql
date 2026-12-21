-- =====================================================================
-- APP DANH MUC CONG TRINH - co so du lieu (Supabase / PostgreSQL)
-- Chay 1 lan trong Supabase > SQL Editor. Chay lai an toan (IF NOT EXISTS).
-- =====================================================================

-- ---------- 1. Danh muc cai dat (thay trang CAI DAT) ----------
create table if not exists cai_dat (
  khoa      text primary key,
  gia_tri   text not null
);
insert into cai_dat values
  ('moc_doi_chieu', '2026-12-31'),
  ('thu_muc_mau', '00_QUY TAC VA MAU')
on conflict do nothing;

create table if not exists trang_thai (
  ten         text primary key,          -- 'Báo giá - chờ chốt'
  thu_muc     text not null,             -- '01_BAO GIA - CHO CHOT'
  theo_nam    boolean not null default false,
  thu_tu      int not null,
  da_xong     boolean not null default false   -- Hoàn thành / Không làm: gom cuối, khoá dòng
);
insert into trang_thai values
  ('Báo giá - chờ chốt', '01_BAO GIA - CHO CHOT', false, 1, false),
  ('Đang làm',           '02_DANG THUC HIEN',     false, 2, false),
  ('Hoàn thành',         '03_DA HOAN THANH',      true,  3, true),
  ('Không làm',          '04_KHONG THUC HIEN',    true,  4, true)
on conflict do nothing;

create table if not exists doi_tac (
  ma      text primary key check (ma ~ '^[A-Z]{2}$'),
  ten     text not null,
  thu_tu  int not null default 100
);

create table if not exists mau_thu_muc (
  ten      text primary key,      -- '03_TINH GIA - BAO GIA'
  day_du   boolean not null default true,
  rut_gon  boolean not null default true,
  thu_tu   int not null
);
insert into mau_thu_muc values
  ('01_HIEN TRANG', true, true, 1), ('02_THIET KE', true, true, 2),
  ('03_TINH GIA - BAO GIA', true, true, 3), ('04_HOP DONG', true, false, 4),
  ('05_BAN VE SAN XUAT', true, true, 5), ('06_CNC', true, true, 6),
  ('07_THI CONG - HINH ANH', true, true, 7), ('08_QUYET TOAN - HOAN CONG', true, false, 8),
  ('09_NHA CUNG CAP - VAT TU', true, true, 9), ('_CU', true, true, 10)
on conflict do nothing;

-- ---------- 2. Nguoi dung va quyen ----------
-- vai_tro: 'quan_ly' (moi quyen, mo khoa dong da xong), 'nhap_lieu' (them/sua), 'xem' (chi xem)
create table if not exists nhan_vien (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  ten      text not null,
  vai_tro  text not null default 'xem' check (vai_tro in ('quan_ly','nhap_lieu','xem'))
);

create or replace function vai_tro_toi() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select vai_tro from nhan_vien where user_id = auth.uid()), 'khong');
$$;
create or replace function ten_toi() returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select ten from nhan_vien where user_id = auth.uid()), 'hệ thống');
$$;

-- ---------- 3. Cong trinh (thay bang DanhMuc) ----------
create table if not exists cong_trinh (
  ma             text primary key check (ma ~ '^[0-9]{4}-[0-9]{3,}$'),
  ten_ngan       text not null check (ten_ngan ~ '^[A-Z0-9]+(-[A-Z0-9]+)*$'),
  doi_tac        text not null references doi_tac(ma) on update cascade,
  trang_thai     text not null references trang_thai(ten) on update cascade,
  ngay_tao       date not null default current_date,
  khach_hang     text,
  dien_thoai     text,
  dia_chi        text,
  han_ban_giao   date,
  phu_trach      text,
  ghi_chu        text,
  cau_truc       text not null default 'Đầy đủ' check (cau_truc in ('Đầy đủ','Rút gọn')),
  ngay_hoan_thanh date,
  duong_dan_cu   text,
  dung_luong_mb  numeric,
  -- duong dan thu muc ho so THAT, tinh tu thu muc goc (moi may 1 goc khac nhau).
  -- App thu muc cap nhat cot nay sau khi tao/chuyen/doi ten xong.
  thu_muc        text,
  cap_nhat_luc   timestamptz not null default now(),
  cap_nhat_boi   text
);
create index if not exists cong_trinh_tt on cong_trinh(trang_thai);

-- Ten thu muc = Ma_XX_TEN-NGAN ; duong dan du kien theo trang thai (+ nam neu chia theo nam)
create or replace function thu_muc_du_kien(p_ma text, p_dt text, p_ten text, p_tt text)
returns text language sql stable as $$
  select t.thu_muc || '\' || case when t.theo_nam then left(p_ma,4) || '\' else '' end
         || p_ma || '_' || p_dt || '_' || p_ten
  from trang_thai t where t.ten = p_tt;
$$;

-- ---------- 4. Hang doi viec thu muc (app tren may nha / may xuong lam) ----------
create table if not exists viec_thu_muc (
  id          bigint generated always as identity primary key,
  ma          text not null references cong_trinh(ma) on update cascade on delete cascade,
  loai        text not null check (loai in ('tao','chuyen','doi_ten','bo_sung')),
  tu          text,              -- duong dan tuong doi hien tai (chuyen/doi_ten)
  den         text not null,     -- duong dan tuong doi dich
  thu_muc_con text[] not null default '{}',
  -- khi chuyen trang thai: chi doi trang thai SAU KHI chuyen thu muc thanh cong
  trang_thai_moi text,
  ten_ngan_moi   text,
  doi_tac_moi    text,
  tinh_trang  text not null default 'cho' check (tinh_trang in ('cho','dang_lam','xong','loi','huy')),
  loi         text,
  may         text,
  tao_luc     timestamptz not null default now(),
  tao_boi     text,
  xong_luc    timestamptz
);
create index if not exists viec_cho on viec_thu_muc(tinh_trang) where tinh_trang in ('cho','dang_lam');

-- ---------- 5. Don hang / thanh toan (dot 3, cong no) ----------
create table if not exists don_hang (
  ma_dh        text primary key,                 -- DH-001
  ma_ct        text references cong_trinh(ma) on update cascade,
  khach_hang   text,
  hang_muc     text,
  ngay_bat_dau date,
  ngay_ket_thuc date,
  gia_tri_truoc_vat numeric,
  vat          numeric,                          -- ty le, vd 0.08 = 8%
  tien_vat_nhap numeric,                         -- go thang tien VAT (de len ty le)
  muc_chac_chan text,
  ma_cu        text,
  ghi_chu      text,
  so_du_tai_moc numeric,
  da_doi_chieu boolean not null default false
);
create table if not exists thanh_toan (
  id        bigint generated always as identity primary key,
  ma_dh     text not null references don_hang(ma_dh) on update cascade on delete cascade,
  dot       int,
  noi_dung  text,
  ty_le_pt  numeric,
  phai_thu  numeric,
  han_thu   date,
  ngay_thu  date,
  da_thu    numeric,
  hinh_thuc text,
  ghi_chu   text
);

create or replace view v_don_hang as
with g as (
  select d.*, coalesce(d.tien_vat_nhap, round(coalesce(d.gia_tri_truoc_vat,0) * coalesce(d.vat,0))) as tien_vat
  from don_hang d
), h as (
  select g.*,
    case when g.gia_tri_truoc_vat is null then null else g.gia_tri_truoc_vat + g.tien_vat end as tong_cong,
    coalesce(t.da_thu,0) as da_thu, coalesce(t.thu_sau_moc,0) as thu_sau_moc
  from g left join (
  select ma_dh, sum(da_thu) as da_thu,
         sum(da_thu) filter (where ngay_thu > (select gia_tri::date from cai_dat where khoa='moc_doi_chieu')) as thu_sau_moc
  from thanh_toan group by ma_dh
) t using (ma_dh)
)
select h.*,
  case when h.tong_cong is null then null
       when h.so_du_tai_moc is not null then h.so_du_tai_moc - h.thu_sau_moc
       else h.tong_cong - h.da_thu end as con_phai_thu,
  case when h.tong_cong is null then 'Chưa có giá'
       when (case when h.so_du_tai_moc is not null then h.so_du_tai_moc - h.thu_sau_moc else h.tong_cong - h.da_thu end) <= 0 then 'Đã thu đủ'
       when h.da_thu = 0 then 'Chưa thu' else 'Còn nợ' end as tinh_trang
from h;

-- Danh muc day du (thay cac cot cong thuc cua DANH MUC)
create or replace view v_cong_trinh as
select c.*,
  c.ma || '_' || c.doi_tac || '_' || c.ten_ngan as ten_thu_muc,
  coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)) as duong_dan,
  d.ten as ten_doi_tac,
  t.da_xong, t.thu_tu as thu_tu_tt,
  dh.gia_tri_hd, dh.da_thu, dh.con_lai,
  (select count(*) from viec_thu_muc v where v.ma = c.ma and v.tinh_trang in ('cho','dang_lam')) as viec_cho,
  (select v.loi from viec_thu_muc v where v.ma = c.ma and v.tinh_trang = 'loi' order by v.id desc limit 1) as loi_thu_muc
from cong_trinh c
join doi_tac d on d.ma = c.doi_tac
join trang_thai t on t.ten = c.trang_thai
left join (
  select ma_ct, nullif(sum(tong_cong),0) as gia_tri_hd, nullif(sum(da_thu),0) as da_thu,
         case when sum(tong_cong) is null then null else sum(con_phai_thu) end as con_lai
  from v_don_hang group by ma_ct
) dh on dh.ma_ct = c.ma;

-- ---------- 6. Thao tac (thay macro) ----------
-- Tao cong trinh moi: cap ma NAM-SO tiep theo + xep viec tao thu muc
create or replace function tao_cong_trinh(
  p_ten text, p_doi_tac text, p_trang_thai text, p_cau_truc text,
  p_khach text default null, p_dien_thoai text default null, p_dia_chi text default null,
  p_phu_trach text default null, p_han date default null, p_gia_tri numeric default null)
returns text language plpgsql security definer set search_path = public as $$
declare v_nam text := to_char(current_date,'YYYY'); v_so int; v_ma text; v_ten text; v_dh text;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền tạo công trình'; end if;
  if p_trang_thai not in (select ten from trang_thai where not da_xong) then raise exception 'Trạng thái không hợp lệ'; end if;
  v_ten := ten_ngan_chuan(p_ten);
  if v_ten = '' then raise exception 'Tên ngắn trống'; end if;
  perform pg_advisory_xact_lock(hashtext('cap_ma'));
  select coalesce(max(substring(ma from 6)::int),0) + 1 into v_so
    from cong_trinh where ma like v_nam || '-%';
  v_ma := v_nam || '-' || lpad(v_so::text, 3, '0');
  insert into cong_trinh(ma, ten_ngan, doi_tac, trang_thai, cau_truc, khach_hang, dien_thoai, dia_chi, phu_trach, han_ban_giao, cap_nhat_boi)
  values (v_ma, v_ten, p_doi_tac, p_trang_thai, p_cau_truc, p_khach, p_dien_thoai, p_dia_chi, p_phu_trach, p_han, ten_toi());
  insert into viec_thu_muc(ma, loai, den, thu_muc_con, tao_boi)
  values (v_ma, 'tao', thu_muc_du_kien(v_ma, p_doi_tac, v_ten, p_trang_thai),
          array(select ten from mau_thu_muc where (case when p_cau_truc='Rút gọn' then rut_gon else day_du end) order by thu_tu),
          ten_toi());
  if p_gia_tri is not null and p_gia_tri > 0 then
    select 'DH-' || lpad((coalesce(max(substring(ma_dh from 4)::int),0)+1)::text, 3, '0') into v_dh from don_hang where ma_dh ~ '^DH-[0-9]+$';
    insert into don_hang(ma_dh, ma_ct, khach_hang, hang_muc, gia_tri_truoc_vat)
    values (v_dh, v_ma, p_khach, 'Hợp đồng chính', p_gia_tri);
  end if;
  return v_ma;
end $$;

-- Bo dau, viet hoa, noi bang gach: 'Vinhome Q9 anh Tân' -> 'VINHOME-Q9-ANH-TAN'
create extension if not exists unaccent with schema extensions;
create or replace function ten_ngan_chuan(s text) returns text language sql stable as $$
  select trim(both '-' from regexp_replace(upper(extensions.unaccent(replace(replace(coalesce(s,''),'đ','d'),'Đ','D'))), '[^A-Z0-9]+', '-', 'g'));
$$;

-- Chuyen trang thai: xep viec chuyen thu muc; trang thai chi doi khi app thu muc bao xong
create or replace function chuyen_trang_thai(p_ma text, p_moi text) returns bigint
language plpgsql security definer set search_path = public as $$
declare c cong_trinh; v_id bigint; v_xong boolean;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền'; end if;
  select * into c from cong_trinh where ma = p_ma for update;
  if not found then raise exception 'Không có công trình %', p_ma; end if;
  select da_xong into v_xong from trang_thai where ten = c.trang_thai;
  if v_xong and vai_tro_toi() <> 'quan_ly' then raise exception 'Công trình đã xong, cần quản lý mở khoá'; end if;
  if exists (select 1 from viec_thu_muc where ma = p_ma and tinh_trang in ('cho','dang_lam')) then
    raise exception 'Công trình đang chờ xử lý thư mục, đợi xong rồi làm tiếp'; end if;
  insert into viec_thu_muc(ma, loai, tu, den, trang_thai_moi, tao_boi)
  values (p_ma, 'chuyen', coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)),
          thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, p_moi), p_moi, ten_toi())
  returning id into v_id;
  return v_id;
end $$;

-- Sua ten ngan / doi tac: doi ten thu muc
create or replace function sua_ten_doi_tac(p_ma text, p_ten text, p_doi_tac text) returns bigint
language plpgsql security definer set search_path = public as $$
declare c cong_trinh; v_id bigint; v_ten text := ten_ngan_chuan(p_ten); v_xong boolean; v_tu text;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền'; end if;
  select * into c from cong_trinh where ma = p_ma for update;
  select da_xong into v_xong from trang_thai where ten = c.trang_thai;
  if v_xong and vai_tro_toi() <> 'quan_ly' then raise exception 'Công trình đã xong, cần quản lý'; end if;
  if exists (select 1 from viec_thu_muc where ma = p_ma and tinh_trang in ('cho','dang_lam')) then
    raise exception 'Công trình đang chờ xử lý thư mục'; end if;
  v_tu := coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai));
  insert into viec_thu_muc(ma, loai, tu, den, ten_ngan_moi, doi_tac_moi, tao_boi)
  values (p_ma, 'doi_ten', v_tu,
          regexp_replace(v_tu, '[^\\]*$', '') || p_ma || '_' || p_doi_tac || '_' || v_ten,
          v_ten, p_doi_tac, ten_toi())
  returning id into v_id;
  return v_id;
end $$;

-- Bo sung thu muc con con thieu (chuyen sang Day du)
create or replace function bo_sung_thu_muc(p_ma text) returns bigint
language plpgsql security definer set search_path = public as $$
declare c cong_trinh; v_id bigint;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền'; end if;
  select * into c from cong_trinh where ma = p_ma;
  insert into viec_thu_muc(ma, loai, den, thu_muc_con, tao_boi)
  values (p_ma, 'bo_sung', coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)),
          array(select ten from mau_thu_muc where day_du order by thu_tu), ten_toi())
  returning id into v_id;
  return v_id;
end $$;

-- App thu muc nhan 1 viec (khoa de 2 may khong lam trung)
create or replace function nhan_viec(p_may text) returns setof viec_thu_muc
language sql security definer set search_path = public as $$
  update viec_thu_muc set tinh_trang = 'dang_lam', may = p_may
  where id = (select id from viec_thu_muc
              where (tinh_trang = 'cho' or (tinh_trang = 'dang_lam' and may = p_may))
                and vai_tro_toi() in ('quan_ly','nhap_lieu')
              order by id limit 1 for update skip locked)
  returning *;
$$;

-- App thu muc bao ket qua
create or replace function bao_xong(p_id bigint, p_loi text default null) returns void
language plpgsql security definer set search_path = public as $$
declare v viec_thu_muc;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền'; end if;
  select * into v from viec_thu_muc where id = p_id for update;
  if v.tinh_trang <> 'dang_lam' then return; end if;
  if p_loi is not null then
    update viec_thu_muc set tinh_trang = 'loi', loi = p_loi, xong_luc = now() where id = p_id;
    return;
  end if;
  update viec_thu_muc set tinh_trang = 'xong', loi = null, xong_luc = now() where id = p_id;
  update cong_trinh set
    thu_muc = v.den,
    cau_truc = case when v.loai = 'bo_sung' then 'Đầy đủ' else cau_truc end,
    trang_thai = coalesce(v.trang_thai_moi, trang_thai),
    ngay_hoan_thanh = case when v.trang_thai_moi is null then ngay_hoan_thanh
                           when v.trang_thai_moi = 'Hoàn thành' then current_date else null end,
    ten_ngan = coalesce(v.ten_ngan_moi, ten_ngan),
    doi_tac  = coalesce(v.doi_tac_moi, doi_tac),
    cap_nhat_luc = now(), cap_nhat_boi = coalesce(v.tao_boi, cap_nhat_boi)
  where ma = v.ma;
end $$;

-- May dang chay app thu muc (de giao dien biet may nao dang bat)
create table if not exists may_thu_muc (
  may        text primary key,
  lan_cuoi   timestamptz not null default now(),
  phien_ban  text
);
create or replace function bao_song(p_may text, p_phien_ban text default null) returns void
language sql security definer set search_path = public as $$
  insert into may_thu_muc(may, lan_cuoi, phien_ban)
  select p_may, now(), p_phien_ban where vai_tro_toi() in ('quan_ly','nhap_lieu')
  on conflict (may) do update set lan_cuoi = now(), phien_ban = excluded.phien_ban;
$$;

-- Thu lai / huy viec loi
create or replace function thu_lai_viec(p_id bigint, p_huy boolean default false) returns void
language sql security definer set search_path = public as $$
  update viec_thu_muc set tinh_trang = case when p_huy then 'huy' else 'cho' end, loi = null, may = null
  where id = p_id and tinh_trang = 'loi' and vai_tro_toi() in ('quan_ly','nhap_lieu');
$$;

-- Thu muc cu khong tim thay: van hoan tat thao tac nhung khong dung den thu muc
create or replace function hoan_tat_khong_thu_muc(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền'; end if;
  update viec_thu_muc set tinh_trang = 'dang_lam', may = 'bỏ qua thư mục' where id = p_id and tinh_trang = 'loi';
  if found then perform bao_xong(p_id); end if;
end $$;

-- ---------- 7. Khoa dong da xong + ghi nguoi sua ----------
create or replace function kiem_tra_sua_ct() returns trigger language plpgsql as $$
declare v_xong boolean;
begin
  if current_user = 'authenticated' then
    select da_xong into v_xong from trang_thai where ten = old.trang_thai;
    if v_xong and vai_tro_toi() <> 'quan_ly' then
      raise exception 'Công trình % đã xong và bị khoá. Cần quản lý sửa.', old.ma; end if;
    -- cac cot gan voi thu muc chi doi qua thao tac (de thu muc luon khop)
    if new.ma <> old.ma or new.ten_ngan <> old.ten_ngan or new.doi_tac <> old.doi_tac
       or new.trang_thai <> old.trang_thai or new.thu_muc is distinct from old.thu_muc then
      raise exception 'Mã, tên ngắn, đối tác, trạng thái chỉ đổi bằng nút thao tác'; end if;
  end if;
  new.cap_nhat_luc := now();
  new.cap_nhat_boi := ten_toi();
  return new;
end $$;
drop trigger if exists tr_sua_ct on cong_trinh;
create trigger tr_sua_ct before update on cong_trinh for each row execute function kiem_tra_sua_ct();

-- ---------- 8. Phan quyen (Row Level Security) ----------
alter table cong_trinh   enable row level security;
alter table don_hang     enable row level security;
alter table thanh_toan   enable row level security;
alter table viec_thu_muc enable row level security;
alter table doi_tac      enable row level security;
alter table trang_thai   enable row level security;
alter table mau_thu_muc  enable row level security;
alter table cai_dat      enable row level security;
alter table nhan_vien    enable row level security;
alter table may_thu_muc  enable row level security;

do $$ declare t text; begin
  foreach t in array array['cong_trinh','don_hang','thanh_toan','viec_thu_muc','doi_tac','trang_thai','mau_thu_muc','cai_dat','nhan_vien','may_thu_muc'] loop
    execute format('drop policy if exists doc on %I', t);
    execute format('create policy doc on %I for select to authenticated using (vai_tro_toi() <> ''khong'')', t);
  end loop;
  -- sua truc tiep: cong_trinh (cot thong tin), don_hang, thanh_toan
  foreach t in array array['cong_trinh','don_hang','thanh_toan'] loop
    execute format('drop policy if exists sua on %I', t);
    execute format('create policy sua on %I for update to authenticated using (vai_tro_toi() in (''quan_ly'',''nhap_lieu''))', t);
  end loop;
  foreach t in array array['don_hang','thanh_toan'] loop
    execute format('drop policy if exists them on %I', t);
    execute format('create policy them on %I for insert to authenticated with check (vai_tro_toi() in (''quan_ly'',''nhap_lieu''))', t);
    execute format('drop policy if exists xoa on %I', t);
    execute format('create policy xoa on %I for delete to authenticated using (vai_tro_toi() = ''quan_ly'')', t);
  end loop;
  -- cai dat: chi quan ly
  foreach t in array array['doi_tac','trang_thai','mau_thu_muc','cai_dat','nhan_vien'] loop
    execute format('drop policy if exists ql on %I', t);
    execute format('create policy ql on %I for all to authenticated using (vai_tro_toi() = ''quan_ly'') with check (vai_tro_toi() = ''quan_ly'')', t);
  end loop;
end $$;

-- Views chay voi quyen nguoi xem (RLS van ap dung)
alter view v_cong_trinh set (security_invoker = true);
alter view v_don_hang   set (security_invoker = true);

-- App thu muc dang nhap bang 1 tai khoan rieng vai tro 'nhap_lieu' (vd may-thu-muc@...)
grant execute on function tao_cong_trinh, chuyen_trang_thai, sua_ten_doi_tac, bo_sung_thu_muc,
  nhan_viec, bao_xong, bao_song, thu_lai_viec, hoan_tat_khong_thu_muc, vai_tro_toi, ten_toi, ten_ngan_chuan, thu_muc_du_kien to authenticated;
revoke execute on function tao_cong_trinh, chuyen_trang_thai, sua_ten_doi_tac, bo_sung_thu_muc,
  nhan_viec, bao_xong, bao_song, thu_lai_viec, hoan_tat_khong_thu_muc from anon, public;

-- Supabase mac dinh da cap quyen bang cho authenticated; ghi ro de chac chan
grant select, insert, update, delete on all tables in schema public to authenticated;
revoke all on all tables in schema public from anon;

-- Cap nhat truc tiep cho giao dien
do $$ begin
  alter publication supabase_realtime add table cong_trinh, viec_thu_muc, may_thu_muc;
exception when others then null; end $$;

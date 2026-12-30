-- 30/12/2026: gia tri hop dong / quyet toan tach rieng, tung mon lay tu Excel, dot thu, xep cong no tu bang tay.
-- Chi quan ly doc va sua. File nay khong chua ten khach, ten cong trinh hay so tien.

-- ---------- 1. Khoan tien: tach gia tri hop dong va gia tri quyet toan ----------
-- gia_tri_truoc_vat = gia tri HOP DONG / BAO GIA; gia_tri_qt = gia tri QUYET TOAN (co thi tinh tien theo so nay)
alter table public.don_hang add column if not exists so_hd text;
alter table public.don_hang add column if not exists gia_tri_qt numeric;
alter table public.don_hang add column if not exists file_hd text;
alter table public.don_hang add column if not exists file_qt text;

create or replace view public.v_don_hang as
with g as (
  select d.*, coalesce(d.gia_tri_qt, d.gia_tri_truoc_vat) as goc
  from don_hang d
), h as (
  select g.*, coalesce(g.tien_vat_nhap, round(coalesce(g.goc,0) * coalesce(g.vat,0))) as tien_vat,
    coalesce(t.da_thu,0) as da_thu, coalesce(t.thu_sau_moc,0) as thu_sau_moc
  from g left join (
    select ma_dh, sum(da_thu) as da_thu,
      sum(da_thu) filter (where ngay_thu > (select gia_tri::date from cai_dat where khoa='moc_doi_chieu')) as thu_sau_moc
    from thanh_toan group by ma_dh
  ) t using (ma_dh)
), k as (
  select h.*, case when h.goc is null then null else h.goc + h.tien_vat end as tong_cong from h
), c as (
  select k.*, case when k.tong_cong is null then null
                   when k.so_du_tai_moc is not null then k.so_du_tai_moc - k.thu_sau_moc
                   else k.tong_cong - k.da_thu end as con_phai_thu from k
)
select ma_dh, ma_ct, khach_hang, hang_muc, ngay_bat_dau, ngay_ket_thuc, gia_tri_truoc_vat, vat, tien_vat_nhap,
  muc_chac_chan, ma_cu, ghi_chu, so_du_tai_moc, da_doi_chieu, tien_vat, tong_cong, da_thu, thu_sau_moc, con_phai_thu,
  case when tong_cong is null then 'Chưa có giá' when con_phai_thu <= 0 then 'Đã thu đủ'
       when da_thu = 0 then 'Chưa thu' else 'Còn nợ' end as tinh_trang,
  so_hd, gia_tri_qt, file_hd, file_qt,
  -- gom VAT, de hien canh nhau
  case when gia_tri_truoc_vat is null then null when gia_tri_qt is null then tong_cong
       else gia_tri_truoc_vat + round(gia_tri_truoc_vat * coalesce(vat,0)) end as tong_hd,
  case when gia_tri_qt is null then null else tong_cong end as tong_qt
from c;
alter view public.v_don_hang set (security_invoker = true);

-- ---------- 2. Lich su: ghi them quyet toan, so HD, dot thu ----------
create or replace function public.nk_khoan() returns trigger
language plpgsql security definer set search_path = public as $$
declare d text := '';
begin
  if tg_op = 'INSERT' then
    perform nk_ghi(new.ma_ct, 'tien', 'Thêm khoản ' || new.ma_dh, concat_ws(' · ', new.so_hd, new.hang_muc, 'trước VAT ' || nk_tien(coalesce(new.gia_tri_qt, new.gia_tri_truoc_vat))), true);
  elsif tg_op = 'DELETE' then
    perform nk_ghi(old.ma_ct, 'tien', 'Xoá khoản ' || old.ma_dh, concat_ws(' · ', old.so_hd, old.hang_muc, 'trước VAT ' || nk_tien(coalesce(old.gia_tri_qt, old.gia_tri_truoc_vat))), true);
  else
    if old.so_hd is distinct from new.so_hd then d := d || '; Số: ' || coalesce(old.so_hd,'—') || ' → ' || coalesce(new.so_hd,'—'); end if;
    if old.hang_muc is distinct from new.hang_muc then d := d || '; Nội dung: ' || coalesce(old.hang_muc,'—') || ' → ' || coalesce(new.hang_muc,'—'); end if;
    if old.gia_tri_truoc_vat is distinct from new.gia_tri_truoc_vat then d := d || '; Hợp đồng: ' || nk_tien(old.gia_tri_truoc_vat) || ' → ' || nk_tien(new.gia_tri_truoc_vat); end if;
    if old.gia_tri_qt is distinct from new.gia_tri_qt then d := d || '; Quyết toán: ' || nk_tien(old.gia_tri_qt) || ' → ' || nk_tien(new.gia_tri_qt); end if;
    if old.vat is distinct from new.vat then d := d || '; VAT: ' || coalesce((old.vat*100)::float8::text,'—') || '% → ' || coalesce((new.vat*100)::float8::text,'—') || '%'; end if;
    if old.ngay_bat_dau is distinct from new.ngay_bat_dau then d := d || '; Ngày: ' || coalesce(to_char(old.ngay_bat_dau,'DD/MM/YYYY'),'—') || ' → ' || coalesce(to_char(new.ngay_bat_dau,'DD/MM/YYYY'),'—'); end if;
    if d <> '' then perform nk_ghi(new.ma_ct, 'tien', 'Sửa khoản ' || new.ma_dh, substr(d, 3), true); end if;
  end if;
  return null;
end $$;

create or replace function public.nk_thu() returns trigger
language plpgsql security definer set search_path = public as $$
declare r thanh_toan := case when tg_op = 'DELETE' then old else new end; v_ct text; v_mo text;
begin
  select ma_ct into v_ct from don_hang where ma_dh = r.ma_dh;
  v_mo := concat_ws(' · ', r.ma_dh, r.noi_dung, case when r.phai_thu is not null then 'phải thu ' || nk_tien(r.phai_thu) end,
    'hạn ' || to_char(r.han_thu,'DD/MM/YYYY'), case when r.da_thu is not null then 'đã thu ' || nk_tien(r.da_thu) end,
    'ngày ' || to_char(r.ngay_thu,'DD/MM/YYYY'), r.hinh_thuc);
  if tg_op = 'INSERT' then
    perform nk_ghi(v_ct, 'tien', case when r.da_thu is null then 'Thêm đợt thu' else 'Ghi thu tiền' end, v_mo, true);
  elsif tg_op = 'DELETE' then
    perform nk_ghi(v_ct, 'tien', 'Xoá đợt thu', v_mo, true);
  elsif (old.da_thu, old.ngay_thu, old.phai_thu, old.han_thu, old.ma_dh) is distinct from (new.da_thu, new.ngay_thu, new.phai_thu, new.han_thu, new.ma_dh) then
    perform nk_ghi(v_ct, 'tien', case when old.da_thu is null and new.da_thu is not null then 'Ghi thu tiền' else 'Sửa đợt thu' end,
      v_mo || case when old.da_thu is distinct from new.da_thu and old.da_thu is not null then ' (trước: ' || nk_tien(old.da_thu) || ')' else '' end, true);
  end if;
  return null;
end $$;

-- Khoan da go tay voi ten 'Quyết toán ...': so tien do la quyet toan -> chuyen sang cot quyet toan (tong tien khong doi)
update public.don_hang set gia_tri_qt = gia_tri_truoc_vat, gia_tri_truoc_vat = null
where hang_muc ~* '^\s*quyết toán' and gia_tri_qt is null and gia_tri_truoc_vat is not null;

-- ---------- 3. Tung mon ----------
create table if not exists public.chi_tiet_khoan (
  id          bigint generated always as identity primary key,
  ma_dh       text not null references public.don_hang(ma_dh) on update cascade on delete cascade,
  loai        text not null check (loai in ('hop_dong','quyet_toan')),
  thu_tu      int  not null,
  nhom        text,
  stt         text,
  ten         text not null,
  dien_giai   text,
  dvt         text,
  so_luong    numeric,
  don_gia     numeric,
  thanh_tien  numeric,
  -- file quyet toan co san cot hop dong: giu lai de so sanh
  so_luong_hd numeric,
  don_gia_hd  numeric,
  thanh_tien_hd numeric
);
create index if not exists chi_tiet_khoan_dh on public.chi_tiet_khoan(ma_dh, loai, thu_tu);
alter table public.chi_tiet_khoan enable row level security;
drop policy if exists ql on public.chi_tiet_khoan;
create policy ql on public.chi_tiet_khoan for all to authenticated
  using (vai_tro_toi() = 'quan_ly') with check (vai_tro_toi() = 'quan_ly');
grant select, insert, update, delete on public.chi_tiet_khoan to authenticated;
revoke all on public.chi_tiet_khoan from anon;

-- Nap tung mon tu 1 file Excel: thay ca bang cu cua khoan do, cap nhat gia tri, tat ca trong 1 lan
create or replace function public.nap_chi_tiet(p_ma_dh text, p_loai text, p_dong jsonb, p_gia_tri numeric,
  p_vat numeric default null, p_file text default null, p_gia_tri_hd numeric default null)
returns int language plpgsql security definer set search_path = public as $$
declare n int; d don_hang;
begin
  if vai_tro_toi() <> 'quan_ly' then raise exception 'Chỉ quản lý nạp được giá trị'; end if;
  if p_loai not in ('hop_dong','quyet_toan') then raise exception 'Loại không hợp lệ'; end if;
  if p_gia_tri is null or p_gia_tri < 0 then raise exception 'Giá trị không hợp lệ'; end if;
  if p_vat is not null and (p_vat < 0 or p_vat >= 1) then raise exception 'VAT không hợp lệ'; end if;
  if jsonb_typeof(p_dong) <> 'array' or jsonb_array_length(p_dong) not between 1 and 3000 then raise exception 'Danh sách món trống hoặc quá dài'; end if;
  select * into d from don_hang where ma_dh = p_ma_dh for update;
  if not found then raise exception 'Không có khoản %', p_ma_dh; end if;
  delete from chi_tiet_khoan where ma_dh = p_ma_dh and loai = p_loai;
  insert into chi_tiet_khoan(ma_dh, loai, thu_tu, nhom, stt, ten, dien_giai, dvt, so_luong, don_gia, thanh_tien, so_luong_hd, don_gia_hd, thanh_tien_hd)
  select p_ma_dh, p_loai, t.i, x.nhom, x.stt, coalesce(nullif(trim(x.ten),''),'(không tên)'), x.dien_giai, x.dvt, x.so_luong, x.don_gia, x.thanh_tien, x.so_luong_hd, x.don_gia_hd, x.thanh_tien_hd
  from jsonb_array_elements(p_dong) with ordinality t(v, i),
    jsonb_to_record(t.v) x(nhom text, stt text, ten text, dien_giai text, dvt text, so_luong numeric, don_gia numeric, thanh_tien numeric, so_luong_hd numeric, don_gia_hd numeric, thanh_tien_hd numeric);
  get diagnostics n = row_count;
  update don_hang set
    gia_tri_truoc_vat = case when p_loai = 'hop_dong' then p_gia_tri else coalesce(p_gia_tri_hd, gia_tri_truoc_vat) end,
    gia_tri_qt = case when p_loai = 'quyet_toan' then p_gia_tri else gia_tri_qt end,
    file_hd = case when p_loai = 'hop_dong' then p_file else file_hd end,
    file_qt = case when p_loai = 'quyet_toan' then p_file else file_qt end,
    vat = coalesce(p_vat, vat),
    -- tien VAT go thang chi dung cho gia cu
    tien_vat_nhap = null
  where ma_dh = p_ma_dh;
  perform nk_ghi(d.ma_ct, 'tien', 'Lấy từ Excel ' || p_ma_dh, concat_ws(' · ', case p_loai when 'hop_dong' then 'Hợp đồng' else 'Quyết toán' end, n || ' món', nk_tien(p_gia_tri), p_file), true);
  return n;
end $$;
revoke execute on function public.nap_chi_tiet(text, text, jsonb, numeric, numeric, text, numeric) from anon, public;
grant execute on function public.nap_chi_tiet(text, text, jsonb, numeric, numeric, text, numeric) to authenticated;

-- ---------- 4. Cong no tu bang tay, cho xep vao cong trinh ----------
create table if not exists public.cong_no_cho (
  id          bigint generated always as identity primary key,
  nguon       text not null,
  dong        int  not null,
  ngay        date,
  ngay_xong   date,
  khach       text,
  cong_trinh  text,
  dia_chi     text,
  noi_dung    text,
  truoc_vat   numeric,
  tien_vat    numeric,
  tong_cong   numeric not null,
  da_thu      numeric,
  goi_y       text[] not null default '{}',   -- ma cong trinh goi y, chac nhat dung dau
  chac        boolean not null default false,
  ly_do       text,
  luu_y       text,
  tinh_trang  text not null default 'cho' check (tinh_trang in ('cho','da_xep','bo_qua')),
  ma_ct       text references public.cong_trinh(ma) on update cascade on delete set null,
  ma_dh       text references public.don_hang(ma_dh) on update cascade on delete set null,
  tao_khoan   boolean not null default false, -- true: khoan do nut xep tao ra (hoan tac thi xoa)
  xep_luc     timestamptz,
  xep_boi     text,
  unique (nguon, dong)
);
alter table public.cong_no_cho enable row level security;
drop policy if exists doc on public.cong_no_cho;
create policy doc on public.cong_no_cho for select to authenticated using (vai_tro_toi() = 'quan_ly');
grant select on public.cong_no_cho to authenticated;
revoke insert, update, delete on public.cong_no_cho from authenticated;
revoke all on public.cong_no_cho from anon;

-- Xep 1 dong vao cong trinh. p_ma_dh co gia tri = khoan nay da co tren web, chi danh dau khop, khong them tien
create or replace function public.xep_cong_no(p_id bigint, p_ma text, p_ma_dh text default null) returns text
language plpgsql security definer set search_path = public as $$
declare r cong_no_cho; v_dh text; v_goc numeric;
begin
  if vai_tro_toi() <> 'quan_ly' then raise exception 'Chỉ quản lý xếp được công nợ'; end if;
  select * into r from cong_no_cho where id = p_id for update;
  if not found then raise exception 'Không có dòng này'; end if;
  if r.tinh_trang = 'da_xep' then raise exception 'Dòng này đã xếp vào % rồi', r.ma_ct; end if;
  if not exists (select 1 from cong_trinh where ma = p_ma) then raise exception 'Không có công trình %', p_ma; end if;
  if p_ma_dh is not null then
    if not exists (select 1 from don_hang where ma_dh = p_ma_dh and ma_ct = p_ma) then raise exception 'Khoản % không thuộc %', p_ma_dh, p_ma; end if;
    v_dh := p_ma_dh;
  else
    v_goc := coalesce(r.truoc_vat, r.tong_cong);
    perform pg_advisory_xact_lock(hashtext('cap_ma_dh'));
    insert into don_hang(ma_ct, khach_hang, hang_muc, ngay_bat_dau, ngay_ket_thuc, gia_tri_truoc_vat, vat, tien_vat_nhap, ghi_chu)
    values (p_ma, r.khach, coalesce(nullif(r.noi_dung,''), r.cong_trinh, 'Theo bảng công nợ'), r.ngay, r.ngay_xong, v_goc,
      case when coalesce(r.tien_vat,0) > 0 and v_goc > 0 then round(r.tien_vat / v_goc, 2) end,
      nullif(r.tong_cong - v_goc, 0), 'Từ bảng công nợ, dòng ' || r.dong)
    returning ma_dh into v_dh;
    if coalesce(r.da_thu,0) > 0 then
      insert into thanh_toan(ma_dh, noi_dung, da_thu, ghi_chu) values (v_dh, 'Đã thu theo bảng công nợ', r.da_thu, 'Bảng tay không ghi ngày thu');
    end if;
  end if;
  update cong_no_cho set tinh_trang = 'da_xep', ma_ct = p_ma, ma_dh = v_dh, tao_khoan = (p_ma_dh is null), xep_luc = now(), xep_boi = ten_toi() where id = p_id;
  return v_dh;
end $$;

-- Bo qua, hoac hoan tac. Hoan tac chi xoa khoan do nut xep tao ra va chua ai sua them
create or replace function public.bo_cong_no(p_id bigint, p_viec text) returns void
language plpgsql security definer set search_path = public as $$
declare r cong_no_cho;
begin
  if vai_tro_toi() <> 'quan_ly' then raise exception 'Chỉ quản lý'; end if;
  select * into r from cong_no_cho where id = p_id for update;
  if not found then raise exception 'Không có dòng này'; end if;
  if p_viec = 'bo_qua' then
    if r.tinh_trang <> 'cho' then raise exception 'Dòng này không còn chờ xếp'; end if;
    update cong_no_cho set tinh_trang = 'bo_qua', xep_luc = now(), xep_boi = ten_toi() where id = p_id;
  elsif p_viec = 'hoan_tac' then
    if r.tao_khoan and r.ma_dh is not null then
      if exists (select 1 from chi_tiet_khoan where ma_dh = r.ma_dh) or (select count(*) from thanh_toan where ma_dh = r.ma_dh) > (case when coalesce(r.da_thu,0) > 0 then 1 else 0 end)
         or exists (select 1 from thanh_toan where ma_dh = r.ma_dh and da_thu is distinct from r.da_thu)
         or exists (select 1 from don_hang where ma_dh = r.ma_dh and (gia_tri_qt is not null or gia_tri_truoc_vat is distinct from coalesce(r.truoc_vat, r.tong_cong))) then
        raise exception 'Khoản % đã được sửa hoặc thêm đợt thu, vào CHI TIẾT xoá tay nếu cần', r.ma_dh; end if;
      delete from don_hang where ma_dh = r.ma_dh;
    end if;
    update cong_no_cho set tinh_trang = 'cho', ma_ct = null, ma_dh = null, tao_khoan = false, xep_luc = null, xep_boi = null where id = p_id;
  else raise exception 'Việc không hợp lệ'; end if;
end $$;
revoke execute on function public.xep_cong_no(bigint, text, text), public.bo_cong_no(bigint, text) from anon, public;
grant execute on function public.xep_cong_no(bigint, text, text), public.bo_cong_no(bigint, text) to authenticated;

notify pgrst, 'reload schema';
select json_build_object('khoan', (select count(*) from public.don_hang), 'co_quyet_toan', (select count(*) from public.don_hang where gia_tri_qt is not null)) as ket_qua;

-- 29/12/2026: nhat ky thao tac (trang LICH SU tren app web).
-- Tu ghi bang trigger, nguoi dung khong sua/xoa duoc. Dong co_tien = true chi quan ly thay.
create table if not exists public.nhat_ky (
  id        bigint generated always as identity primary key,
  luc       timestamptz not null default now(),
  ai        text,
  ma        text,              -- ma cong trinh (giu lai ca khi cong trinh da xoa)
  nhom      text not null,     -- 'cong_trinh' | 'thu_muc' | 'tien'
  thao_tac  text not null,
  chi_tiet  text,
  co_tien   boolean not null default false
);
create index if not exists nhat_ky_luc on public.nhat_ky(luc desc);
create index if not exists nhat_ky_ma on public.nhat_ky(ma);
alter table public.nhat_ky enable row level security;
drop policy if exists doc on public.nhat_ky;
create policy doc on public.nhat_ky for select to authenticated
  using (vai_tro_toi() <> 'khong' and (not co_tien or vai_tro_toi() = 'quan_ly'));
grant select on public.nhat_ky to authenticated;
revoke insert, update, delete on public.nhat_ky from authenticated, anon;

create or replace function public.nk_ghi(p_ma text, p_nhom text, p_tt text, p_ct text, p_tien boolean default false, p_ai text default null)
returns void language sql security definer set search_path = public as $$
  insert into nhat_ky(ai, ma, nhom, thao_tac, chi_tiet, co_tien) values (coalesce(p_ai, ten_toi()), p_ma, p_nhom, p_tt, p_ct, p_tien);
$$;
revoke execute on function public.nk_ghi(text, text, text, text, boolean, text) from anon, public, authenticated;

create or replace function public.nk_tien(v numeric) returns text language sql immutable as $$
  select case when v is null then '—' else replace(to_char(v, 'FM999G999G999G999'), ',', '.') end;
$$;

-- Cong trinh: tao / sua / xoa
create or replace function public.nk_cong_trinh() returns trigger
language plpgsql security definer set search_path = public as $$
declare d text := ''; k text; nhan jsonb := '{"ten_ngan":"Tên ngắn","doi_tac":"Đối tác","trang_thai":"Trạng thái","khach_hang":"Khách hàng","dien_thoai":"Điện thoại","dia_chi":"Địa chỉ","han_ban_giao":"Hạn bàn giao","phu_trach":"Phụ trách","ghi_chu":"Ghi chú","cau_truc":"Cấu trúc","ngay_hoan_thanh":"Ngày hoàn thành","thu_muc":"Thư mục"}';
  o jsonb; n jsonb;
begin
  if tg_op = 'INSERT' then
    perform nk_ghi(new.ma, 'cong_trinh', 'Tạo công trình', new.ten_ngan || ' · ' || new.doi_tac || ' · ' || new.trang_thai);
  elsif tg_op = 'DELETE' then
    perform nk_ghi(old.ma, 'cong_trinh', 'Xoá công trình', old.ten_ngan || ' · ' || old.doi_tac || ' · ' || old.trang_thai);
  else
    -- app thu muc cap nhat sau khi lam xong viec: da ghi o phan thu muc
    if vai_tro_toi() = 'may' then return null; end if;
    o := to_jsonb(old); n := to_jsonb(new);
    for k in select jsonb_object_keys(nhan) loop
      if (o -> k) is distinct from (n -> k) then
        d := d || case when d = '' then '' else '; ' end || (nhan ->> k) || ': '
             || coalesce(o ->> k, '(trống)') || ' → ' || coalesce(n ->> k, '(trống)');
      end if;
    end loop;
    if d <> '' then perform nk_ghi(new.ma, 'cong_trinh', 'Sửa thông tin', d); end if;
  end if;
  return null;
end $$;
drop trigger if exists tr_nk_ct on public.cong_trinh;
create trigger tr_nk_ct after insert or update or delete on public.cong_trinh for each row execute function public.nk_cong_trinh();

-- Viec thu muc: yeu cau tu web, ket qua tu app thu muc
create or replace function public.nk_viec() returns trigger
language plpgsql security definer set search_path = public as $$
declare ten text := case new.loai when 'tao' then 'tạo' when 'chuyen' then 'chuyển' when 'doi_ten' then 'đổi tên'
                                   when 'bo_sung' then 'bổ sung' when 'xoa' then 'xoá' else new.loai end;
  them text := case when new.trang_thai_moi is not null then ' sang ' || new.trang_thai_moi
                    when new.ten_ngan_moi is not null then ' thành ' || coalesce(new.doi_tac_moi || '_', '') || new.ten_ngan_moi else '' end;
begin
  if tg_op = 'INSERT' then
    perform nk_ghi(new.ma, 'thu_muc', 'Yêu cầu ' || ten || ' thư mục' || them, new.den, false, coalesce(new.tao_boi, ten_toi()));
  elsif new.tinh_trang is distinct from old.tinh_trang then
    if new.tinh_trang = 'xong' then
      perform nk_ghi(new.ma, 'thu_muc', 'Xong ' || ten || ' thư mục' || them, new.den, false, 'App thư mục' || coalesce(' · ' || new.may, ''));
    elsif new.tinh_trang = 'loi' then
      perform nk_ghi(new.ma, 'thu_muc', 'Lỗi ' || ten || ' thư mục', new.loi, false, 'App thư mục' || coalesce(' · ' || new.may, ''));
    elsif new.tinh_trang = 'huy' then
      perform nk_ghi(new.ma, 'thu_muc', 'Huỷ lệnh ' || ten || ' thư mục', null);
    elsif new.tinh_trang = 'cho' and old.tinh_trang = 'loi' then
      perform nk_ghi(new.ma, 'thu_muc', 'Thử lại ' || ten || ' thư mục', null);
    end if;
  end if;
  return null;
end $$;
drop trigger if exists tr_nk_viec on public.viec_thu_muc;
create trigger tr_nk_viec after insert or update on public.viec_thu_muc for each row execute function public.nk_viec();

-- Tien: khoan + lan thu (co_tien = true)
create or replace function public.nk_khoan() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    perform nk_ghi(new.ma_ct, 'tien', 'Thêm khoản ' || new.ma_dh, coalesce(new.hang_muc, '') || ' · trước VAT ' || nk_tien(new.gia_tri_truoc_vat) || ' · VAT ' || coalesce(rtrim(rtrim((new.vat * 100)::numeric(5,2)::text, '0'), '.') || '%', '—'), true);
  elsif tg_op = 'DELETE' then
    perform nk_ghi(old.ma_ct, 'tien', 'Xoá khoản ' || old.ma_dh, coalesce(old.hang_muc, '') || ' · trước VAT ' || nk_tien(old.gia_tri_truoc_vat), true);
  elsif (old.hang_muc, old.gia_tri_truoc_vat, old.vat, old.ngay_bat_dau) is distinct from (new.hang_muc, new.gia_tri_truoc_vat, new.vat, new.ngay_bat_dau) then
    perform nk_ghi(new.ma_ct, 'tien', 'Sửa khoản ' || new.ma_dh,
      coalesce(old.hang_muc, '') || ' ' || nk_tien(old.gia_tri_truoc_vat) || ' → ' || coalesce(new.hang_muc, '') || ' ' || nk_tien(new.gia_tri_truoc_vat)
      || case when old.vat is distinct from new.vat then ' · VAT ' || coalesce(rtrim(rtrim((old.vat*100)::numeric(5,2)::text, '0'), '.'), '—') || '% → ' || coalesce(rtrim(rtrim((new.vat*100)::numeric(5,2)::text, '0'), '.'), '—') || '%' else '' end, true);
  end if;
  return null;
end $$;
drop trigger if exists tr_nk_dh on public.don_hang;
create trigger tr_nk_dh after insert or update or delete on public.don_hang for each row execute function public.nk_khoan();

create or replace function public.nk_thu() returns trigger
language plpgsql security definer set search_path = public as $$
declare r thanh_toan := case when tg_op = 'DELETE' then old else new end; v_ct text;
begin
  select ma_ct into v_ct from don_hang where ma_dh = r.ma_dh;
  if tg_op = 'INSERT' then
    perform nk_ghi(v_ct, 'tien', 'Ghi thu tiền', nk_tien(r.da_thu) || ' · ' || coalesce(r.hinh_thuc, '') || ' · ' || r.ma_dh || coalesce(' · ngày ' || to_char(r.ngay_thu, 'DD/MM/YYYY'), '') || coalesce(' · ' || r.ghi_chu, ''), true);
  elsif tg_op = 'DELETE' then
    perform nk_ghi(v_ct, 'tien', 'Xoá lần thu', nk_tien(r.da_thu) || ' · ' || r.ma_dh || coalesce(' · ngày ' || to_char(r.ngay_thu, 'DD/MM/YYYY'), ''), true);
  elsif (old.da_thu, old.ngay_thu) is distinct from (new.da_thu, new.ngay_thu) then
    perform nk_ghi(v_ct, 'tien', 'Sửa lần thu', nk_tien(old.da_thu) || ' → ' || nk_tien(new.da_thu) || ' · ' || r.ma_dh, true);
  end if;
  return null;
end $$;
drop trigger if exists tr_nk_tt on public.thanh_toan;
create trigger tr_nk_tt after insert or update or delete on public.thanh_toan for each row execute function public.nk_thu();

-- Nap lai lich su viec thu muc da co (chi chay 1 lan khi bang con trong)
insert into public.nhat_ky(luc, ai, ma, nhom, thao_tac, chi_tiet)
select x.luc, x.ai, x.ma, 'thu_muc', x.tt, x.ct from (
  select v.tao_luc as luc, coalesce(v.tao_boi, '?') as ai, v.ma,
         'Yêu cầu ' || case v.loai when 'tao' then 'tạo' when 'chuyen' then 'chuyển' when 'doi_ten' then 'đổi tên' when 'bo_sung' then 'bổ sung' when 'xoa' then 'xoá' else v.loai end
           || ' thư mục' || coalesce(' sang ' || v.trang_thai_moi, '') as tt, v.den as ct
  from public.viec_thu_muc v
  union all
  select v.xong_luc, 'App thư mục' || coalesce(' · ' || v.may, ''), v.ma,
         case v.tinh_trang when 'xong' then 'Xong ' when 'loi' then 'Lỗi ' else 'Huỷ lệnh ' end
           || case v.loai when 'tao' then 'tạo' when 'chuyen' then 'chuyển' when 'doi_ten' then 'đổi tên' when 'bo_sung' then 'bổ sung' when 'xoa' then 'xoá' else v.loai end
           || ' thư mục' || coalesce(' sang ' || v.trang_thai_moi, ''),
         coalesce(v.loi, v.den)
  from public.viec_thu_muc v where v.xong_luc is not null
) x
where not exists (select 1 from public.nhat_ky);

do $$ begin alter publication supabase_realtime add table public.nhat_ky; exception when others then null; end $$;

select json_build_object('dong', (select count(*) from public.nhat_ky),
  'tu_ngay', (select to_char(min(luc) at time zone 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY') from public.nhat_ky)) as ket_qua;

-- =====================================================================
-- CAP NHAT 03: XOA CONG TRINH TAO NHAM
-- Chay 1 lan trong Supabase > SQL Editor. Chay lai an toan.
-- - Chi quan ly duoc xoa.
-- - Khong xoa duoc neu cong trinh da co don hang (xoa don hang truoc).
-- - Thu muc ho so KHONG bi xoa han: app thu muc chuyen no vao 99_TAM\DA XOA\
--   - CHO PHAN LOAI\DA XOA\ (muon lay lai thi keo ra; giong file Excel ban 30). Dong trong danh muc chi bi xoa SAU KHI chuyen xong.
-- =====================================================================

alter table viec_thu_muc drop constraint if exists viec_thu_muc_loai_check;
alter table viec_thu_muc add constraint viec_thu_muc_loai_check
  check (loai in ('tao','chuyen','doi_ten','bo_sung','xoa'));

insert into cai_dat values ('thu_muc_da_xoa', '99_TAM - CHO PHAN LOAI\DA XOA')
on conflict (khoa) do update set gia_tri = excluded.gia_tri;

create or replace function xoa_cong_trinh(p_ma text) returns bigint
language plpgsql security definer set search_path = public as $$
declare c cong_trinh; v_id bigint; v_so int;
begin
  if vai_tro_toi() <> 'quan_ly' then raise exception 'Chỉ quản lý mới xoá được công trình'; end if;
  select * into c from cong_trinh where ma = p_ma for update;
  if not found then raise exception 'Không có công trình %', p_ma; end if;
  select count(*) into v_so from don_hang where ma_ct = p_ma;
  if v_so > 0 then raise exception 'Công trình % đang có % đơn hàng, không xoá được. Xoá hoặc chuyển đơn hàng sang mã khác trước.', p_ma, v_so; end if;
  if exists (select 1 from viec_thu_muc where ma = p_ma and tinh_trang in ('cho','dang_lam')) then
    raise exception 'Công trình đang chờ xử lý thư mục, đợi xong rồi xoá'; end if;
  insert into viec_thu_muc(ma, loai, tu, den, tao_boi)
  values (p_ma, 'xoa',
          coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)),
          (select gia_tri from cai_dat where khoa = 'thu_muc_da_xoa') || '\'
            || c.ma || '_' || c.doi_tac || '_' || c.ten_ngan || '_xoa-' || to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'YYMMDD-HH24MI'),
          ten_toi())
  returning id into v_id;
  return v_id;
end $$;
grant execute on function xoa_cong_trinh(text) to authenticated;
revoke execute on function xoa_cong_trinh(text) from anon, public;

-- bao_xong: them truong hop 'xoa' -> xoa dong cong trinh (cac viec thu muc cua no xoa theo)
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
  if v.loai = 'xoa' then
    delete from cong_trinh where ma = v.ma;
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

-- Giao dien biet dang co lenh xoa cho (de hien "dang xoa")
create or replace view v_cong_trinh_xoa as
select ma from viec_thu_muc where loai = 'xoa' and tinh_trang in ('cho','dang_lam','loi');
alter view v_cong_trinh_xoa set (security_invoker = true);
grant select on v_cong_trinh_xoa to authenticated;

select 'Cập nhật 03 xong' as ket_qua;

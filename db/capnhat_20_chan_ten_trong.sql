-- 01/01/2027: sua_ten_doi_tac chan ten ngan trong (vd go '!!!'), truoc day thu muc thanh 'MA_DT_' khong co ten.
-- Con lai giu nguyen nhu schema.sql.
create or replace function sua_ten_doi_tac(p_ma text, p_ten text, p_doi_tac text) returns bigint
language plpgsql security definer set search_path = public as $$
declare c cong_trinh; v_id bigint; v_ten text := ten_ngan_chuan(p_ten); v_xong boolean; v_tu text;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu') then raise exception 'Bạn không có quyền'; end if;
  if v_ten = '' then raise exception 'Tên ngắn trống'; end if;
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

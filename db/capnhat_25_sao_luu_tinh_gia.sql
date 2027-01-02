-- 02/01/2027: NhatMinh chon de ca trang TINH GIA (co von, loi) trong file sao luu hang tuan tren OneDrive.
-- 4 bang do chi quan ly doc duoc theo RLS, nen sao_luu chuyen sang security definer: tai khoan may chi lay duoc
-- qua ham nay, quyen doc truc tiep tung bang va tren web giu nguyen.
create or replace function public.sao_luu() returns json
language plpgsql stable security definer set search_path = public as $$
declare t text; d json; n int; bang text := ''; dem jsonb := '{}';
begin
  if vai_tro_toi() not in ('quan_ly', 'may') then raise exception 'Bạn không có quyền'; end if;
  foreach t in array array['cong_trinh','don_hang','chi_tiet_khoan','thanh_toan','cong_no_cho','phai_tra_ncc','phai_tra','tra_tien',
                           'bang_gia','bang_gia_file','tinh_gia','tinh_gia_hinh','gia_vat_tu','tinh_gia_dt',
                           'doi_tac','trang_thai','mau_thu_muc','cai_dat','nhan_vien','viec_thu_muc','nhat_ky'] loop
    execute format('select coalesce(json_agg(x), ''[]''::json), count(*) from public.%I x', t) into d, n;
    bang := bang || case when bang = '' then '' else ',' end || to_json(t)::text || ':' || d::text;
    dem := dem || jsonb_build_object(t, n);
  end loop;
  return ('{"luc":' || to_json(now())::text || ',"so_dong":' || dem::text || ',"bang":{' || bang || '}}')::json;
end $$;
revoke all on function public.sao_luu() from public, anon;
grant execute on function public.sao_luu() to authenticated;

-- lam ngay 1 ban moi co du bang, khong doi het tuan
delete from public.cai_dat where khoa = 'sao_luu_luc';
select 'xong' as ket_qua;

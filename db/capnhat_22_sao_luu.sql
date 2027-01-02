-- 02/01/2027: sao luu moi tuan. App thu muc tren 1 may (cai_dat.may_sao_luu) goi can_sao_luu -> sao_luu -> bao_sao_luu,
-- cat file vao OneDrive. Khong mo them quyen doc: sao_luu chay bang quyen cua nguoi goi (RLS nhu tren web).
-- Khong lay: cay_thu_muc, may_thu_muc (app tu gui lai duoc), da_chay_capnhat, ban sao cu cong_trinh_saoluu_*.
insert into public.cai_dat(khoa, gia_tri) values ('may_sao_luu', 'DESKTOP-XUONG') on conflict (khoa) do nothing;

create or replace function public.can_sao_luu(p_may text) returns boolean
language sql stable security invoker set search_path = public as $$
  select vai_tro_toi() in ('quan_ly', 'may')
    and p_may = (select gia_tri from cai_dat where khoa = 'may_sao_luu')
    and coalesce((select gia_tri::timestamptz from cai_dat where khoa = 'sao_luu_luc'), '-infinity'::timestamptz)
        <= now() - interval '7 days';
$$;

create or replace function public.sao_luu() returns json
language plpgsql stable security invoker set search_path = public as $$
declare t text; d json; n int; bang text := ''; dem jsonb := '{}';
begin
  if vai_tro_toi() not in ('quan_ly', 'may') then raise exception 'Bạn không có quyền'; end if;
  foreach t in array array['cong_trinh','don_hang','chi_tiet_khoan','thanh_toan','cong_no_cho','bang_gia','bang_gia_file',
                           'doi_tac','trang_thai','mau_thu_muc','cai_dat','nhan_vien','viec_thu_muc','nhat_ky'] loop
    execute format('select coalesce(json_agg(x), ''[]''::json), count(*) from public.%I x', t) into d, n;
    bang := bang || case when bang = '' then '' else ',' end || to_json(t)::text || ':' || d::text;
    dem := dem || jsonb_build_object(t, n);
  end loop;
  return ('{"luc":' || to_json(now())::text || ',"so_dong":' || dem::text || ',"bang":{' || bang || '}}')::json;
end $$;

create or replace function public.bao_sao_luu(p_may text, p_file text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if vai_tro_toi() not in ('quan_ly', 'may') then raise exception 'Bạn không có quyền'; end if;
  if p_may is distinct from (select gia_tri from cai_dat where khoa = 'may_sao_luu') then
    raise exception 'Máy này không được giao sao lưu'; end if;
  insert into cai_dat(khoa, gia_tri) values ('sao_luu_luc', now()::text), ('sao_luu_file', left(p_file, 200))
  on conflict (khoa) do update set gia_tri = excluded.gia_tri;
end $$;

revoke all on function public.can_sao_luu(text), public.sao_luu(), public.bao_sao_luu(text, text) from public, anon;
grant execute on function public.can_sao_luu(text), public.sao_luu(), public.bao_sao_luu(text, text) to authenticated;
select 'xong' as ket_qua;

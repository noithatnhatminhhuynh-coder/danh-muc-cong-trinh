-- 31/12/2026: tai khoan may noi bo (vai tro 'may') duoc XEM tien nhu quan ly: khoan, lan thu, tung mon,
-- bang gia, cong no cho xep, dong lich su ve tien. Chi them quyen DOC (select); ghi/sua/xoa van chi quan ly.
do $$
declare t text;
begin
  foreach t in array array['don_hang','thanh_toan','chi_tiet_khoan','bang_gia','bang_gia_file','cong_no_cho'] loop
    execute format('drop policy if exists may_doc on public.%I', t);
    execute format('create policy may_doc on public.%I for select to authenticated using (vai_tro_toi() = %L)', t, 'may');
  end loop;
end $$;

drop policy if exists doc on public.nhat_ky;
create policy doc on public.nhat_ky for select to authenticated
  using (vai_tro_toi() <> 'khong' and ((not co_tien) or vai_tro_toi() in ('quan_ly', 'may')));

select json_build_object('chinh_sach_may_doc',
  (select count(*) from pg_policies where schemaname = 'public' and policyname = 'may_doc')) as ket_qua;

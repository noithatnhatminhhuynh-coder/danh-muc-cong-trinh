-- 02/01/2027: moi khoan tien ghi ro la hop dong, bao gia hay phat sinh, de dot thu biet la thu cua cai nao.
-- De trong thi web tu doan theo so hop dong va noi dung.
alter table public.don_hang add column if not exists loai text;
alter table public.don_hang drop constraint if exists don_hang_loai_chk;
alter table public.don_hang add constraint don_hang_loai_chk check (loai in ('hop_dong','bao_gia','phat_sinh'));

-- them cot loai vao cuoi v_don_hang, phan con lai giu nguyen dinh nghia dang chay
do $$
declare v text;
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'v_don_hang' and column_name = 'loai') then
    v := rtrim(pg_get_viewdef('public.v_don_hang'::regclass), '; ' || chr(10));
    execute 'create or replace view public.v_don_hang with (security_invoker = true) as select x.*, d.loai from (' || v || ') x join public.don_hang d using (ma_dh)';
  end if;
end $$;

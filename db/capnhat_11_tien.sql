-- 27/12/2026: phan tien gom vao DANH MUC / CHI TIET / TONG HOP (bo trang DON HANG, THANH TOAN).
-- don_hang = cac khoan tien cua cong trinh (bao gia / hop dong chinh, phat sinh...)
-- thanh_toan = tung lan thu (ngay, so tien, tien mat / chuyen khoan)
-- CHI TAI KHOAN QUAN LY thay va sua tien (chan o may chu, khong chi an tren giao dien).

-- Ma khoan moi DH-001, DH-002... (bo qua ma go dang khac)
create or replace function public.ma_dh_moi() returns text
language sql volatile security definer set search_path = public as $$
  select 'DH-' || lpad((coalesce(max(substring(ma_dh from 4)::int), 0) + 1)::text, 3, '0')
  from don_hang where ma_dh ~ '^DH-[0-9]+$';
$$;
alter table public.don_hang alter column ma_dh set default public.ma_dh_moi();
grant execute on function public.ma_dh_moi() to authenticated;

-- Ghi lai ai sua
alter table public.don_hang   add column if not exists cap_nhat_luc timestamptz default now();
alter table public.don_hang   add column if not exists cap_nhat_boi text;
alter table public.thanh_toan add column if not exists cap_nhat_luc timestamptz default now();
alter table public.thanh_toan add column if not exists cap_nhat_boi text;
create or replace function public.ghi_nguoi_sua() returns trigger language plpgsql as $$
begin
  new.cap_nhat_luc := now();
  new.cap_nhat_boi := ten_toi();
  return new;
end $$;
drop trigger if exists tr_sua_dh on public.don_hang;
create trigger tr_sua_dh before insert or update on public.don_hang for each row execute function public.ghi_nguoi_sua();
drop trigger if exists tr_sua_tt on public.thanh_toan;
create trigger tr_sua_tt before insert or update on public.thanh_toan for each row execute function public.ghi_nguoi_sua();

-- Quyen: chi quan ly doc / them / sua / xoa tien. Tai khoan khac thay cot tien trong v_cong_trinh = trong.
do $$ declare t text; begin
  foreach t in array array['don_hang','thanh_toan'] loop
    execute format('drop policy if exists doc on public.%I', t);
    execute format('drop policy if exists sua on public.%I', t);
    execute format('drop policy if exists them on public.%I', t);
    execute format('drop policy if exists xoa on public.%I', t);
    execute format('drop policy if exists ql on public.%I', t);
    execute format('create policy ql on public.%I for all to authenticated using (vai_tro_toi() = ''quan_ly'') with check (vai_tro_toi() = ''quan_ly'')', t);
  end loop;
end $$;
grant select, insert, update, delete on public.don_hang, public.thanh_toan to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- Danh muc tu cap nhat khi sua tien
do $$ begin
  alter publication supabase_realtime add table public.don_hang;
exception when others then null; end $$;
do $$ begin
  alter publication supabase_realtime add table public.thanh_toan;
exception when others then null; end $$;

select json_build_object('khoan', (select count(*) from public.don_hang), 'lan_thu', (select count(*) from public.thanh_toan)) as ket_qua;

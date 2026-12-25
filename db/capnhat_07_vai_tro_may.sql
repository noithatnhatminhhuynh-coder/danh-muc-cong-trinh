-- 25/12/2026: vai tro 'may' cho tai khoan may noi bo (app thu muc dung chung).
-- Chi nhan/bao viec thu muc, khong tao/sua/xoa cong trinh; giao dien khoa moi nut.
alter table public.nhan_vien drop constraint if exists nhan_vien_vai_tro_check;
alter table public.nhan_vien add constraint nhan_vien_vai_tro_check check (vai_tro in ('quan_ly','nhap_lieu','xem','may'));

create or replace function public.nhan_viec(p_may text) returns setof viec_thu_muc
language sql security definer set search_path = public as $$
  update viec_thu_muc set tinh_trang = 'dang_lam', may = p_may
  where id = (select id from viec_thu_muc
              where (tinh_trang = 'cho' or (tinh_trang = 'dang_lam' and may = p_may))
                and vai_tro_toi() in ('quan_ly','nhap_lieu','may')
              order by id limit 1 for update skip locked)
  returning *;
$$;

create or replace function public.bao_song(p_may text, p_phien_ban text default null) returns void
language sql security definer set search_path = public as $$
  insert into may_thu_muc(may, lan_cuoi, phien_ban)
  select p_may, now(), p_phien_ban where vai_tro_toi() in ('quan_ly','nhap_lieu','may')
  on conflict (may) do update set lan_cuoi = now(), phien_ban = excluded.phien_ban;
$$;

create or replace function public.bao_xong(p_id bigint, p_loi text default null) returns void
language plpgsql security definer set search_path = public as $$
declare v viec_thu_muc;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu','may') then raise exception 'Bạn không có quyền'; end if;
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

-- Hien chi co 1 tai khoan nhap_lieu: tai khoan may noi bo
update public.nhan_vien set vai_tro = 'may' where vai_tro = 'nhap_lieu';

select json_build_object('may', (select count(*) from public.nhan_vien where vai_tro='may'),
                         'quan_ly', (select count(*) from public.nhan_vien where vai_tro='quan_ly'),
                         'nhap_lieu_con', (select count(*) from public.nhan_vien where vai_tro='nhap_lieu')) as ket_qua;

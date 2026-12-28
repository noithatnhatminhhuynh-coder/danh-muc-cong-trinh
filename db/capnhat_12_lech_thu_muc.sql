-- 28/12/2026: phat hien cong trinh bi keo tha thu muc bang tay trong Explorer.
-- So cay_thu_muc (app thu muc gui len) voi danh muc. Chi BAO, quan ly bam xac nhan moi cap nhat.

-- nap_cay: ghi them thoi diem gui cay (de bo qua cong trinh vua chuyen tren web sau lan gui cay)
create or replace function public.nap_cay(p_may text, p_ds jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if vai_tro_toi() not in ('quan_ly','nhap_lieu','may') then raise exception 'Bạn không có quyền'; end if;
  if jsonb_typeof(p_ds) <> 'array' or jsonb_array_length(p_ds) = 0 then raise exception 'Cây thư mục trống'; end if;
  delete from cay_thu_muc where true;
  insert into cay_thu_muc(duong_dan, ten, cha, cap, so_file)
  select x.d,
         regexp_replace(x.d, '^.*\\', ''),
         coalesce(substring(x.d from '^(.*)\\[^\\]*$'), ''),
         length(x.d) - length(replace(x.d, '\', '')) + 1,
         coalesce(x.f, 0)
  from jsonb_to_recordset(p_ds) as x(d text, f int)
  where x.d is not null and x.d <> '' and x.d !~ '(^|\\)\.\.(\\|$)'
  on conflict (duong_dan) do nothing;
  get diagnostics n = row_count;
  insert into cai_dat(khoa, gia_tri) values ('cay_cap_nhat', to_char(now() at time zone 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY HH24:MI') || ' · ' || p_may)
  on conflict (khoa) do update set gia_tri = excluded.gia_tri;
  insert into cai_dat(khoa, gia_tri) values ('cay_luc', now()::text)
  on conflict (khoa) do update set gia_tri = excluded.gia_tri;
  return n;
end $$;

-- Thu muc cong trinh tim thay trong cay: ten bat dau bang "MA_", nam ngay trong thu muc trang thai
-- (hoac trang thai\NAM). Bo qua 99_TAM, _CU... vi khong phai thu muc trang thai.
create or replace view public.v_thu_muc_that as
select (regexp_match(k.ten, '^([0-9]{4}-[0-9]{3,})_'))[1] as ma, k.duong_dan, k.ten, t.ten as trang_thai
from public.cay_thu_muc k
join public.trang_thai t on t.thu_muc = split_part(k.duong_dan, '\', 1)
where k.ten ~ '^[0-9]{4}-[0-9]{3,}_'
  and (k.cha = t.thu_muc or (k.cap = 3 and split_part(k.cha, '\', 1) = t.thu_muc and k.cha ~ '\\[0-9]{4}$'));
alter view public.v_thu_muc_that set (security_invoker = true);
grant select on public.v_thu_muc_that to authenticated;

-- Cong trinh co thu muc that khac voi danh muc (chi quan ly goi)
create or replace function public.ds_lech_thu_muc()
returns table(ma text, ten_ngan text, trang_thai text, thu_muc_dm text, thu_muc_that text, trang_thai_that text, so_noi int, ds_noi text)
language sql stable security invoker set search_path = public as $$
  with luc as (select coalesce((select gia_tri::timestamptz from cai_dat where khoa = 'cay_luc'), '-infinity'::timestamptz) as t),
  g as (
    select c.ma, c.ten_ngan, c.trang_thai,
           coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai)) as thu_muc_dm,
           min(v.duong_dan) as thu_muc_that, min(v.trang_thai) as trang_thai_that, count(*)::int as so_noi,
           string_agg(v.duong_dan, ' | ' order by v.duong_dan) as ds_noi,
           bool_or(v.duong_dan = coalesce(c.thu_muc, thu_muc_du_kien(c.ma, c.doi_tac, c.ten_ngan, c.trang_thai))) as co_dung
    from cong_trinh c join v_thu_muc_that v on v.ma = c.ma
    where vai_tro_toi() = 'quan_ly'
      -- dang co viec thu muc (chuyen / doi ten / xoa...) thi chua so
      and not exists (select 1 from viec_thu_muc w where w.ma = c.ma and w.tinh_trang in ('cho','dang_lam','loi'))
      -- vua lam viec thu muc sau lan gui cay cuoi: cay chua kip moi, chua so
      and not exists (select 1 from viec_thu_muc w, luc where w.ma = c.ma and w.xong_luc > luc.t)
    group by c.ma, c.ten_ngan, c.trang_thai, c.thu_muc, c.doi_tac
  )
  select ma, ten_ngan, trang_thai, thu_muc_dm, thu_muc_that, trang_thai_that, so_noi, ds_noi
  from g where so_noi > 1 or not co_dung
  order by ma;
$$;
grant execute on function public.ds_lech_thu_muc() to authenticated;

-- Quan ly xac nhan: danh muc ghi theo thu muc that (trang thai, duong dan; ten/doi tac neu ten thu muc doi)
create or replace function public.ghi_nhan_thu_muc(p_ma text, p_duong text) returns text
language plpgsql security definer set search_path = public as $$
declare v v_thu_muc_that; c cong_trinh; m text[]; v_dt text; v_ten text; v_xong_cu boolean; v_xong_moi boolean;
begin
  if vai_tro_toi() <> 'quan_ly' then raise exception 'Chỉ quản lý cập nhật được'; end if;
  select * into v from v_thu_muc_that where duong_dan = p_duong and ma = p_ma;
  if not found then raise exception 'Không thấy thư mục này trong cây thư mục mới nhất, tải lại trang rồi thử lại'; end if;
  select * into c from cong_trinh where ma = p_ma for update;
  if not found then raise exception 'Không có công trình %', p_ma; end if;
  if exists (select 1 from viec_thu_muc w where w.ma = p_ma and w.tinh_trang in ('cho','dang_lam','loi')) then
    raise exception 'Công trình đang có việc thư mục chưa xong'; end if;
  -- ten thu muc MA_XX_TEN-NGAN: lay doi tac + ten ngan neu hop le, khong thi giu nguyen
  m := regexp_match(v.ten, '^[0-9]{4}-[0-9]{3,}_([A-Z]{2})_([A-Z0-9]+(-[A-Z0-9]+)*)$');
  v_dt := c.doi_tac; v_ten := c.ten_ngan;
  if m is not null and exists (select 1 from doi_tac where ma = m[1]) then v_dt := m[1]; v_ten := m[2]; end if;
  select da_xong into v_xong_cu from trang_thai where ten = c.trang_thai;
  select da_xong into v_xong_moi from trang_thai where ten = v.trang_thai;
  update cong_trinh set
    thu_muc = v.duong_dan, trang_thai = v.trang_thai, doi_tac = v_dt, ten_ngan = v_ten,
    ngay_hoan_thanh = case when v.trang_thai = 'Hoàn thành' then coalesce(case when v_xong_cu then ngay_hoan_thanh end, current_date)
                           when v_xong_moi then ngay_hoan_thanh else null end,
    cap_nhat_luc = now(), cap_nhat_boi = ten_toi() || ' (theo thư mục)'
  where ma = p_ma;
  return v.trang_thai;
end $$;
revoke execute on function public.ghi_nhan_thu_muc(text, text) from anon, public;
grant execute on function public.ghi_nhan_thu_muc(text, text) to authenticated;

select json_build_object('thu_muc_cong_trinh', (select count(*) from public.v_thu_muc_that)) as ket_qua;

"""Chuyen du lieu tu file DANH MUC CONG TRINH v4 (.xlsx/.xlsm) sang lenh SQL nap vao Supabase.

Cach dung:  python xuat_du_lieu.py "DANH MUC CONG TRINH v4.xlsm" du_lieu.sql
Roi mo Supabase > SQL Editor, dan noi dung du_lieu.sql va bam Run (chay sau schema.sql).
Chay lai an toan: dong da co se duoc ghi de bang du lieu moi nhat tu Excel.
"""
import datetime as dt
import re
import sys

import openpyxl


def q(v):
    """Gia tri Python -> literal SQL."""
    if v is None or (isinstance(v, str) and (v.strip() == "" or v.startswith("="))):
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, (dt.datetime, dt.date)):
        return "'" + v.strftime("%Y-%m-%d") + "'"
    return "'" + str(v).replace("'", "''") + "'"


def so(v):
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        return v
    return None


def ngay(v):
    return v if isinstance(v, (dt.datetime, dt.date)) else None


def bang(wb, ten_trang, ten_bang):
    ws = wb[ten_trang]
    t = ws.tables[ten_bang]
    rows = list(ws[t.ref])
    tieu_de = [c.value for c in rows[0]]
    for r in rows[1:]:
        d = dict(zip(tieu_de, [c.value for c in r]))
        if d.get(tieu_de[0]) not in (None, ""):
            yield d


def main(nguon, dich):
    wb = openpyxl.load_workbook(nguon, data_only=False)
    out = ["begin;"]

    # Doi tac: CAI DAT cot E "MA - Ten"
    cd = wb["CAI DAT"]
    stt = 0
    for (v,) in cd.iter_rows(min_row=7, max_row=80, min_col=5, max_col=5, values_only=True):
        if isinstance(v, str) and re.match(r"^[A-Z]{2} - ", v):
            stt += 1
            out.append(
                f"insert into doi_tac(ma, ten, thu_tu) values ({q(v[:2])}, {q(v[5:].strip())}, {stt}) "
                "on conflict (ma) do update set ten = excluded.ten, thu_tu = excluded.thu_tu;")

    # Trang thai: ten thu muc dang dung trong file (CAI DAT A7:C10)
    for ten, tm, nam in cd.iter_rows(min_row=7, max_row=10, min_col=1, max_col=3, values_only=True):
        if ten and tm:
            out.append(f"update trang_thai set thu_muc = {q(tm)}, theo_nam = {q(nam == 'Có')} where ten = {q(ten)};")

    # Cong trinh
    n_ct = 0
    for d in bang(wb, "DANH MUC", "DanhMuc"):
        dt_ma = str(d.get("Đối tác") or "KL")[:2]
        out.append(f"insert into doi_tac(ma, ten) values ({q(dt_ma)}, {q(str(d.get('Đối tác') or dt_ma)[5:] or dt_ma)}) "
                   "on conflict (ma) do nothing;")
        cot = ["ma", "ten_ngan", "doi_tac", "trang_thai", "ngay_tao", "khach_hang", "dien_thoai",
               "dia_chi", "han_ban_giao", "phu_trach", "ghi_chu", "cau_truc", "ngay_hoan_thanh",
               "duong_dan_cu", "dung_luong_mb", "cap_nhat_boi"]
        gt = [d["Mã"], d["Tên ngắn"], dt_ma, d["Trạng thái"], ngay(d.get("Ngày tạo")) or dt.date.today(),
              d.get("Khách hàng"), d.get("Điện thoại"), d.get("Địa chỉ công trình"), ngay(d.get("Hạn bàn giao")),
              d.get("Người phụ trách"), d.get("Ghi chú"), d.get("Cấu trúc") or "Đầy đủ",
              ngay(d.get("Ngày hoàn thành")), d.get("Đường dẫn cũ"), so(d.get("Dung lượng MB")), "chuyển từ Excel"]
        cap_nhat = ", ".join(f"{c} = excluded.{c}" for c in cot[1:])
        out.append(f"insert into cong_trinh({', '.join(cot)}) values ({', '.join(q(x) for x in gt)}) "
                   f"on conflict (ma) do update set {cap_nhat};")
        n_ct += 1

    # Don hang
    n_dh = 0
    for d in bang(wb, "DON HANG", "DonHang"):
        cot = ["ma_dh", "ma_ct", "khach_hang", "hang_muc", "ngay_bat_dau", "ngay_ket_thuc",
               "gia_tri_truoc_vat", "vat", "tien_vat_nhap", "muc_chac_chan", "ma_cu", "ghi_chu",
               "so_du_tai_moc", "da_doi_chieu"]
        gt = [d["Mã ĐH"], d.get("Mã CT"), d.get("Khách hàng"), d.get("Hạng mục"), ngay(d.get("Ngày bắt đầu")),
              ngay(d.get("Ngày kết thúc")), so(d.get("Giá trị trước VAT")), so(d.get("VAT %")), so(d.get("Tiền VAT")),
              d.get("Mức chắc chắn"), d.get("Mã cũ"), d.get("Ghi chú"), so(d.get("Số dư tại mốc")),
              str(d.get("Đã đối chiếu") or "").strip().lower() == "x"]
        cap_nhat = ", ".join(f"{c} = excluded.{c}" for c in cot[1:])
        out.append(f"insert into don_hang({', '.join(cot)}) values ({', '.join(q(x) for x in gt)}) "
                   f"on conflict (ma_dh) do update set {cap_nhat};")
        n_dh += 1

    # Thanh toan: xoa het roi nap lai (khong co khoa tu nhien)
    out.append("delete from thanh_toan;")
    n_tt = 0
    for d in bang(wb, "THANH TOAN", "ThanhToan"):
        cot = ["ma_dh", "dot", "noi_dung", "ty_le_pt", "phai_thu", "han_thu", "ngay_thu", "da_thu", "hinh_thuc", "ghi_chu"]
        gt = [d["Mã ĐH"], so(d.get("Đợt")), d.get("Nội dung"), so(d.get("Tỷ lệ %")), so(d.get("Phải thu")),
              ngay(d.get("Hạn thu")), ngay(d.get("Ngày thu")), so(d.get("Đã thu")), d.get("Hình thức"), d.get("Ghi chú")]
        out.append(f"insert into thanh_toan({', '.join(cot)}) values ({', '.join(q(x) for x in gt)});")
        n_tt += 1

    out.append("commit;")
    with open(dich, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    print(f"Đã xuất {n_ct} công trình, {n_dh} đơn hàng, {n_tt} đợt thanh toán -> {dich}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "du_lieu.sql")

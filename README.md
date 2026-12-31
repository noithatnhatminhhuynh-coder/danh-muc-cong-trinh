# Danh mục công trình

App nội bộ thay file Excel `DANH MUC CONG TRINH v4.xlsm`.

- `docs/` giao diện web (GitHub Pages). `config.js` chứa địa chỉ Supabase và khoá công khai (publishable key), không phải bí mật.
- `docs/doc-excel.js` đọc file báo giá / phụ lục / quyết toán .xlsx ngay trong trình duyệt để lấy giá trị và từng món; `docs/exceljs-4.4.0.min.js` là thư viện ExcelJS (npm, MIT). Không đọc được .xls cũ.
- `docs/phong-chu/` phông chữ Be Vietnam Pro (gói npm @fontsource/be-vietnam-pro, giấy phép SIL OFL trong thư mục).
- `db/schema.sql` cấu trúc cơ sở dữ liệu, phân quyền, các thao tác (tạo công trình, chuyển trạng thái...). Chạy trong Supabase > SQL Editor.
- `thu-muc/` app thư mục chạy trên máy Windows: nhận lệnh từ web rồi tạo / chuyển / đổi tên thư mục hồ sơ trong OneDrive. Cài bằng `CaiDat.cmd`.
- `cong-cu/xuat_du_lieu.py` chuyển dữ liệu từ file Excel sang lệnh SQL.

Dữ liệu công trình không nằm trong kho này.

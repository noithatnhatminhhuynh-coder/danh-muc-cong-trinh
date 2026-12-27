# Cai app thu muc tren may nay (chay 1 lan). Chay qua CaiDat.cmd.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
$nguon = $PSScriptRoot
$app = Join-Path $env:APPDATA 'NhatMinhThuMuc'
[void][IO.Directory]::CreateDirectory($app)
$cauHinhCu = Join-Path $app 'cauhinh.json'
$cu = if (Test-Path $cauHinhCu) { Get-Content $cauHinhCu -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
$mac = Get-Content (Join-Path $nguon 'macdinh.json') -Raw -Encoding UTF8 | ConvertFrom-Json

Write-Host '=== CÀI APP THƯ MỤC HỒ SƠ ===' -ForegroundColor Cyan
# Thu muc goc: tu tim
$goiY = @('C:\Users\User\OneDrive\Attachments', 'D:\OneDrive\Attachments', (Join-Path $env:OneDrive 'Attachments')) |
    Where-Object { $_ -and (Test-Path (Join-Path $_ '00_QUY TAC VA MAU')) } | Select-Object -First 1
if ($cu) { $goiY = $cu.ThuMucGoc }
$goc = Read-Host ("Thư mục gốc chứa hồ sơ [Enter = $goiY]")
if (-not $goc) { $goc = $goiY }
if (-not (Test-Path $goc)) { throw "Không thấy thư mục $goc" }
$email = Read-Host ("Email tài khoản app thư mục [Enter = $($mac.Email)]")
if (-not $email) { $email = $mac.Email }
$mk = Read-Host 'Mật khẩu tài khoản đó' -AsSecureString
$mkRo = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($mk))
$maHoa = [Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($mkRo), $null, 'CurrentUser'))

@{
    SupabaseUrl = $mac.SupabaseUrl; SupabaseKey = $mac.SupabaseKey; DiaChiWeb = $mac.DiaChiWeb
    Email = $email; MatKhauMaHoa = $maHoa; ThuMucGoc = $goc; ThuMucMau = '00_QUY TAC VA MAU'
} | ConvertTo-Json | Set-Content -LiteralPath $cauHinhCu -Encoding UTF8

# Thu dang nhap
try {
    $b = [Text.Encoding]::UTF8.GetBytes((@{ email = $email; password = $mkRo } | ConvertTo-Json))
    Invoke-RestMethod -Method POST -Uri ($mac.SupabaseUrl.TrimEnd('/') + '/auth/v1/token?grant_type=password') -Headers @{ apikey = $mac.SupabaseKey } -Body $b -ContentType 'application/json' | Out-Null
    Write-Host 'Đăng nhập thử: OK' -ForegroundColor Green
} catch { Write-Host ('Đăng nhập thử LỖI: ' + $_.Exception.Message) -ForegroundColor Red; Read-Host 'Enter để thoát'; exit 1 }

# Chep file app
Copy-Item (Join-Path $nguon 'AppThuMuc.ps1'), (Join-Path $nguon 'MoHoSo.ps1') $app -Force
$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"

# Giao thuc nhatminh-hoso: de nut "Mo ho so" tren web mo duoc thu muc
$k = 'HKCU:\Software\Classes\nhatminh-hoso'
New-Item -Path "$k\shell\open\command" -Force | Out-Null
Set-ItemProperty -Path $k -Name '(default)' -Value 'URL:Mo ho so cong trinh'
Set-ItemProperty -Path $k -Name 'URL Protocol' -Value ''
Set-ItemProperty -Path "$k\shell\open\command" -Name '(default)' -Value "`"$ps`" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$app\MoHoSo.ps1`" `"%1`""
# (app thu muc 1.4+ tu doi lenh nay sang wscript + MoHoSo.vbs de khong bat cua so CMD)

# Tu chay khi bat may
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'App thu muc ho so.lnk'
$sh = New-Object -ComObject WScript.Shell
$s = $sh.CreateShortcut($lnk)
$s.TargetPath = $ps
$s.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$app\AppThuMuc.ps1`""
$s.WindowStyle = 7
$s.Save()

# Chay luon
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*AppThuMuc.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Start-Process $lnk
Write-Host "Xong. Biểu tượng app thư mục hiện cạnh đồng hồ (góc phải dưới)." -ForegroundColor Green
Read-Host 'Enter để đóng'

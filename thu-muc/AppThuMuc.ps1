# =====================================================================
# APP THU MUC - chay ngam tren may nha / may xuong (bieu tuong canh dong ho)
# Nhan lenh tu app web: tao / chuyen / doi ten / bo sung thu muc ho so
# trong thu muc goc OneDrive cua may nay, roi bao ket qua.
# Cai dat: chay CaiDat.cmd (1 lan moi may).
# =====================================================================
$PhienBan = '1.5'
$ErrorActionPreference = 'Stop'
$KiemThu = [bool]$env:NM_KIEM_THU   # chi dung khi kiem thu tu dong
if (-not $KiemThu) { Add-Type -AssemblyName System.Windows.Forms, System.Drawing, System.Security }
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
$DiaChiCapNhat = 'https://raw.githubusercontent.com/noithatnhatminhhuynh-coder/danh-muc-cong-trinh/main/thu-muc/'

$ThuMucApp = if ($KiemThu) { $env:NM_KIEM_THU } else { Join-Path $env:APPDATA 'NhatMinhThuMuc' }
$FileCauHinh = Join-Path $ThuMucApp 'cauhinh.json'
$FileNhatKy = Join-Path $ThuMucApp 'nhatky.txt'

function GhiNhatKy([string]$s) {
    try {
        $dong = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '  ' + $s
        Add-Content -LiteralPath $FileNhatKy -Value $dong -Encoding UTF8
        if ((Get-Item -LiteralPath $FileNhatKy).Length -gt 2MB) {
            Move-Item -LiteralPath $FileNhatKy ($FileNhatKy + '.cu') -Force
        }
    } catch {}
}

# ---- chi 1 ban chay tren 1 may ----
$mutex = New-Object System.Threading.Mutex($false, 'Global\NhatMinhAppThuMuc')
# doi toi 20s: ban cu vua tu cap nhat co the chua thoat han
function LayMutex([int]$ms) { try { return $mutex.WaitOne($ms) } catch [System.Threading.AbandonedMutexException] { return $true } }
if (-not $KiemThu -and -not (LayMutex 20000)) {
    # ban cu bi ket (an bieu tuong nhung khong thoat): tat no roi chay ban nay
    try {
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
            Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*AppThuMuc.ps1*' } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    } catch {}
    if (-not (LayMutex 15000)) { GhiNhatKy 'Không khởi động được: app khác vẫn đang chạy'; exit }
}

$CH = Get-Content -LiteralPath $FileCauHinh -Raw -Encoding UTF8 | ConvertFrom-Json
$MatKhau = if ($KiemThu) { $CH.MatKhauMaHoa } else { [Text.Encoding]::UTF8.GetString(
    [Security.Cryptography.ProtectedData]::Unprotect([Convert]::FromBase64String($CH.MatKhauMaHoa), $null, 'CurrentUser')) }
$Goc = $CH.ThuMucGoc.TrimEnd('\')
$TenMay = if ($env:COMPUTERNAME) { $env:COMPUTERNAME } else { [Environment]::MachineName }

# ---------------- Goi Supabase ----------------
$script:Token = $null; $script:Refresh = $null; $script:HetHan = [datetime]::MinValue

function GoiApi([string]$method, [string]$duong, $than, [switch]$KhongToken) {
    $h = @{ apikey = $CH.SupabaseKey }
    if (-not $KhongToken) { $h.Authorization = 'Bearer ' + $script:Token }
    $tham = @{ Method = $method; Uri = ($CH.SupabaseUrl.TrimEnd('/') + $duong); Headers = $h; TimeoutSec = 30 }
    if ($null -ne $than) {
        $tham.Body = [Text.Encoding]::UTF8.GetBytes(($than | ConvertTo-Json -Depth 5 -Compress))
        $tham.ContentType = 'application/json; charset=utf-8'
    }
    Invoke-RestMethod @tham
}

function DangNhap {
    if ($script:Token -and (Get-Date) -lt $script:HetHan) { return }
    $kq = $null
    if ($script:Refresh) {
        try { $kq = GoiApi POST '/auth/v1/token?grant_type=refresh_token' @{ refresh_token = $script:Refresh } -KhongToken } catch { $kq = $null }
    }
    if (-not $kq) { $kq = GoiApi POST '/auth/v1/token?grant_type=password' @{ email = $CH.Email; password = $MatKhau } -KhongToken }
    $script:Token = $kq.access_token
    $script:Refresh = $kq.refresh_token
    $script:HetHan = (Get-Date).AddSeconds([int]$kq.expires_in - 120)
}

function Rpc([string]$ten, $than) { DangNhap; GoiApi POST ('/rest/v1/rpc/' + $ten) $than }

# ---------------- Xu ly thu muc ----------------
function DuongDanThat([string]$tuongDoi) {
    if ([string]::IsNullOrWhiteSpace($tuongDoi)) { throw 'Đường dẫn trống' }
    if ($tuongDoi -match '(^|\\)\.\.(\\|$)' -or $tuongDoi -match '^[\\/]' -or $tuongDoi -match ':') {
        throw ('Đường dẫn không hợp lệ: ' + $tuongDoi)
    }
    Join-Path $Goc $tuongDoi.Replace('\', [IO.Path]::DirectorySeparatorChar)
}

function TaoFileTinhGia([string]$thuMuc, [string]$ma) {
    $tg = Get-ChildItem -LiteralPath $thuMuc -Directory | Where-Object { $_.Name -like '*TINH GIA*' } | Select-Object -First 1
    if (-not $tg) { return }
    if (Get-ChildItem -LiteralPath $tg.FullName -File -Filter ($ma + '_TG_*') -ErrorAction SilentlyContinue) { return }
    $dich = Join-Path $tg.FullName ($ma + '_TG_Tinh-gia_v01_' + (Get-Date -Format 'yyMMdd') + '.xlsx')
    $mau = Join-Path $Goc ($CH.ThuMucMau + '\MAU TINH GIA.xlsx')
    if (Test-Path -LiteralPath $mau) { Copy-Item -LiteralPath $mau $dich; return }
    # Khong co mau: tao file trang bang Excel (neu may co Excel)
    try {
        $xl = New-Object -ComObject Excel.Application
        $xl.DisplayAlerts = $false
        $wb = $xl.Workbooks.Add()
        $wb.Worksheets.Item(1).Name = 'TINH GIA'
        $wb.SaveAs($dich, 51)
        $wb.Close($false); $xl.Quit()
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($xl)
    } catch { GhiNhatKy ('Không tạo được file tính giá: ' + $_.Exception.Message) }
}

function TaoThuMucCon([string]$thuMuc, $ds) {
    foreach ($con in @($ds)) {
        if ($con) { [void][IO.Directory]::CreateDirectory((Join-Path $thuMuc $con)) }
    }
}

function DiChuyen([string]$tu, [string]$den) {
    if (Test-Path -LiteralPath $tu) {
        if (Test-Path -LiteralPath $den) { throw ('Đã có sẵn thư mục cùng tên ở nơi đến: ' + $den) }
        [void][IO.Directory]::CreateDirectory((Split-Path $den -Parent))
        try { [IO.Directory]::Move($tu, $den) }
        catch {
            throw ('Không chuyển được thư mục, dữ liệu giữ nguyên. Thường do có file đang mở (Excel, SketchUp, PDF...) hoặc OneDrive đang đồng bộ. Đóng file rồi bấm Thử lại. (' + $_.Exception.InnerException.Message + $_.Exception.Message + ')')
        }
    } elseif (-not (Test-Path -LiteralPath $den)) {
        throw ('Không tìm thấy thư mục cũ: ' + $tu + '. Có thể bấm "Vẫn đổi, bỏ qua thư mục".')
    }
    # tu khong con, den da co: may khac da lam roi -> coi nhu xong
}

function LamViec($v) {
    $den = DuongDanThat $v.den
    switch ($v.loai) {
        'tao' {
            [void][IO.Directory]::CreateDirectory($den)
            TaoThuMucCon $den $v.thu_muc_con
            TaoFileTinhGia $den $v.ma
        }
        'bo_sung' {
            [void][IO.Directory]::CreateDirectory($den)
            TaoThuMucCon $den $v.thu_muc_con
            TaoFileTinhGia $den $v.ma
        }
        'chuyen'  { DiChuyen (DuongDanThat $v.tu) $den }
        'doi_ten' { DiChuyen (DuongDanThat $v.tu) $den }
        'xoa' {
            # Khong xoa han: chuyen vao 99_TAM - CHO PHAN LOAI\DA XOA. Khong thay thu muc cu thi coi nhu xong.
            $tu = DuongDanThat $v.tu
            if (Test-Path -LiteralPath $tu) { DiChuyen $tu $den }
        }
        default   { throw ('Loại việc lạ: ' + $v.loai) }
    }
}

# ---------------- Tu cap nhat tu GitHub ----------------
$script:LanCapNhat = [datetime]::MinValue
function TuCapNhat {
    if (((Get-Date) - $script:LanCapNhat).TotalHours -lt 6) { return }
    $script:LanCapNhat = Get-Date
    try {
        $wc = New-Object Net.WebClient
        $wc.Encoding = [Text.Encoding]::UTF8
        $moi = $wc.DownloadString($DiaChiCapNhat + 'AppThuMuc.ps1?t=' + [DateTime]::Now.Ticks)
        if ($moi -notmatch "\`$PhienBan = '([0-9.]+)'") { return }
        $pbMoi = $Matches[1]
        if ($pbMoi -eq $PhienBan) { return }
        $loi = $null
        [void][System.Management.Automation.Language.Parser]::ParseInput($moi, [ref]$null, [ref]$loi)
        if ($loi.Count -gt 0) { GhiNhatKy ('Bản mới ' + $pbMoi + ' bị lỗi cú pháp, bỏ qua'); return }
        $moHoSo = $wc.DownloadString($DiaChiCapNhat + 'MoHoSo.ps1?t=' + [DateTime]::Now.Ticks)
        $bom = New-Object Text.UTF8Encoding($true)
        [IO.File]::WriteAllText((Join-Path $ThuMucApp 'MoHoSo.ps1'), $moHoSo, $bom)
        [IO.File]::WriteAllText((Join-Path $ThuMucApp 'AppThuMuc.ps1'), $moi, $bom)
        GhiNhatKy ('Tự cập nhật ' + $PhienBan + ' -> ' + $pbMoi + ', khởi động lại')
        $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
        Start-Process $ps -ArgumentList ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "' + (Join-Path $ThuMucApp 'AppThuMuc.ps1') + '"') -WindowStyle Hidden
        $script:DangThoat = $true
        $Bieu.Visible = $false
        [System.Windows.Forms.Application]::Exit()   # vong lap dung, cuoi script tra mutex cho ban moi
    } catch { GhiNhatKy ('Không kiểm tra được bản mới: ' + $_.Exception.Message) }
}

# ---------------- Cay thu muc (trang THU MUC tren app web) ----------------
# Quet ten thu muc + so file trong thu muc goc (khong doc noi dung file), gui len khi co thay doi.
$script:LanCay = [datetime]::MinValue
$script:MaCay = ''
function QuetCay {
    $ds = New-Object System.Collections.Generic.List[object]
    $ngan = New-Object System.Collections.Generic.Stack[string]
    $ngan.Push($Goc)
    $dai = $Goc.Length + 1
    while ($ngan.Count -gt 0) {
        $tm = $ngan.Pop()
        try { $con = [IO.Directory]::GetDirectories($tm) } catch { continue }
        foreach ($c in $con) {
            try {
                $ten = [IO.Path]::GetFileName($c)
                if ($ten.StartsWith('.') -or $ten.StartsWith('~')) { continue }
                $tt = [IO.File]::GetAttributes($c)
                if (($tt -band [IO.FileAttributes]::Hidden) -or ($tt -band [IO.FileAttributes]::System)) { continue }
                $f = 0; try { $f = [IO.Directory]::GetFiles($c).Length } catch {}
                $ds.Add([pscustomobject]@{ d = $c.Substring($dai).Replace('/', '\'); f = $f })
                $ngan.Push($c)
            } catch {}
        }
        if ($ds.Count -gt 20000) { break }
    }
    return ,$ds
}
function GuiCay([switch]$Ngay) {
    if (-not $Ngay -and ((Get-Date) - $script:LanCay).TotalMinutes -lt 15) { return }
    $script:LanCay = Get-Date
    try {
        $ds = QuetCay
        if ($ds.Count -eq 0) { return }
        $chuoi = ($ds | ForEach-Object { $_.d + '|' + $_.f }) -join "`n"
        $md5 = [Security.Cryptography.MD5]::Create()
        $ma = [BitConverter]::ToString($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($chuoi)))
        if (-not $Ngay -and $ma -eq $script:MaCay) { return }
        $n = Rpc 'nap_cay' @{ p_may = $TenMay; p_ds = $ds.ToArray() }
        $script:MaCay = $ma
        GhiNhatKy ('Gửi cây thư mục: ' + $n + ' thư mục')
    } catch { GhiNhatKy ('Không gửi được cây thư mục: ' + $_.Exception.Message) }
}

# ---------------- Sao luu moi tuan ----------------
# Chi may ghi trong cai_dat.may_sao_luu lam (server quyet dinh: can_sao_luu). Moi ban la 1 file zip gom:
#   dulieu.json  nguyen van du lieu server tra ve, dung de phuc hoi
#   *.csv        tung bang, mo bang Excel de xem
$ThuMucSaoLuu = Join-Path $Goc ('00_QUY TAC VA MAU\_SAO LUU\APP WEB'.Replace('\', [IO.Path]::DirectorySeparatorChar))
$GiuNgay = 92; $GiuItNhat = 4
$script:LanSaoLuu = [datetime]::MinValue

# ConvertFrom-Json cua Windows PowerShell 5.1 gioi han 2 MB nen dung thang JavaScriptSerializer
function DocJson([string]$s) {
    if ($PSVersionTable.PSVersion.Major -ge 6) { return ($s | ConvertFrom-Json -AsHashtable) }
    Add-Type -AssemblyName System.Web.Extensions
    $js = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $js.MaxJsonLength = [int]::MaxValue
    return $js.DeserializeObject($s)
}

function DonSaoLuuCu {
    $ds = @(Get-ChildItem -LiteralPath $ThuMucSaoLuu -File | Where-Object { $_.Name -match '^SAO-LUU_\d{4}-\d{2}-\d{2}\.zip$' } | Sort-Object Name -Descending)
    $moc = 'SAO-LUU_' + (Get-Date).AddDays(-$GiuNgay).ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture) + '.zip'
    foreach ($f in @($ds | Select-Object -Skip $GiuItNhat)) {
        if ([string]::CompareOrdinal($f.Name, $moc) -lt 0) { Remove-Item -LiteralPath $f.FullName -Force; GhiNhatKy ('Xoá bản sao lưu cũ ' + $f.Name) }
    }
}

function SaoLuu {
    if (((Get-Date) - $script:LanSaoLuu).TotalMinutes -lt 60) { return }
    $script:LanSaoLuu = Get-Date
    $tam = Join-Path $ThuMucApp 'saoluu_tam'
    try {
        if ((Rpc 'can_sao_luu' @{ p_may = $TenMay }) -ne $true) { return }
        $ProgressPreference = 'SilentlyContinue'   # thanh tien do lam Invoke-WebRequest cham han
        if (Test-Path -LiteralPath $tam) { Remove-Item -LiteralPath $tam -Recurse -Force }
        [void][IO.Directory]::CreateDirectory($tam)
        $json = Join-Path $tam 'dulieu.json'
        $h = @{ apikey = $CH.SupabaseKey; Authorization = 'Bearer ' + $script:Token }
        Invoke-WebRequest -UseBasicParsing -Method POST -Uri ($CH.SupabaseUrl.TrimEnd('/') + '/rest/v1/rpc/sao_luu') -Headers $h -Body '{}' -ContentType 'application/json; charset=utf-8' -TimeoutSec 120 -OutFile $json
        $d = DocJson ([IO.File]::ReadAllText($json, [Text.Encoding]::UTF8))
        $bom = New-Object Text.UTF8Encoding($true)
        $tong = 0
        foreach ($t in @($d['so_dong'].Keys)) {
            $dong = @($d['bang'][$t])
            if ($dong.Count -ne [int]$d['so_dong'][$t]) { throw ('Bảng ' + $t + ' thiếu dòng') }
            $tong += $dong.Count
            if ($dong.Count -eq 0) { continue }
            $hang = foreach ($x in $dong) {
                $o = [ordered]@{}
                foreach ($k in $x.Keys) {
                    $v = $x[$k]
                    $o[$k] = if ($null -ne $v -and $v -isnot [string] -and $v -is [Collections.IEnumerable]) { ConvertTo-Json -InputObject $v -Depth 9 -Compress } else { $v }
                }
                [pscustomobject]$o
            }
            [IO.File]::WriteAllLines((Join-Path $tam ($t + '.csv')), [string[]]@($hang | ConvertTo-Csv -NoTypeInformation -UseCulture), $bom)
        }
        if (@($d['bang']['cong_trinh']).Count -eq 0) { throw 'Danh mục trống, không sao lưu' }
        $ten = 'SAO-LUU_' + (Get-Date).ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture) + '.zip'
        $zip = Join-Path $ThuMucApp $ten
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::CreateFromDirectory($tam, $zip)
        [void][IO.Directory]::CreateDirectory($ThuMucSaoLuu)
        $dich = Join-Path $ThuMucSaoLuu $ten
        Copy-Item -LiteralPath $zip -Destination $dich -Force
        if ((Get-FileHash -LiteralPath $zip).Hash -ne (Get-FileHash -LiteralPath $dich).Hash) { throw 'File chép sang OneDrive không khớp' }
        Remove-Item -LiteralPath $zip -Force
        Rpc 'bao_sao_luu' @{ p_may = $TenMay; p_file = $ten } | Out-Null
        GhiNhatKy ('Sao lưu ' + $ten + ': ' + $tong + ' dòng')
        DonSaoLuuCu
    } catch {
        GhiNhatKy ('Không sao lưu được: ' + $_.Exception.Message)
        $Bieu.ShowBalloonTip(5000, 'Thư mục hồ sơ: chưa sao lưu được', ($_.Exception.Message + ' Một tiếng nữa app tự thử lại.'), 'Warning')
    } finally {
        if (Test-Path -LiteralPath $tam) { Remove-Item -LiteralPath $tam -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

# ---------------- Giao thuc nhatminh-hoso khong bat cua so CMD ----------------
# Mo qua wscript (khong co cua so) -> powershell an -> MoHoSo.ps1
function DangKyGiaoThuc {
    try {
        $vbs = Join-Path $ThuMucApp 'MoHoSo.vbs'
        $noiDung = @(
            "' Mo ho so khong hien cua so (do app thu muc tao)",
            'Set sh = CreateObject("WScript.Shell")',
            'Set fs = CreateObject("Scripting.FileSystemObject")',
            'thuMuc = fs.GetParentFolderName(WScript.ScriptFullName)',
            'ps = sh.ExpandEnvironmentStrings("%WINDIR%") & "\System32\WindowsPowerShell\v1.0\powershell.exe"',
            'url = ""',
            'If WScript.Arguments.Count > 0 Then url = WScript.Arguments(0)',
            'sh.Run """" & ps & """ -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File """ & thuMuc & "\MoHoSo.ps1"" """ & url & """", 0, False'
        ) -join "`r`n"
        [IO.File]::WriteAllText($vbs, $noiDung, [Text.Encoding]::ASCII)
        $k = 'HKCU:\Software\Classes\nhatminh-hoso\shell\open\command'
        $lenh = '"' + $env:WINDIR + '\System32\wscript.exe" "' + $vbs + '" "%1"'
        if ((Get-ItemProperty -Path $k -ErrorAction SilentlyContinue).'(default)' -ne $lenh) {
            New-Item -Path $k -Force | Out-Null
            Set-ItemProperty -Path $k -Name '(default)' -Value $lenh
            GhiNhatKy 'Đổi nút Mở hồ sơ sang chạy ẩn (không bật cửa sổ CMD)'
        }
    } catch { GhiNhatKy ('Không đăng ký được nút Mở hồ sơ chạy ẩn: ' + $_.Exception.Message) }
}

# ---------------- Vong lap ----------------
$script:LanSong = [datetime]::MinValue
$script:Loi = $null
$script:DangChay = $false

function MotLuot {
    if ($script:DangChay -or $script:DangThoat) { return }
    $script:DangChay = $true
    try {
        if (((Get-Date) - $script:LanSong).TotalSeconds -ge 60) {
            Rpc 'bao_song' @{ p_may = $TenMay; p_phien_ban = $PhienBan } | Out-Null
            $script:LanSong = Get-Date
        }
        for ($i = 0; $i -lt 20; $i++) {
            $ds = @(Rpc 'nhan_viec' @{ p_may = $TenMay })
            if ($ds.Count -eq 0 -or -not $ds[0].id) { break }
            $v = $ds[0]
            try {
                LamViec $v
                Rpc 'bao_xong' @{ p_id = $v.id } | Out-Null
                GhiNhatKy ('XONG  #' + $v.id + ' ' + $v.loai + ' ' + $v.ma + ' -> ' + $v.den)
                $Bieu.ShowBalloonTip(3000, 'Thư mục hồ sơ', ($v.ma + ': đã ' + @{tao='tạo';chuyen='chuyển';doi_ten='đổi tên';bo_sung='bổ sung';xoa='xoá (chuyển vào 99_TAM - CHO PHAN LOAI\DA XOA)'}[$v.loai] + ' thư mục'), 'Info')
            } catch {
                $m = $_.Exception.Message
                Rpc 'bao_xong' @{ p_id = $v.id; p_loi = $m } | Out-Null
                GhiNhatKy ('LOI   #' + $v.id + ' ' + $v.loai + ' ' + $v.ma + ': ' + $m)
                $Bieu.ShowBalloonTip(5000, 'Thư mục hồ sơ: lỗi', ($v.ma + ': ' + $m), 'Warning')
            }
        }
        $script:Loi = $null
        $Bieu.Text = 'App thư mục ' + $PhienBan + ': đang chạy (' + $TenMay + ')'
        GuiCay
        SaoLuu
        if (-not $KiemThu) { TuCapNhat }
    } catch {
        if ($script:Loi -ne $_.Exception.Message) { GhiNhatKy ('Mất kết nối: ' + $_.Exception.Message) }
        $script:Loi = $_.Exception.Message
        $script:Token = $null
        $Bieu.Text = 'App thư mục: mất kết nối, đang thử lại'
    } finally { $script:DangChay = $false }
}

if ($KiemThu) {
    $script:Bieu = [pscustomobject]@{ Text = '' } | Add-Member -MemberType ScriptMethod -Name ShowBalloonTip -Value { param($a, $b, $c, $d) Write-Host "[thong bao] $b | $c" } -PassThru
    MotLuot; MotLuot
    return
}

# ---------------- Bieu tuong khay he thong ----------------
function ChayKhay {
    $script:Bieu = New-Object System.Windows.Forms.NotifyIcon
    $Bieu.Icon = [System.Drawing.SystemIcons]::Shield
    $Bieu.Text = 'App thư mục: đang khởi động'
    $Bieu.Visible = $true
    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    [void]$menu.Items.Add('Mở thư mục gốc', $null, { Start-Process explorer.exe $Goc })
    [void]$menu.Items.Add('Mở app web', $null, { if ($CH.DiaChiWeb) { Start-Process $CH.DiaChiWeb } })
    [void]$menu.Items.Add('Xem nhật ký', $null, { Start-Process notepad.exe $FileNhatKy })
    [void]$menu.Items.Add('Kiểm tra ngay', $null, { MotLuot })
    [void]$menu.Items.Add('Gửi cây thư mục ngay', $null, { GuiCay -Ngay })
    [void]$menu.Items.Add('-')
    [void]$menu.Items.Add('Thoát', $null, { $Bieu.Visible = $false; [System.Windows.Forms.Application]::Exit() })
    $Bieu.ContextMenuStrip = $menu

    $hen = New-Object System.Windows.Forms.Timer
    $hen.Interval = 10000
    $hen.Add_Tick({ MotLuot })
    $hen.Start()

    GhiNhatKy ('Khởi động phiên bản ' + $PhienBan + ' trên ' + $TenMay + ', gốc ' + $Goc)
    DangKyGiaoThuc
    MotLuot
    # vua tu cap nhat ngay luot dau (truoc khi vong lap chay): Exit() chua co tac dung, nen khong vao vong lap nua
    if (-not $script:DangThoat) { [System.Windows.Forms.Application]::Run() }
    $Bieu.Dispose()
    $mutex.ReleaseMutex()
}
ChayKhay

# Mo thu muc ho so khi bam "Mo ho so" tren app web (giao thuc nhatminh-hoso:)
param([string]$Url)
Add-Type -AssemblyName System.Windows.Forms
$CH = Get-Content -LiteralPath (Join-Path $env:APPDATA 'NhatMinhThuMuc\cauhinh.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$Goc = $CH.ThuMucGoc.TrimEnd('\')
$tuongDoi = [Uri]::UnescapeDataString(($Url -replace '^nhatminh-hoso:', '')).Trim('/').Replace('/', '\')
if ($tuongDoi -match '(^|\\)\.\.(\\|$)' -or $tuongDoi -match ':' -or $tuongDoi -match '^\\') { exit }
$duong = if ($tuongDoi) { Join-Path $Goc $tuongDoi } else { $Goc }
if (-not (Test-Path -LiteralPath $duong)) {
    # Tim theo ma (vd 2026-087_...) trong 3 cap thu muc
    $ma = ([IO.Path]::GetFileName($tuongDoi) -split '_')[0]
    $thay = Get-ChildItem -LiteralPath $Goc -Directory -Recurse -Depth 2 -Filter ($ma + '_*') -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($thay) { $duong = $thay.FullName }
    else {
        [System.Windows.Forms.MessageBox]::Show(('Chưa có thư mục này trên máy:' + "`n" + $duong + "`n`n" + 'Có thể OneDrive chưa đồng bộ xong, hoặc app thư mục chưa tạo.'), 'Mở hồ sơ') | Out-Null
        exit
    }
}
Start-Process explorer.exe ('"' + $duong + '"')

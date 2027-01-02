/* TINH GIA tren web (lam thu cho doi tac PA). Cach tinh giong trang TINH GIA cua file PA_Bang tinh gia.xlsx.
   Phan dau (TinhGia) chi la phep tinh, chay duoc ngoai trinh duyet de do voi Excel. Khong de gia that trong file nay. */
(function (goc) {
  const VAT_TU = [['van', 'VÁN 17-18', 'Mã'], ['acr', 'ACRYLIC / LAMINATE', 'Mã'], ['hau', 'HẬU', 'Mã'], ['bl', 'BẢN LỀ / RÃNH LÙA', 'Loại'], ['ray', 'RAY KÉO', 'Loại'], ['tn', 'TAY NẮM', 'Loại'], ['kh', 'KHOÁ', 'Loại']];
  const NHOM = { van: 'van', acr: 'acrylic', hau: 'hau', bl: 'ban_le', ray: 'ray', tn: 'tay_nam', kh: 'khoa' };
  const TAM = ['van', 'acrylic', 'hau'];
  // kieu: t chu · tt chu dai · dv don vi · mm · q so luong · aq khoi luong tu tinh · m tien go · a tien tu tinh, go de len duoc · c chi tinh · p % · ma chon hoac go · h hinh
  const vt = (k, mau) => { const [, ten, nhan] = VAT_TU.find(x => x[0] === k); const tam = TAM.includes(NHOM[k]);
    return [[k + '_ma', nhan, 'ma', tam ? 110 : 130, ten, mau], [k + '_gia', tam ? 'Giá tấm' : 'Giá', 'a', 92, ten, mau], [k + '_sl', tam ? 'Số tấm' : 'SL', 'q', 62, ten, mau], [k + '_tien', 'Tiền', 'a', 100, ten, mau]]; };
  const pk = i => [['pk' + i + '_ten', 'Diễn giải', 't', 150, 'PHỤ KIỆN KHÁC ' + i, '#F3E3F5'], ['pk' + i + '_tien', 'Tiền', 'm', 100, 'PHỤ KIỆN KHÁC ' + i, '#F3E3F5']];
  const B = 'BÁO GIÁ', BM = '#D6E4F7', T = 'GIÁ THAM KHẢO', TM = '#FFF1C9';
  // thu tu cot giu dung nhu Excel (tu cot C), de chep dan qua lai
  const COT = [['phong', 'Phòng / khu vực', 't', 120, B, BM], ['ten', 'Hạng mục', 't', 210, B, BM], ['hinh', 'Hình', 'h', 58, B, BM], ['ban_ve', 'Số hiệu bản vẽ', 't', 90, B, BM], ['mo_ta', 'Chi tiết / vật liệu', 'tt', 250, B, BM],
    ['dai', 'Dài (mm)', 'mm', 68, B, BM], ['rong', 'Rộng (mm)', 'mm', 72, B, BM], ['cao', 'Cao (mm)', 'mm', 68, B, BM], ['dvt', 'ĐVT', 'dv', 58, B, BM], ['sl', 'Số lượng', 'q', 66, B, BM], ['kl', 'Khối lượng', 'aq', 76, B, BM], ['don_gia', 'Đơn giá báo', 'm', 104, B, BM], ['gia_bao', 'Giá báo', 'a', 112, B, BM],
    ['dg_tk', 'Đơn giá', 'c', 100, T, TM], ['gia_tk', 'Giá', 'c', 108, T, TM],
    ...vt('van', '#DDF0DD'), ...vt('acr', '#FCE4D6'), ...vt('hau', '#E4DFEC'), ['keo', 'Tiền', 'm', 92, 'KEO CHỈ', '#E8ECF2'], ['nc_gia', 'Giá / ĐVT', 'm', 92, 'NHÂN CÔNG', '#D5F0F0'], ['nc_tien', 'Tiền', 'a', 100, 'NHÂN CÔNG', '#D5F0F0'],
    ...vt('bl', '#FBE0E0'), ...vt('ray', '#E3EEDA'), ...vt('tn', '#FDEBC8'), ...vt('kh', '#DCE6F4'), ...pk(1), ...pk(2), ...pk(3),
    ['xe', 'Tiền xe', 'm', 92, 'XE, LẮP RÁP', '#E8ECF2'], ['lap', 'Tiền lắp ráp', 'm', 96, 'XE, LẮP RÁP', '#E8ECF2'],
    ['von', 'Tổng vốn', 'c', 112, 'TỔNG CỘNG', TM], ['pt_loi', '% lợi nhuận', 'p', 84, 'TỔNG CỘNG', TM], ['loi', 'Tiền lợi nhuận', 'c', 108, 'TỔNG CỘNG', TM], ['tong', 'Tổng tính ra', 'c', 112, 'TỔNG CỘNG', TM]]
    .map(([k, nhan, kieu, rong, nhom, mau]) => ({ k, nhan, kieu, rong, nhom, mau }));
  const TIEN_VON = ['van_tien', 'acr_tien', 'hau_tien', 'keo', 'nc_tien', 'xe', 'bl_tien', 'tn_tien', 'kh_tien', 'ray_tien', 'pk1_tien', 'pk2_tien', 'pk3_tien', 'lap'];
  const gon = s => String(s ?? '').trim().toLowerCase();
  const tron = v => Math.sign(v) * Math.floor(Math.abs(v) / 1e5 + .5 + 1e-9) * 1e5;           // ROUND(x,-5)
  const tronLen = v => Math.sign(v) * Math.ceil(Math.abs(Math.round(v * 100) / 100) / 1e5 - 1e-9) * 1e5; // ROUNDUP(x,-5)
  // gia cua 1 ma: dung nhom truoc, khong co thi tim trong cac nhom cung loai (tam / phu kien). Ma trung thi lay dong sau cung. null = khong co trong danh sach
  function tra(ds, nhom, ten) {
    const t = gon(ten); if (!t) return undefined;
    const cung = ds.filter(x => gon(x.ten) === t && TAM.includes(x.nhom) === TAM.includes(nhom)), d = cung.filter(x => x.nhom === nhom).pop() || cung.pop();
    return d && d.gia != null ? Number(d.gia) : null;
  }
  // d: cac o go tay (o tu tinh ma co gia tri trong d la go de len). bo: ten o muon biet so tu tinh
  function tinh(d, ds, chung, khoa, bo) {
    const so = k => Number(d[k]) || 0, de = (k, v) => k !== bo && d[k] != null && d[k] !== '' ? Number(d[k]) : v, r = {}, thieu = [];
    const dv = gon(d.dvt);
    r.kl = de('kl', (dv === 'md' ? so('dai') / 1000 : dv === 'm2' ? so('dai') * so('cao') / 1e6 : 1) * (d.sl == null || d.sl === '' ? 1 : so('sl')));
    r.gia_bao = de('gia_bao', tron(so('don_gia') * r.kl));
    for (const [k] of VAT_TU) {
      const g = khoa && khoa[k + '_gia'] !== undefined ? khoa[k + '_gia'] : tra(ds, NHOM[k], d[k + '_ma']);
      r[k + '_gia'] = de(k + '_gia', g || 0);
      if (g === null && d[k + '_gia'] == null && d[k + '_tien'] == null) thieu.push(k);
      r[k + '_tien'] = de(k + '_tien', r[k + '_gia'] * so(k + '_sl'));
    }
    r.nc_tien = de('nc_tien', so('nc_gia') * r.kl);
    r.von = TIEN_VON.reduce((s, k) => s + (k in r ? r[k] : so(k)), 0);
    const pt = d.pt_loi != null && d.pt_loi !== '' ? Number(d.pt_loi) : Number(khoa && khoa.loi != null ? khoa.loi : chung) || 0;
    r.pt = pt; r.loi = r.von * pt; r.tong = r.von + r.loi;
    r.gia_tk = tronLen(r.tong); r.dg_tk = r.kl ? r.gia_tk / r.kl : 0; r.thieu = thieu;
    return r;
  }
  // gia va % loi dang dung, cat lai luc chot
  const chup = (d, ds, chung) => { const o = { loi: chung }; for (const [k] of VAT_TU) o[k + '_gia'] = tra(ds, NHOM[k], d[k + '_ma']) ?? 0; return o; };
  // doc so go tay. Tien, mm: 1 dau va dung 3 so phia sau la ngan nghin. So luong: dau cham hay phay deu la phan le. Co = o dau thi tinh + - * /
  function docSo(v, kieu) {
    let t = String(v ?? '').trim().toLowerCase().replace(/[\s₫đ]/g, ''); if (!t) return null;
    if (t[0] === '=') {
      const b = t.slice(1).replace(/\d[\d.,]*(tr|k)?/g, x => '(' + (docSo(x, kieu) ?? 'x') + ')'); if (!/^[\d.()+\-*/e]+$/.test(b)) return NaN;
      try { const n = Function('return ' + b)(); return Number.isFinite(n) ? n : NaN; } catch (e) { return NaN; }
    }
    const pt = t.endsWith('%'); if (pt) t = t.slice(0, -1);
    const m = t.match(/^(-?)([\d.,]+)(triệu|tr|nghìn|ngàn|k)?$/); if (!m || !/\d/.test(m[2])) return /^-+$/.test(t) ? null : NaN;
    let s = m[2], he = !m[3] ? 1 : /^tr/.test(m[3]) ? 1e6 : 1e3;
    const c = s.lastIndexOf('.'), p = s.lastIndexOf(','), i = Math.max(c, p);
    if (i >= 0) {
      const mot = s.split(s[i]).length === 2, hai = c >= 0 && p >= 0, sau = s.length - i - 1;
      const le = mot && (hai || sau !== 3 || he > 1 || kieu === 'q' || kieu === 'p' || /^0[.,]/.test(s));
      s = le ? s.slice(0, i).replace(/[.,]/g, '') + '.' + s.slice(i + 1) : s.replace(/[.,]/g, '');
    }
    return (m[1] ? -1 : 1) * Number(s) * he;
  }
  // bang chep tu Excel: o co xuong dong nam trong dau "
  function docBang(s) {
    const ds = [[]]; let o = '', trong = false; s = String(s).replace(/\r\n?/g, '\n').replace(/\n$/, '');
    for (let i = 0; i < s.length; i++) {
      const c = s[i];
      if (trong) { if (c === '"') { if (s[i + 1] === '"') { o += '"'; i++; } else trong = false; } else o += c; }
      else if (c === '"' && o === '') trong = true;
      else if (c === '\t' || c === '\n') { ds[ds.length - 1].push(o); o = ''; if (c === '\n') ds.push([]); } else o += c;
    }
    ds[ds.length - 1].push(o); return ds;
  }
  goc.TinhGia = { COT, VAT_TU, NHOM, tinh, tra, chup, docSo, docBang };
})(typeof window !== 'undefined' ? window : module.exports);

/* ---------------- Giao dien (can cac ham cua index.html: S, api, hop, hoi, veTrang...) ---------------- */
if (typeof window !== 'undefined') (function () {
  const G = window.TinhGia, { COT, VAT_TU, NHOM, tinh, chup, docSo, docBang } = G;
  const cot = Object.fromEntries(COT.map(c => [c.k, c])), GO = new Set(['t', 'tt', 'dv', 'mm', 'q', 'aq', 'm', 'a', 'p', 'ma']);
  const KSO = new Set(['mm', 'q', 'aq', 'm', 'a', 'p']), TEN_NHOM = { van: 'Ván', acrylic: 'Acrylic / laminate', hau: 'Hậu', ban_le: 'Bản lề / rãnh lùa', ray: 'Ray kéo', tay_nam: 'Tay nắm', khoa: 'Khoá' };
  const DT_THU = ['PA'];
  const T = () => S.tg, loiChung = () => T().loi, mau = ten => S.dm.doiTac.find(x => x.ma === ten)?.ten || ten;
  const le = (v, n) => Number(v).toLocaleString('vi-VN', { maximumFractionDigits: n });
  // so hien trong o
  const hien = (k, v) => { const kieu = cot[k].kieu; if (v == null || v === '') return ''; if (!KSO.has(kieu) && kieu !== 'c') return String(v);
    if (kieu === 'p') return le(v * 100, 2) + '%'; if (kieu === 'mm') return String(v).replace('.', ','); if (kieu === 'q') return le(v, 4); if (kieu === 'aq') return le(v, 3); return le(Math.round(v), 0); };
  const tinhMon = (m, bo) => tinh(m.du_lieu, T().gia, loiChung(), m.chot ? m.khoa : null, bo);
  const coTay = (m, k) => m.du_lieu[k] != null && m.du_lieu[k] !== '';
  const khoaCT = () => T().mon.some(m => m.chot);

  function oHtml(m, c, r) {
    const k = c.k, d = m.du_lieu, dk = `data-k="${k}"`, kh = m.chot ? 'readonly' : '';
    if (c.kieu === 'h') return `<td class="tg-h" ${dk} tabindex="0" title="${m.chot ? '' : 'Bấm để chọn hình, hoặc bấm vào đây rồi Ctrl+V để dán hình'}">${d.hinh ? `<img src="${esc(d.hinh)}" alt="">${m.chot ? '' : '<button type="button" class="tg-bo" data-bohinh title="Bỏ hình" tabindex="-1">×</button>'}` : m.chot ? '' : '<span class="tg-them">+</span>'}</td>`;
    if (c.kieu === 'c') return `<td class="tg-c ${k === 'tong' || k === 'von' || k === 'gia_tk' ? 'dam' : ''}" ${dk}>${r[k] ? hien(k, r[k]) : ''}</td>`;
    const tuTinh = c.kieu === 'a' || c.kieu === 'aq', tay = tuTinh && coTay(m, k), v = tuTinh ? (r[k] || tay || k === 'kl' ? r[k] : '') : d[k];
    const lop = [tuTinh ? 'tu' : '', tay ? 'tay' : '', KSO.has(c.kieu) ? 'so' : '', k === 'gia_bao' ? 'dam' : '', r.thieu.some(x => k === x + '_gia') ? 'thieu' : '', canhMM(m, k) ? 'thieu' : ''].join(' ').trim();
    if (c.kieu === 'tt') return `<td class="tg-tt"><textarea ${dk} rows="2" ${kh}>${esc(v ?? '')}</textarea></td>`;
    const ds = c.kieu === 'ma' ? `list="tg-${NHOM[k.replace('_ma', '')]}"` : c.kieu === 'dv' ? 'list="tg-dv"' : '';
    const ph = k === 'pt_loi' ? `placeholder="${le(Number(m.chot && m.khoa?.loi != null ? m.khoa.loi : loiChung()) * 100, 2)}%"` : r.thieu.some(x => k === x + '_gia') ? 'placeholder="chưa có giá"' : '';
    return `<td><input ${dk} class="${lop}" value="${esc(hien(k, v === 0 && lop.includes('thieu') ? '' : v))}" autocomplete="off" ${ds} ${ph} ${kh} ${tuTinh ? `title="${tay ? 'Số gõ tay. Xoá trống thì web tự tính lại.' : 'Web tự tính, gõ số khác đè lên được.'}"` : ''}></td>`;
  }
  // ghi nham met: 2.5 thay vi 2500
  const canhMM = (m, k) => { const d = m.du_lieu, dv = String(d.dvt || '').trim().toLowerCase(), v = Number(d[k]); return v > 0 && v < 20 && (k === 'dai' && (dv === 'md' || dv === 'm2') || k === 'cao' && dv === 'm2'); };
  const dongHtml = (m, i) => { const r = tinhMon(m); return `<tr data-khoa="tg${m.id}" data-mon="${m.id}" class="${m._loi ? 'tg-loi' : ''}"><td class="tg-stt">${i + 1}${m.chot ? '' : `<div><button type="button" data-chep title="Chép món này xuống dưới" tabindex="-1">⧉</button><button type="button" data-xoa title="Xoá món" tabindex="-1">×</button></div>`}</td>${COT.map(c => oHtml(m, c, r)).join('')}</tr>`; };

  function tongHtml() {
    const ds = T().mon.map(m => tinhMon(m)), bao = ds.reduce((s, r) => s + r.gia_bao, 0), von = ds.reduce((s, r) => s + r.von, 0), loi = bao - von, thieu = ds.reduce((s, r) => s + r.thieu.length, 0), mm = T().mon.filter(m => canhMM(m, 'dai') || canhMM(m, 'cao')).length;
    return `<div class="so5"><div><span>Tổng giá báo · ${T().mon.length} món</span><b>${tien(Math.round(bao))}</b></div><div><span>Giá tham khảo</span><b>${tien(Math.round(ds.reduce((s, r) => s + r.gia_tk, 0)))}</b></div><div><span>Tổng vốn</span><b>${tien(Math.round(von))}</b></div>
      <div class="${loi < 0 ? 'no' : ''}"><span>Lời theo giá báo</span><b>${tien(Math.round(loi))}</b><small>${von > 0 && bao > 0 ? le(loi / von * 100, 1) + '% so với vốn' : ''}</small></div></div>
      ${thieu ? `<div class="canhbao" style="margin-bottom:10px">${thieu} chỗ chọn mã mà chưa có giá, nên vốn đang thiếu. Gõ giá vào ô đỏ, hoặc điền ở GIÁ VẬT TƯ.</div>` : ''}${mm ? `<div class="canhbao" style="margin-bottom:10px">${mm} món có kích thước nhỏ hơn 20 mm, coi chừng đang ghi theo mét. Ví dụ 2,5 mét thì ghi 2500.</div>` : ''}`;
  }
  const ttLuu = () => { const d = T().mon.filter(m => m._do || m._dang).length, l = T().mon.find(m => m._loi); return l ? `<span class="loi">Chưa lưu được: ${esc(l._loi)}</span> <button type="button" class="nut vien nho" id="tgLai">Lưu lại</button>` : d ? 'Đang lưu…' : T().mon.length ? 'Đã lưu hết' : ''; };
  function veTT() { const o = $('#tgTT'); if (o && S.tg) o.innerHTML = ttLuu(); }

  /* ----- Luu: go xong 0,7 giay thi luu dong do ----- */
  function henLuu(m) { m._do = true; m._loi = ''; clearTimeout(m._hen); m._hen = setTimeout(() => luu(m), 700); veTT(); }
  async function luu(m) {
    clearTimeout(m._hen);
    if (m._dang) { await m._dang; if (!m._do) return; }
    if (!m._do || m._xoa) return;
    m._do = false;
    m._dang = (async () => {
      try { const r = await api.tgSua(m.id, m.phien, m.du_lieu); m._loi = ''; if (r) m.phien = r.phien; else { m._loi = 'máy khác vừa sửa món này'; m._khac = true; } }
      catch (e) { m._do = true; m._loi = /fetch|network/i.test(e.message) ? 'mất mạng' : e.message; }
    })();
    await m._dang; m._dang = null;
    $(`#tgBang tr[data-mon="${m.id}"]`)?.classList.toggle('tg-loi', !!m._loi); veTT();
    if (m._khac) { thongBao(`Máy khác vừa sửa “${m.du_lieu.ten || 'món này'}”. Web tải lại số mới nhất, xem lại món đó.`, 7000); document.activeElement?.blur(); await tai(T().ma); ve2(); }
  }
  // luu het truoc khi roi trang / chot. true = khong con gi chua luu
  window.tgLuuHet = async () => { if (!S.tg) return true; await Promise.all(T().mon.filter(m => m._do || m._dang).map(luu)); return !T().mon.some(m => m._do || m._loi); };
  window.tgConDo = () => !!S.tg && T().mon.some(m => m._do || m._dang);
  window.addEventListener('online', () => window.tgLuuHet());

  async function tai(ma) {
    const t = T(); t.ma = ma; t.hoan = null;
    const ds = ma ? await api.tgMon(ma) : []; if (S.tg === t && t.ma === ma) t.mon = ds;
  }
  async function veTinhGia(ep) {
    if (!S.tg) {
      veTrang('<div class="trong">Đang tải…</div>', 'tai');
      try {
        const [gia, loi, co] = await Promise.all([api.tgGia(), api.tgLoi(DT_THU[0]), api.tgCo()]);
        S.tg = { gia, loi, co, mon: [], ma: '', xemGia: false };
        const dsCT = congTrinh(), ma = [S.tgMa, S.chon].find(x => dsCT.some(c => c.ma === x)) || '';
        await tai(ma); S.tgMa = ma;
      } catch (e) { S.tg = null; if (S.trang === 'tinhgia') $('#app').innerHTML = `<div class="ghichu">Không tải được: ${esc(e.message)}</div>`; return; }
      if (S.trang !== 'tinhgia') return;
    } else if (!ep && $('#tgBang, #tgGia')) return; // web tu tai lai theo nhip: khong dung toi bang dang go
    ve2();
  }
  window.veTinhGia = veTinhGia;
  function congTrinh() {
    const co = new Set((S.tg?.co || []).map(x => x.ma_ct)), ds = S.ds.filter(c => co.has(c.ma) || DT_THU.includes(c.doi_tac) && !c.da_xong).map(c => ({ ma: c.ma, ten: c.ten_ngan, dt: c.doi_tac }));
    co.forEach(ma => { if (!ds.some(c => c.ma === ma)) ds.push({ ma, ten: '(không còn trong DANH MỤC)', dt: DT_THU[0] }); });
    return ds.sort((a, b) => a.ma < b.ma ? 1 : -1);
  }
  const nhomDau = () => { const o = []; COT.forEach(c => { const x = o[o.length - 1]; if (x && x.ten === c.nhom) x.n++; else o.push({ ten: c.nhom, mau: c.mau, n: 1 }); }); return o; };

  function ve2() {
    const t = T(), ds = congTrinh(), co = new Map(t.co.map(x => [x.ma_ct, x.chot])), chot = khoaCT();
    const dau = `<div class="thanhcc"><label class="tg-ct">Công trình <select class="loc" id="tgCT"><option value="">Chọn công trình…</option>${ds.map(c => `<option value="${esc(c.ma)}" ${c.ma === t.ma ? 'selected' : ''}>${esc(c.ma)} ${esc(c.ten)}${co.has(c.ma) ? co.get(c.ma) ? ' · đã chốt' : ' · đang tính' : ''}</option>`).join('')}</select></label>
      <label class="tg-ct">% lợi nhuận chung <input id="tgLoi" value="${le(t.loi * 100, 2)}%" autocomplete="off"></label>
      <button class="chip ${t.xemGia ? '' : 'on'}" data-xem="0">Tính giá</button><button class="chip ${t.xemGia ? 'on' : ''}" data-xem="1">Giá vật tư</button>
      <span class="dmphai" id="tgTT"></span></div>`;
    veTrang(`<div id="tgHop">${dau}<div id="tgThan">${t.xemGia ? giaHtml() : !t.ma ? `<div class="ghichu">Trang làm thử, mới có đối tác ${esc(mau(DT_THU[0]))}. Chọn công trình ở trên rồi bấm Thêm món. File Excel vẫn dùng bình thường. Giá vốn và lời chỉ tài khoản quản lý thấy.</div>` : `
      <div id="tgTong">${tongHtml()}</div>
      <div class="thanhcc">${chot ? '<span class="tt tt-2">Đã chốt giá</span><button class="nut vien" id="tgMo">Mở chốt để sửa</button><span class="lydo">Giá vật tư và % lợi của các món này giữ nguyên lúc chốt. Vào CHI TIẾT công trình để lấy các món này làm báo giá.</span><button class="nut vien" id="tgCTiet">Sang CHI TIẾT</button>'
        : `<button class="nut tao" id="tgThem">+ Thêm món</button><button class="nut" id="tgChot" ${t.mon.length ? '' : 'disabled'}>Chốt giá</button><button class="nut vien" id="tgHoan" style="${t.hoan ? '' : 'display:none'}">Hoàn tác lần dán</button><span class="trong" style="font-size:13px">Enter xuống dòng dưới, Tab sang phải. Dán được nhiều ô từ Excel. Gõ tắt 200k, 1,5tr hoặc =3*500000.</span>`}</div>
      ${t.mon.length ? `<div class="khung tg-khung" data-cuon><table id="tgBang" class="${chot ? 'chot' : ''}"><colgroup><col style="width:52px">${COT.map(c => `<col style="width:${c.rong}px">`).join('')}</colgroup>
        <thead><tr class="tg-n"><th></th>${nhomDau().map(n => `<th colspan="${n.n}" style="background:${n.mau}"><span>${n.ten}</span></th>`).join('')}</tr><tr class="tg-c2"><th>STT</th>${COT.map(c => `<th data-c="${c.k}" style="background:${c.mau}">${c.nhan}</th>`).join('')}</tr></thead>
        <tbody>${t.mon.map(dongHtml).join('')}</tbody></table></div>` : '<div class="ghichu">Công trình này chưa có món nào. Bấm Thêm món, hoặc chép các dòng trong Excel (từ cột Phòng) rồi thêm một món và dán vào ô Phòng.</div>'}`}</div>
      <datalist id="tg-dv">${['md', 'm2', 'cái', 'bộ', 'hệ', 'gói'].map(x => `<option value="${x}">`).join('')}</datalist>${Object.values(NHOM).map(n => `<datalist id="tg-${n}">${[...new Map(t.gia.filter(x => x.nhom === n).map(x => [x.ten, x])).values()].map(x => `<option value="${esc(x.ten)}">${x.gia == null ? 'chưa có giá' : tien(x.gia)}</option>`).join('')}</datalist>`).join('')}</div>`, t.ma + t.xemGia);
    document.querySelectorAll('#tgBang textarea').forEach(o => { if (o !== document.activeElement) o.value = mon(o)?.du_lieu[o.dataset.k] ?? ''; });
    veTT(); gan();
  }
  const mon = o => { const id = o.closest('[data-mon]')?.dataset.mon; return id && T()?.mon.find(m => String(m.id) === id); };

  // sua lai cac o tu tinh cua 1 dong, khong dung toi o dang go
  function veDong(m, tr = $(`#tgBang tr[data-mon="${m.id}"]`), ca) {
    if (!tr) return; const r = tinhMon(m), t = document.createElement('template'); t.innerHTML = `<table><tbody>${dongHtml(m, T().mon.indexOf(m))}</tbody></table>`;
    const moi = t.content.querySelectorAll('td'); [...tr.children].forEach((td, i) => {
      const n = moi[i], a = td.querySelector('input,textarea'), b = n.querySelector('input,textarea');
      if (a && b) { if (a !== document.activeElement || ca) { if (a.value !== b.value) a.value = b.value; } a.className = b.className; a.title = b.title; a.placeholder = b.placeholder; }
      else if (td.innerHTML !== n.innerHTML) td.innerHTML = n.innerHTML;
    });
  }
  const veTong = () => { const o = $('#tgTong'); if (o) o.innerHTML = tongHtml(); };
  // dat gia tri 1 o. tra ve false neu chu khong phai so
  function dat(m, k, chu) {
    const c = cot[k], d = m.du_lieu; let v = chu;
    if (KSO.has(c.kieu)) {
      v = docSo(chu, c.kieu === 'aq' ? 'q' : c.kieu); if (Number.isNaN(v)) return false;
      if (v != null && c.kieu === 'p') v = Math.abs(v) < 1 && !String(chu).includes('%') ? v : v / 100;
      // o tu tinh: go dung so web tinh thi coi nhu khong go de len
      if (v != null && (c.kieu === 'a' || c.kieu === 'aq')) { const g = tinhMon(m, k)[k]; if (Math.abs(g - v) < (c.kieu === 'aq' ? .006 : 1)) v = null; }
    } else { v = String(chu ?? '').replace(/\s+$/, ''); if (c.kieu !== 'tt') v = v.replace(/\s*\n\s*/g, ' '); }
    if (v == null || v === '') delete d[k]; else d[k] = v;
    return true;
  }
  const chon = o => { o.focus(); o.select?.(); o.scrollIntoView({ block: 'nearest', inline: 'nearest' }); };
  function sang(o, dy) { const tr = o.closest('tr'), x = dy > 0 ? tr.nextElementSibling : tr.previousElementSibling, n = x?.querySelector(`[data-k="${o.dataset.k}"]`); if (n) chon(n); else o.select?.(); }
  function ngang(o, dx) { const ds = [...o.closest('tr').querySelectorAll('input,textarea')], n = ds[ds.indexOf(o) + dx]; if (n) chon(n); }

  async function themMon(ds) {
    const t = T(), ma = t.ma; let tt = Math.max(0, ...t.mon.map(m => Number(m.thu_tu))), dt = congTrinh().find(c => c.ma === ma)?.dt || DT_THU[0];
    const moi = await api.tgThem(ds.map(x => ({ ma_ct: ma, doi_tac: dt, thu_tu: x.thu_tu ?? ++tt, du_lieu: x.du_lieu || {} })));
    if (t.ma !== ma || S.tg !== t) return [];
    t.mon.push(...moi); t.mon.sort((a, b) => a.thu_tu - b.thu_tu || a.id - b.id); if (!t.co.some(x => x.ma_ct === ma)) t.co.push({ ma_ct: ma, chot: false });
    return moi;
  }
  async function dan(o, chu) {
    const t = T(), bang = docBang(chu), c0 = COT.findIndex(c => c.k === o.dataset.k), d0 = t.mon.indexOf(mon(o));
    const hoan = { cu: [], moi: [] }, thieu = d0 + bang.length - t.mon.length;
    if (thieu > 300) return thongBao('Nhiều quá 300 dòng mới, chia ra dán từng phần.');
    if (thieu > 0) hoan.moi = (await themMon(Array.from({ length: thieu }, () => ({})))).map(m => m.id);
    let sai = 0;
    bang.forEach((h, i) => {
      const m = t.mon[d0 + i]; if (!m || m.chot) return; if (!hoan.moi.includes(m.id)) hoan.cu.push([m.id, { ...m.du_lieu }]);
      const o2 = h.map((v, j) => [COT[c0 + j], v]).filter(([c]) => c && GO.has(c.kieu));
      // o tu tinh xet sau cung, luc cac o kia da co so
      for (const [c, v] of [...o2.filter(([c]) => c.kieu[0] !== 'a'), ...o2.filter(([c]) => c.kieu[0] === 'a')]) if (!dat(m, c.k, v)) sai++;
      henLuu(m);
    });
    t.hoan = hoan; document.activeElement?.blur(); ve2(); const n = $(`#tgBang tr[data-mon="${t.mon[d0].id}"] [data-k="${o.dataset.k}"]`); if (n) chon(n);
    thongBao(`Đã dán ${bang.length} dòng.${sai ? ` ${sai} ô không phải số nên bỏ qua.` : ''}`, sai ? 6000 : 3200);
  }
  async function hoanTac() {
    const t = T(), h = t.hoan; if (!h) return; t.hoan = null;
    h.cu.forEach(([id, d]) => { const m = t.mon.find(x => x.id === id); if (m) { m.du_lieu = d; henLuu(m); } });
    for (const id of h.moi) await xoaMon(t.mon.find(x => x.id === id)); ve2();
  }
  async function xoaMon(m) { if (!m) return; m._xoa = true; clearTimeout(m._hen); if (m._dang) await m._dang; try { await api.tgXoa(m.id); } catch (e) { m._xoa = false; throw e; } const t = T(); t.mon = t.mon.filter(x => x !== m); if (!t.mon.length) t.co = t.co.filter(x => x.ma_ct !== t.ma); }

  /* ----- Hinh: 1 hinh nho hien trong bang, 1 hinh lon chi tai khi re chuot ----- */
  const anhLon = new Map();
  async function nenHinh(f, canh, chat) { const b = await createImageBitmap(f), t = Math.min(1, canh / Math.max(b.width, b.height)), c = document.createElement('canvas'); c.width = Math.max(1, Math.round(b.width * t)); c.height = Math.max(1, Math.round(b.height * t)); const x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, c.width, c.height); x.drawImage(b, 0, 0, c.width, c.height); return c.toDataURL('image/jpeg', chat); }
  async function datHinh(m, f) {
    if (!m || m.chot || !f) return; if (!/^image\//.test(f.type)) return thongBao('File này không phải hình.');
    try { const [nho, lon] = [await nenHinh(f, 110, .7), await nenHinh(f, 1100, .8)]; await api.tgHinhLuu(m.id, lon); anhLon.set(m.id, lon); m.du_lieu.hinh = nho; henLuu(m); veDong(m); } catch (e) { thongBao('Chưa lưu được hình: ' + e.message, 6000); }
  }
  function chonHinh(m) { const i = document.createElement('input'); i.type = 'file'; i.accept = 'image/*'; i.id = 'tgFile'; i.style.display = 'none'; document.body.appendChild(i); i.onchange = () => { const f = i.files[0]; i.remove(); datHinh(m, f); }; i.oncancel = () => i.remove(); i.click(); }
  async function phong(td, m) {
    dongPhong(); const p = document.createElement('div'); p.id = 'tgPhong'; p.innerHTML = `<img alt="" src="${esc(m.du_lieu.hinh)}">`; document.body.appendChild(p);
    const dat = () => { const r = td.getBoundingClientRect(), w = p.offsetWidth, h = p.offsetHeight; p.style.left = (r.right + 8 + w < innerWidth ? r.right + 8 : Math.max(8, r.left - w - 8)) + 'px'; p.style.top = Math.max(8, Math.min(r.top, innerHeight - h - 8)) + 'px'; };
    dat(); try { const a = anhLon.get(m.id) || await api.tgHinh(m.id); if (a) { anhLon.set(m.id, a); const i = $('img', p); i.onload = dat; i.src = a; } } catch (e) {}
  }
  const dongPhong = () => $('#tgPhong')?.remove();

  /* ----- Gia vat tu ----- */
  function giaHtml() {
    const t = T(), q = chuTim(t.timGia || '');
    return `<div class="ghichu" style="margin:0 0 12px">Sửa giá ở đây thì mọi món chưa chốt đổi theo, món đã chốt giữ giá cũ. Ô đỏ là mã chưa có giá.</div><div class="thanhcc"><input class="tim" id="tgTim" type="search" placeholder="Tìm mã, loại…" value="${esc(t.timGia || '')}" autocomplete="off"></div>
    <div class="luoi" id="tgGia">${Object.entries(TEN_NHOM).map(([n, ten]) => { const ds = t.gia.filter(x => x.nhom === n && (!q || chuTim(x.ten).includes(q))); return `<div class="the" data-khoa="n-${n}"><h3>${ten} <span class="trong" style="font-weight:normal">· ${ds.length} loại</span></h3><table class="bangtien tg-gia"><thead><tr><th>${TAM3.includes(n) ? 'Mã' : 'Loại'}</th><th class="so">Giá (đồng)</th><th>Ghi chú</th><th></th></tr></thead><tbody>
      ${ds.map(x => `<tr data-khoa="g${x.id}" data-gia="${x.id}"><td><input data-g="ten" value="${esc(x.ten)}"></td><td><input data-g="gia" class="so ${x.gia == null ? 'thieu' : ''}" value="${x.gia == null ? '' : tien(x.gia)}" placeholder="chưa có giá"></td><td><input data-g="ghi_chu" value="${esc(x.ghi_chu || '')}"></td><td><button type="button" class="nut vien nho" data-xoagia title="Xoá">×</button></td></tr>`).join('')}
      <tr class="themdong" data-khoa="them-${n}" data-themgia="${n}"><td><input data-g="ten" placeholder="Thêm mã mới"></td><td><input data-g="gia" class="so"></td><td><input data-g="ghi_chu"></td><td><button type="button" class="nut nho" data-luugia>Thêm</button></td></tr></tbody></table></div>`; }).join('')}</div>`;
  }
  const TAM3 = ['van', 'acrylic', 'hau'];
  const docGia = chu => { const g = docSo(chu, 'm'); if (Number.isNaN(g) || g < 0) throw new Error('Giá phải là số, ví dụ 500.000 hoặc 200k.'); return g; };
  const trungGia = (nhom, ten, id) => T().gia.some(x => x.nhom === nhom && x.id !== id && x.ten.trim().toLowerCase() === ten.toLowerCase());
  async function suaGia(o) {
    const x = T().gia.find(g => String(g.id) === o.closest('tr').dataset.gia), k = o.dataset.g; if (!x) return;
    try {
      const v = k === 'gia' ? docGia(o.value) : o.value.trim() || null;
      if (k === 'ten') { if (!v) throw new Error('Tên mã không để trống.'); if (trungGia(x.nhom, v, x.id)) throw new Error(`Đã có “${v}” rồi.`); }
      await api.tgGiaLuu(x.id, { [k]: v }); x[k] = v; o.classList.toggle('thieu', k === 'gia' && v == null); if (k === 'gia') o.value = v == null ? '' : tien(v); thongBao('Đã lưu giá vật tư.', 1500);
    } catch (e) { thongBao(e.message, 5000); o.value = k === 'gia' ? (x.gia == null ? '' : tien(x.gia)) : x[k] || ''; }
  }

  async function chotGia() {
    const t = T(), ma = t.ma; if (!(await window.tgLuuHet())) return thongBao('Còn món chưa lưu được, chưa chốt được.', 5000);
    const ds = t.mon.map(m => [m, tinhMon(m)]), khongTen = ds.filter(([m]) => !m.du_lieu.ten).length, khong = ds.filter(([, r]) => !r.gia_bao).length, thieu = ds.reduce((s, [, r]) => s + r.thieu.length, 0);
    if (khongTen) return thongBao(`${khongTen} món chưa ghi Hạng mục. Điền tên hoặc xoá dòng đó rồi chốt.`, 5000);
    if (!(await hoi('Chốt giá ' + ma, `${ds.length} món, tổng giá báo <b>${tien(Math.round(ds.reduce((s, [, r]) => s + r.gia_bao, 0)))}</b>.${khong ? `<br>${khong} món giá báo bằng 0, sẽ không tính tiền.` : ''}${thieu ? `<br>${thieu} mã chưa có giá, vốn đang thiếu.` : ''}<br>Chốt rồi thì giá báo hiện ở BẢNG GIÁ và CHI TIẾT, giá vật tư của các món này giữ nguyên. Cần sửa thì mở chốt lại.`, 'Chốt giá'))) return;
    const so = v => v == null || v === '' ? null : v;
    try {
      await api.tgChot(ma, true, ds.map(([m, r]) => { const d = m.du_lieu; return { id: m.id, phien: m.phien, khoa: chup(d, t.gia, t.loi), phong: d.phong || null, ten: d.ten, mo_ta: d.mo_ta ? d.mo_ta.slice(0, 500) : null, kich_thuoc: [d.dai, d.rong, d.cao].filter(Boolean).join(' × ') || null, dvt: so(d.dvt)?.toLowerCase() || null, khoi_luong: r.kl, don_gia: so(d.don_gia) ?? (r.kl && r.gia_bao ? r.gia_bao / r.kl : null), thanh_tien: r.gia_bao }; }));
      thongBao('Đã chốt giá. Vào CHI TIẾT để lấy các món này làm báo giá.', 5000);
    } catch (e) { thongBao('Chưa chốt được: ' + e.message, 7000); }
    await lamMoi(ma);
  }
  async function lamMoi(ma) { S.bg = null; try { T().co = await api.tgCo(); await tai(ma); } catch (e) { thongBao('Chưa tải lại được: ' + e.message); } ve2(); }

  function gan() {
    const h = $('#tgHop'), t = T(); if (!h) return;
    $('#tgCT').onchange = async e => { const ma = e.target.value; if (!(await window.tgLuuHet())) { e.target.value = t.ma; return thongBao('Còn món chưa lưu được. Đợi có mạng rồi đổi công trình.', 5000); } try { await tai(ma); } catch (er) { thongBao('Không tải được: ' + er.message, 5000); t.mon = []; t.ma = ''; } S.tgMa = t.ma; t.xemGia = false; ghiDiaChi(); ve2(); };
    $('#tgLoi').onchange = async e => { let v = docSo(e.target.value, 'p'); if (v != null) v = Math.abs(v) < 1 && !e.target.value.includes('%') ? v : v / 100; if (!(v >= 0 && v < 10)) { e.target.value = le(t.loi * 100, 2) + '%'; return thongBao('% lợi nhuận ghi số, ví dụ 30.'); } try { await api.tgLoiLuu(DT_THU[0], v); t.loi = v; } catch (er) { thongBao(er.message, 5000); } ve2(); };
    h.onclick = async e => {
      const b = e.target.closest('button'), td = e.target.closest('td.tg-h');
      if (b?.dataset.xem) { t.xemGia = b.dataset.xem === '1'; return ve2(); }
      if (b?.id === 'tgLai') { t.mon.forEach(m => { if (m._loi) m._do = true; }); return window.tgLuuHet(); }
      if (b?.id === 'tgThem') { b.disabled = true; try { const truoc = t.mon[t.mon.length - 1], [m] = await themMon([{ du_lieu: truoc?.du_lieu.phong ? { phong: truoc.du_lieu.phong } : {} }]); ve2(); const o = m && $(`#tgBang tr[data-mon="${m.id}"] [data-k="ten"]`); if (o) chon(o); } catch (er) { thongBao('Chưa thêm được: ' + er.message, 5000); } const n = $('#tgThem'); if (n) n.disabled = false; return; }
      if (b?.id === 'tgHoan') return hoanTac().catch(er => thongBao(er.message, 5000));
      if (b?.id === 'tgChot') return chotGia();
      if (b?.id === 'tgMo') { if (!(await hoi('Mở chốt ' + t.ma, 'Các món sẽ sửa lại được và lấy theo giá vật tư hiện tại. Giá báo của công trình này tạm rút khỏi BẢNG GIÁ tới khi chốt lại. Số tiền đã ghi ở CHI TIẾT không đổi.', 'Mở chốt'))) return; try { await api.tgChot(t.ma, false, []); } catch (er) { thongBao(er.message, 5000); } return lamMoi(t.ma); }
      if (b?.id === 'tgCTiet') return moChiTiet(t.ma);
      if (b && 'chep' in b.dataset) { const m = mon(b), i = t.mon.indexOf(m), sau = t.mon[i + 1]; const d = { ...m.du_lieu }; delete d.hinh; try { await themMon([{ thu_tu: sau ? (Number(m.thu_tu) + Number(sau.thu_tu)) / 2 : Number(m.thu_tu) + 1, du_lieu: d }]); } catch (er) { thongBao(er.message, 5000); } return ve2(); }
      if (b && 'xoa' in b.dataset) { const m = mon(b); if (Object.keys(m.du_lieu).some(k => k !== 'phong') && !(await hoi('Xoá món', `Xoá “${esc(m.du_lieu.ten || 'món chưa đặt tên')}”? Không lấy lại được.`, 'Xoá'))) return; try { await xoaMon(m); } catch (er) { thongBao(er.message, 5000); } return ve2(); }
      if (b && 'bohinh' in b.dataset) { const m = mon(b); dongPhong(); try { await api.tgHinhLuu(m.id, null); anhLon.delete(m.id); delete m.du_lieu.hinh; henLuu(m); veDong(m); } catch (er) { thongBao(er.message, 5000); } return; }
      if (td && !mon(td)?.chot && !mon(td)?.du_lieu.hinh) return chonHinh(mon(td));
      if (b && 'xoagia' in b.dataset) { const x = t.gia.find(g => String(g.id) === b.closest('tr').dataset.gia); if (!(await hoi('Xoá giá vật tư', `Xoá “${esc(x.ten)}” khỏi danh sách? Món chưa chốt nào đang chọn mã này sẽ mất giá.`, 'Xoá'))) return; try { await api.tgGiaXoa(x.id); t.gia = t.gia.filter(g => g !== x); } catch (er) { thongBao(er.message, 5000); } return ve2(); }
      if (b && 'luugia' in b.dataset) { const tr = b.closest('tr'), g = k => $(`[data-g=${k}]`, tr), ten = g('ten').value.trim(), nhom = tr.dataset.themgia; try { if (!ten) throw new Error('Gõ tên mã trước.'); if (trungGia(nhom, ten)) throw new Error(`Đã có “${ten}” rồi.`); t.gia.push(await api.tgGiaLuu(null, { nhom, ten, gia: docGia(g('gia').value), ghi_chu: g('ghi_chu').value.trim() || null })); document.activeElement.blur(); ['ten', 'gia', 'ghi_chu'].forEach(k => { g(k).value = ''; }); ve2(); g('ten').focus(); } catch (er) { thongBao(er.message, 5000); } }
    };
    h.onfocusin = null;
    h.oninput = e => {
      const o = e.target; if (o.id === 'tgTim') { t.timGia = o.value; clearTimeout(t._tim); t._tim = setTimeout(() => S.tg === t && S.trang === 'tinhgia' && ve2(), 200); return; }
      const m = o.dataset.k && mon(o); if (!m || m.chot) return;
      if (o._cu === undefined) o._cu = { ...m.du_lieu };
      const ok = dat(m, o.dataset.k, o.value); o.classList.toggle('sai', !ok); if (!ok) return;
      henLuu(m); veDong(m, o.closest('tr')); veTong();
    };
    h.onchange = e => {
      const o = e.target; if (o.dataset.g && o.closest('[data-gia]')) return suaGia(o);
      const m = o.dataset.k && mon(o); if (!m || m.chot) return;
      if (!dat(m, o.dataset.k, o.value)) thongBao(`“${o.value}” không phải số nên không lưu.`, 4000);
      o.classList.remove('sai'); veDong(m, o.closest('tr'), true); veTong();
    };
    h.onkeydown = e => {
      const o = e.target; if (e.isComposing) return;
      if (o.closest('[data-themgia]') && e.key === 'Enter') { e.preventDefault(); return $('[data-luugia]', o.closest('tr')).click(); }
      if (o.dataset.g && e.key === 'Enter') { e.preventDefault(); return o.blur(); }
      if (o.matches('td.tg-h') && e.key === 'Enter') { const m = mon(o); if (!m.chot && !m.du_lieu.hinh) chonHinh(m); return; }
      if (!o.matches('#tgBang input,#tgBang textarea')) return;
      const tt = o.nodeName === 'TEXTAREA', ca = o.selectionStart === 0 && o.selectionEnd === o.value.length;
      if (e.key === 'Enter' && tt && e.altKey) { e.preventDefault(); o.setRangeText('\n', o.selectionStart, o.selectionEnd, 'end'); return o.dispatchEvent(new Event('input', { bubbles: true })); }
      if (e.key === 'Enter') { e.preventDefault(); return sang(o, e.shiftKey ? -1 : 1); }
      if (e.key === 'Escape' && o._cu) { const m = mon(o); m.du_lieu = o._cu; o._cu = undefined; henLuu(m); veDong(m, o.closest('tr'), true); veTong(); return o.select(); }
      if ((e.key === 'ArrowDown' || e.key === 'ArrowUp') && !o.hasAttribute('list') && (!tt || ca)) { e.preventDefault(); return sang(o, e.key === 'ArrowDown' ? 1 : -1); }
      if ((e.key === 'ArrowLeft' || e.key === 'ArrowRight') && !e.shiftKey && ca) { e.preventDefault(); ngang(o, e.key === 'ArrowRight' ? 1 : -1); }
    };
    h.onmousedown = e => { const o = e.target; o._vao = o.matches('#tgBang input,#tgBang textarea') && o !== document.activeElement; };
    h.onmouseup = e => { const o = e.target; if (o._vao) { o._vao = false; if (o.selectionStart === o.selectionEnd) { e.preventDefault(); o.select(); } } };
    if (!h._gan) { h._gan = true;
      h.addEventListener('focusin', e => { const o = e.target; if (o.matches('#tgBang input,#tgBang textarea')) o._cu = undefined; });
      h.addEventListener('paste', e => {
        const o = e.target.closest('[data-k]'), m = o && mon(o); if (!m || m.chot) return; const cb = e.clipboardData, f = [...cb.files].find(x => /^image\//.test(x.type)), chu = cb.getData('text/plain');
        if (o.matches('td.tg-h')) { if (f) { e.preventDefault(); datHinh(m, f); } return; }
        if (!chu || !(chu.includes('\t') || /<table/i.test(cb.getData('text/html')) || o.nodeName !== 'TEXTAREA' && /\n./.test(chu.trim()))) return;
        e.preventDefault(); if (o._dan) return; o._dan = true; dan(o, chu).catch(er => thongBao('Chưa dán được: ' + er.message, 6000)).finally(() => { o._dan = false; });
      });
      h.addEventListener('mouseover', e => { const i = e.target.closest('td.tg-h img'); if (i) phong(i.closest('td'), mon(i)); });
      h.addEventListener('mouseout', e => { if (e.target.closest('td.tg-h img')) dongPhong(); });
      h.addEventListener('dragover', e => { if (e.target.closest('td.tg-h')) e.preventDefault(); });
      h.addEventListener('drop', e => { const td = e.target.closest('td.tg-h'); if (td) { e.preventDefault(); datHinh(mon(td), e.dataTransfer.files[0]); } });
    }
  }
})();

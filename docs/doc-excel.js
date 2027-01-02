/* Doc bang bao gia / phu luc / quyet toan trong file Excel (.xlsx) -> tung mon.
   Dung chung cho trang web va kiem thu (node). Doc ngay trong trinh duyet, khong gui file di dau. */
(function (goc) {
  const bo = s => String(s ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd').replace(/Đ/g, 'D').toLowerCase().replace(/\s+/g, ' ').trim();
  const chu = v => v == null || typeof v === 'object' ? '' : String(v).replace(/\s+/g, ' ').trim();
  const so = v => {
    if (typeof v === 'number') return isFinite(v) ? v : null;
    if (typeof v !== 'string') return null;
    const t = v.trim().replace(/\s*(đ|vnđ|vnd|₫)$/i, '');
    if (/^-?\d{1,3}([.,]\d{3})+$/.test(t)) return Number(t.replace(/[.,]/g, ''));
    return /^-?\d+([.,]\d+)?$/.test(t) ? Number(t.replace(',', '.')) : null;
  };

  /* ExcelJS -> luoi o don gian: [{ ten, an, d: [[gia tri]], gop: [{r0,c0,r1,c1}] }] (chi so tu 0) */
  function giaTri(v) {
    if (v == null || typeof v !== 'object') return v ?? null;
    if (v instanceof Date) return v.toISOString().slice(0, 10);
    if (v.richText) return v.richText.map(x => x.text).join('');
    if ('result' in v) return giaTri(v.result);
    if ('error' in v || 'formula' in v || 'sharedFormula' in v) return null;
    if ('text' in v) return giaTri(v.text);
    return null;
  }
  function tuExcelJS(wb) {
    return wb.worksheets.map(ws => {
      const d = [];
      ws.eachRow({ includeEmpty: false }, (row, r) => {
        if (r > 3000) return; const x = [];
        row.eachCell({ includeEmpty: false }, (o, c) => { if (c <= 40 && !(o.isMerged && o.master !== o)) x[c - 1] = giaTri(o.value); });
        d[r - 1] = Array.from(x, v => v ?? null);
      });
      for (let i = 0; i < d.length; i++) d[i] = d[i] || [];
      const gop = ((ws.model && ws.model.merges) || []).map(m => {
        const k = String(m).match(/^([A-Z]+)(\d+):([A-Z]+)(\d+)$/); if (!k) return null;
        const cot = s => [...s].reduce((a, ch) => a * 26 + ch.charCodeAt(0) - 64, 0) - 1;
        return { r0: +k[2] - 1, c0: cot(k[1]), r1: +k[4] - 1, c1: cot(k[3]) };
      }).filter(Boolean);
      return { ten: ws.name, an: ws.state && ws.state !== 'visible', d, gop };
    });
  }

  // vai tro cua 1 cot theo tieu de
  const VAI = [
    ['tt', /thanh ?tien|thanh ?gia|^gia$|^gia ?\(|^tong( cong| tien)?$|^tong nhan cong/],
    ['dg', /don ?gia/],
    ['dvt', /^dvt|don vi|^d\.? ?v\.? ?t|^dv$/],
    ['kl', /khoi ?luong|k\.? ?luong|\bkl\b/],
    ['sl', /so luong|^sl\b/],
    ['ghi', /ghi chu|hinh anh|chenh lech|dien ?tich|kich thuoc|chiet khau|^ma\b|ma so|vi tri|tham khao/],
    ['ten', /^ten|hang ?muc|noi dung|cong tac|san pham|danh muc/],
    ['mota', /dien giai|chi tiet|mo ta|vat lieu|chat lieu|quy cach|tieu chuan/],
    ['stt', /^stt|^tt$|^so tt/]
  ];
  const vaiCua = h => { for (const [k, r] of VAI) if (r.test(h)) return k; return ''; };
  const LA_TIEU_DE = /^(don gia|thanh tien|kl$|khoi luong|vat tu|nhan cong|rong|sau$|cao$|dai$)/;

  function timTieuDe({ d, gop }) {
    const h = d.slice(0, 85).map(r => r.slice());
    for (const m of gop) {
      if (!d[m.r0] || d[m.r0][m.c0] == null) continue;
      for (let r = m.r0; r <= Math.min(m.r1, m.r0 + 3, h.length - 1); r++) for (let c = m.c0; c <= m.c1 && c < 40; c++) if (h[r]) h[r][c] = d[m.r0][m.c0];
    }
    for (let i = 0; i < Math.min(d.length, 80); i++) {
      const x = d[i].map(bo);
      if (x.filter(Boolean).length < 3 || !x.some(v => ['ten', 'mota', 'stt'].includes(vaiCua(v)))) continue;
      const duoi = (d[i + 1] || []).map(bo).filter(v => LA_TIEU_DE.test(v)).length >= 2;
      // tieu de 1 dong, hoac 2 dong (dong tren gom nhom: HOP DONG / QUYET TOAN, VAT TU / NHAN CONG)
      for (const n of duoi ? [2, 1] : [1]) {
        const cot = [], rong = Math.max(...h.slice(i, i + n).map(r => r.length));
        for (let c = 0; c < rong; c++) {
          const p = []; for (let k = 0; k < n; k++) { const v = bo((h[i + k] || [])[c]); if (v && !p.includes(v) && isNaN(v)) p.push(v); }
          cot.push(p);
        }
        const vai = cot.map(p => p.length ? (vaiCua(p[p.length - 1]) || vaiCua(p[0])) : '');
        if (vai.includes('dg') && vai.includes('tt')) return { i, n, cot: cot.map(p => p.join(' ')), vai };
      }
    }
    return null;
  }

  function chonCot({ vai, cot }) {
    const ds = k => vai.map((v, i) => v === k ? i : -1).filter(i => i >= 0);
    const c = { stt: ds('stt')[0] ?? -1, ten: ds('ten')[0] ?? ds('mota')[0] ?? -1, dvt: ds('dvt')[0] ?? -1 };
    c.mota = ds('mota').filter(i => i !== c.ten).slice(0, 1);
    const laQT = i => /quyet toan|\bqt\b|thuc te|nghiem thu/.test(cot[i]);
    const kl = ds('kl').length ? ds('kl') : ds('sl'), dg = ds('dg').filter(i => !/tham khao/.test(cot[i])), tt = ds('tt').filter(i => !/tham khao/.test(cot[i]));
    const bo3 = loc => ({ kl: kl.filter(loc)[0] ?? -1, dg: dg.filter(loc), tt: tt.filter(loc) });
    if (tt.some(laQT) && tt.some(i => !laQT(i))) {
      c.qt = bo3(laQT); c.hd = bo3(i => !laQT(i));
      if (!c.qt.dg.length) c.qt.dg = c.hd.dg;
    } else c.hd = bo3(() => true);
    for (const b of [c.hd, c.qt]) if (b) {
      const vt = b.dg.filter(i => /vat tu|nhan cong/.test(cot[i]));
      b.dgCong = vt.length === 2; // don gia = vat tu + nhan cong
      b.dg = b.dgCong ? vt : b.dg.slice(0, 1);
      b.tt = b.tt.slice(-1)[0] ?? -1; // nhieu cot tien (vat tu, nhan cong, tong): lay cot tong cuoi
    }
    return c;
  }

  const TONG = /^([ivx\d]{1,4}[.)] )?(tong|cong( |:|$)(?!tac|trinh)|gia tri|thue|vat\b(?! ?(tu|lieu))|\d+ ?% ?(thue|vat)|(so tien )?(da )?tam ung|da (tam ung|thanh toan|thu|nhan)|(thanh toan )?con (lai|phai)|lam tron|giam gia|chiet khau|dat coc|coc( |$))/;
  const HET = /dai dien (ben|chu dau tu|nha thau|theo)|^bang chu|nguoi lap|^giam doc/;

  function docTrang(L) {
    const td = timTieuDe(L); if (!td) return null;
    const c = chonCot(td); if (c.ten < 0) return null;
    const mon = [], tong = []; let nhom = '', vat = null;
    const lay = (b, r) => b && {
      kl: so(r[b.kl]), tt: so(r[b.tt]),
      dg: b.dgCong ? (b.dg.some(j => so(r[j]) != null) ? b.dg.reduce((s, j) => s + (so(r[j]) || 0), 0) : null) : so(r[b.dg[0]])
    };
    const coGia = x => x && (x.dg != null || x.kl != null);
    for (let i = td.i + td.n; i < L.d.length; i++) {
      const r = L.d[i]; if (!r.some(v => v != null && v !== '')) continue;
      const chuoi = r.filter(v => typeof v === 'string' && v.trim()).map(bo), dau = chuoi.find(v => !/^[\d.\-ivx]+$/.test(v) && v.length > 1) || '';
      if (mon.length && chuoi.some(v => HET.test(v))) break;
      if (/^_?\(?1\)?$/.test(bo(r[c.stt])) && /^_?\(?2\)?$/.test(bo(r[c.ten]))) continue; // dong danh so cot
      if (chuoi.filter(v => /^(stt|don gia.*|thanh tien.*|dvt)$/.test(v)).length >= 2) continue;
      const hd = lay(c.hd, r), qt = lay(c.qt, r), b = qt || hd, tenM = chu(r[c.ten]), dvt = chu(r[c.dvt]);
      if (chuoi.some(v => TONG.test(v)) && TONG.test(dau) && !(hd.dg != null && hd.kl != null)) {
        const m = dau.match(/(\d+(?:[.,]\d+)?) ?%/), laVat = /vat|thue|gtgt/.test(dau) && !/truoc|sau|chua|bao gom|gom /.test(dau);
        const p = m ? Number(m[1].replace(',', '.')) / 100 : r.find(v => typeof v === 'number' && v > 0 && v < 0.2);
        if (laVat && p > 0 && p < 0.2) vat = p;
        const n = r.filter(v => typeof v === 'number' && Math.abs(v) > 1), v = b.tt ?? (n.length ? n[n.length - 1] : null);
        // giam gia / chiet khau tru thang vao gia tri: giu thanh 1 mon am
        if (v != null && /giam gia|chiet khau/.test(dau)) { mon.push({ dong: i + 1, nhom: '', stt: '', ten: chu(r.find(x => typeof x === 'string' && TONG.test(bo(x)))).slice(0, 200) || 'Giảm giá', dien_giai: '', dvt: '', so_luong: null, don_gia: null, thanh_tien: -Math.abs(v), giam: true }); continue; }
        if (v != null) tong.push({ dong: i + 1, ten: dau.slice(0, 60), v, vat: laVat });
        continue;
      }
      if (!coGia(hd) && !coGia(qt) && !dvt) {
        // dong tieu de nhom (co the kem tong nhom); con lai la mon tron goi chi ghi thanh tien
        const s = bo(r[c.stt]);
        if (b.tt == null || s === '' || /^([a-z]|[ivx]+)[.)]?$/.test(s) || /^phan/.test(s)) { if (tenM) nhom = tenM.slice(0, 120); continue; }
      }
      const x = { dong: i + 1, nhom, stt: chu(r[c.stt]).slice(0, 20), ten: tenM.slice(0, 400), dien_giai: c.mota.map(j => chu(r[j])).join('').slice(0, 600), dvt: dvt.slice(0, 30),
        so_luong: b.kl, don_gia: b.dg, thanh_tien: b.tt || 0, trong: b.tt == null };
      if (qt) { x.so_luong_hd = hd.kl; x.don_gia_hd = hd.dg; x.thanh_tien_hd = hd.tt || 0; }
      if (!x.ten && !x.thanh_tien && !x.thanh_tien_hd) continue;
      if (b.kl != null && b.dg != null && b.tt && Math.abs(b.kl * b.dg - b.tt) > Math.max(1, Math.abs(b.tt) * 0.01)) x.lech = b.kl * b.dg;
      x.chiTien = !coGia(hd) && !coGia(qt); // chi co thanh tien: tong nhom, hoac mon tron goi
      mon.push(x);
    }
    // bo cac dong chi la tong nhom (bang tong cac mon ngay duoi) hoac nhac lai 1 tong da co
    const gan = (a, b) => Math.abs(a - b) <= Math.max(1, Math.abs(b) * 1e-5);
    for (let i = 0; i < mon.length; i++) {
      const x = mon[i]; if (!x.chiTien || !x.thanh_tien) continue;
      let s = 0, j = i + 1; for (; j < mon.length && !mon[j].giam; j++) { if (j > i + 1 && gan(s, x.thanh_tien) && (mon[j].chiTien || mon[j].thanh_tien)) break; s += mon[j].thanh_tien; }
      if (j > i + 1 && gan(s, x.thanh_tien)) { for (let k = i + 1; k < j; k++) mon[k].nhom = x.ten.slice(0, 120); mon.splice(i--, 1); }
      else if (tong.some(t => gan(t.v, x.thanh_tien))) mon.splice(i--, 1);
    }
    if (!mon.length) return null;
    const cong = mon.reduce((s, x) => s + x.thanh_tien, 0), congHD = c.qt ? mon.reduce((s, x) => s + x.thanh_tien_hd, 0) : null;
    const gia = mon.map(x => Math.abs(x.don_gia || x.thanh_tien)).filter(Boolean).sort((a, b) => a - b), giua = gia[gia.length >> 1] || 0;
    const nghin = giua > 0 && giua < 20000 && cong < 3e6;
    const khop = tong.find(t => !t.vat && cong && Math.abs(t.v - cong) <= (nghin ? 1 : 1000)) || null;
    const dauTrang = L.d.slice(0, td.i).flat().filter(v => typeof v === 'string').join(' '), sh = dauTrang.match(/(\d+)\s*-\s*TTNT\s*\/\s*(\d{4})/i);
    return { trang: L.ten, an: !!L.an, soHD: sh ? `HĐ ${sh[1]}-TTNT/${sh[2]}` : null, mon, tong, vat, cong, congHD, khop, nghin, coQT: !!c.qt,
      tongFile: khop || tong.find(t => !t.vat && /tong|cong|gia tri/.test(t.ten)) || null,
      cot: td.cot.filter((t, i) => td.vai[i] && td.vai[i] !== 'ghi'), dongTieuDe: td.i + 1 };
  }

  function docFile(trang) {
    const ds = trang.map(t => { try { return docTrang(t); } catch (e) { return null; } }).filter(Boolean);
    // trang de xuat: khong an, khop tong, nhieu mon; trang "fail", tinh gia noi bo xep sau
    const diem = k => (k.an ? -1e6 : 0) + (k.khop ? 1e4 : 0) + (k.cong ? 1e3 : 0) + (/fail|\bcu\b|copy|tinh gia/.test(bo(k.trang)) ? -500 : 0) + (/quyet toan/.test(bo(k.trang)) ? 300 : 0) + Math.min(k.mon.length, 400);
    return { ds, chon: ds.length ? ds.reduce((a, b) => diem(b) > diem(a) ? b : a) : null };
  }
  /* Bang tinh gia chung (mau 08_TINH GIA THEO DOI TAC): moi mon 1 dong, co cot Ma du an. Chi lay phan bao gia, khong dung toi gia von */
  const COT_BG = { ma_ct: 'ma du an', cong_trinh: 'cong trinh', phong: 'phong / khu vuc', ten: 'hang muc', mo_ta: 'chi tiet / vat lieu', d: 'dai (mm)', r: 'rong (mm)', c: 'cao (mm)', dvt: 'dvt', khoi_luong: 'khoi luong', don_gia: 'don gia bao', thanh_tien: 'gia bao', bo: 'bo (x)', kt: 'kiem tra' };
  /* Trang DU AN cua mau gon: chi lay du an Da chot, gia truoc VAT va VAT %. Khong doc von, loi. Mau cu khong co cot Gia da chot thi bo qua */
  function docDuAn(luoi) {
    const L = luoi.find(x => bo(x.ten) === 'du an'); if (!L) return [];
    const i = L.d.slice(0, 12).findIndex(r => { const x = r.map(bo); return x.includes('ma du an') && x.includes('gia da chot') && x.includes('vat %'); });
    if (i < 0) return [];
    const td = L.d[i].map(bo), o = (r, t) => r[td.indexOf(t)], ds = [];
    for (const r of L.d.slice(i + 1)) {
      const ma = chu(o(r, 'ma du an')); if (!ma || bo(o(r, 'tinh trang')) !== 'da chot') continue;
      let vat = so(o(r, 'vat %')); if (vat != null && vat >= 1) vat /= 100;
      ds.push({ ma, ten: chu(o(r, 'cong trinh')), gia: so(o(r, 'gia da chot')), vat });
    }
    return ds;
  }
  function docBangGia(luoi) {
    for (const L of luoi) {
      const i = L.d.slice(0, 12).findIndex(r => { const x = r.map(bo); return x.includes('ma du an') && x.includes('hang muc') && x.includes('don gia bao'); });
      if (i < 0) continue;
      const td = L.d[i].map(bo), v = {}; for (const k in COT_BG) v[k] = td.indexOf(COT_BG[k]);
      const cd = luoi.find(x => bo(x.ten) === 'cai dat'), o = cd && cd.d.slice(0, 20).find(r => bo(r[0]) === 'doi tac');
      const mon = []; let canXem = 0;
      for (let j = i + 1; j < L.d.length; j++) {
        const r = L.d[j], ten = chu(r[v.ten]); if (!ten) continue;
        const kt = chu(r[v.kt]), la = bo(r[v.bo]) !== '', kich = ['d', 'r', 'c'].map(k => r[v[k]]).filter(x => x != null && x !== '' && x !== 0).map(chu).join(' × ');
        if (kt && kt !== 'OK' && !la) canXem++;
        mon.push({ dong: j + 1, ma_ct: chu(r[v.ma_ct]) || null, cong_trinh: chu(r[v.cong_trinh]) || null, phong: chu(r[v.phong]) || null, ten, mo_ta: chu(r[v.mo_ta]).slice(0, 500) || null, kich_thuoc: kich || null, dvt: chu(r[v.dvt]).toLowerCase() || null, khoi_luong: so(r[v.khoi_luong]), don_gia: so(r[v.don_gia]), thanh_tien: so(r[v.thanh_tien]), bo: la });
      }
      return { doi_tac: chu(o && o[2]).toUpperCase(), mon, canXem, duAn: docDuAn(luoi) };
    }
    return null;
  }

  /* File theo doi mua vat tu: moi cua hang moi nam 1 trang (TÊN CỬA HÀNG 2026), cot NGÀY / THÀNH TIỀN / TỔNG.
     Moi phieu bat dau o dong co ngay. Tra ve [{ trang, nam, ten, dau, phieu: [{ dong, ngay, mon, tien, lech, vat, ghi }] }] */
  const iso = t => new Date(t).toISOString().slice(0, 10);
  function docVatTu(luoi) {
    return luoi.filter(t => !t.an).map(t => {
      const i = t.d.slice(0, 10).findIndex(r => { const h = r.map(bo); return h.some(x => x === 'ngay') && h.includes('thanh tien') && h.includes('tong'); });
      const nam = +(t.ten.match(/20\d\d/) || [0])[0]; if (i < 0 || !nam) return null;
      const h = t.d[i].map(bo), cN = h.indexOf('ngay'), cT = h.indexOf('tong'), cTT = h.indexOf('thanh tien'), cM = h.findIndex(x => /^(ten|mat hang)/.test(x));
      let truoc = Date.UTC(nam, 0, 1); const phieu = []; let p = null;
      // o ngay hay bi dao ngay/thang: lay cach doc gan phieu truoc nhat. Ngay go chu (18/04/2026) thi ro rang
      const docNgay = v => {
        const m = typeof v === 'string' && v.trim().match(/^(\d{1,2})[\/.-](\d{1,2})[\/.-](\d{4})$/);
        if (m) { const x = Date.UTC(+m[3], m[2] - 1, +m[1]); return new Date(x).getUTCDate() === +m[1] ? x : null; }
        const a = typeof v === 'number' && v > 36526 && v < 73051 ? Date.UTC(1899, 11, 30) + Math.floor(v) * 864e5 : typeof v === 'string' && /^\d{4}-\d\d-\d\d$/.test(v) ? Date.parse(v) : null;
        if (a == null) return null;
        const d = new Date(a), b = d.getUTCDate() <= 12 ? Date.UTC(d.getUTCFullYear(), d.getUTCDate() - 1, d.getUTCMonth() + 1) : a;
        return Math.abs(b - truoc) < Math.abs(a - truoc) ? b : a;
      };
      t.d.slice(i + 1).forEach((r, k) => {
        const dong = i + 2 + k, ng = docNgay(r[cN]), tong = so(r[cT]);
        if (ng != null || (p && p.tong != null && tong)) { if (ng != null) truoc = ng; p = { dong, ngay: iso(truoc), ten: [], tong: null, cong: 0, chu: [] }; phieu.push(p); }
        if (!p) return;
        if (tong) p.tong = tong;
        p.cong += so(r[cTT]) || 0;
        if (cM >= 0 && chu(r[cM]) && chu(r[cM]) !== '0') p.ten.push(chu(r[cM]));
        r.forEach((v, c) => { if (c >= cT && typeof v === 'string' && so(v) == null && chu(v)) p.chu.push(v.trim()); });
      });
      // TỔNG cua 1 phieu doi khi gom ca phieu ngay sau (phieu sau de trong TỔNG): gop lai, khong tinh 2 lan
      for (let k = 0; k + 1 < phieu.length; k++) {
        const a = phieu[k]; let c = a.cong, j = k + 1; if (a.tong == null || !(a.cong < a.tong)) continue;
        while (j < phieu.length && phieu[j].tong == null && c < a.tong) c += phieu[j++].cong;
        if (j > k + 1 && Math.abs(c - a.tong) < 1) { phieu.splice(k + 1, j - k - 1).forEach(x => { a.ten.push(...x.ten); a.chu.push(...x.chu); }); a.cong = c; }
      }
      return {
        trang: t.ten, nam, ten: t.ten.replace(/20\d\d/, '').replace(/\s+/g, ' ').trim(), dau: t.d[i].slice(cT + 1).map(chu).join(' '),
        phieu: phieu.map(p => {
          const ghi = p.chu.join('\n'), v = ghi.match(/vat[^=\n]*=\s*([\d.,]+)/i), tien = Math.round(p.tong ?? p.cong);
          return { dong: p.dong, ngay: p.ngay, tien, lech: p.tong != null && p.cong && Math.abs(p.tong - p.cong) > 1 ? Math.round(p.cong) : null, ghi,
            vat: v ? Number(v[1].replace(/\D/g, '')) || 0 : 0, mon: p.ten.slice(0, 3).join(', ') + (p.ten.length > 3 ? ` và ${p.ten.length - 3} món khác` : '') };
        }).filter(p => p.tien)
      };
    }).filter(Boolean);
  }

  goc.DocExcel = { docVatTu, docBangGia, docFile, docTrang, tuExcelJS, bo, so };
})(typeof window !== 'undefined' ? window : module.exports);

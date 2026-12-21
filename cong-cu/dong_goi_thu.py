"""Gop index.html + du-lieu-thu.js thanh 1 file chay thu (khong can Supabase)."""
import sys, pathlib
web = pathlib.Path(__file__).resolve().parent.parent / "web"
html = (web / "index.html").read_text(encoding="utf-8")
data = (web / "du-lieu-thu.js").read_text(encoding="utf-8")
html = html.replace('<script src="config.js" onerror="void 0"></script>\n', "")
html = html.replace('<script src="du-lieu-thu.js" onerror="void 0"></script>', "<script>\n" + data + "</script>")
pathlib.Path(sys.argv[1]).write_text(html, encoding="utf-8")

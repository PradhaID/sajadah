"""Draw SVG pages in the real Safari and save them as PNG, without Safari's automation setting.

Usage: python3 safari.py OUT_DIR SVG...   (opens a tab in Safari; the server listens on this Mac only)
Writes NAME.png in colour and plain-NAME.png with everything in black. Surah labels are left out, as in compare.mjs.
"""
import http.server, json, pathlib, re, subprocess, sys, threading

out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
pages = {}
for f in map(pathlib.Path, sys.argv[2:]):
    svg = re.sub(r"<text.*?</text>", "", f.read_text())
    pages[f.stem] = svg; pages["plain-" + f.stem] = re.sub(r'fill="#(?!fff|none)[0-9a-f]{6}"', 'fill="#111111"', svg)
done = threading.Event(); info = {}
HTML = """<!doctype html><meta charset=utf-8><title>Quran page test</title><p id=p>Drawing...</p><script>(async()=>{
const send=(u,b)=>fetch(u,{method:'POST',body:b});
try{const names=await(await fetch('/names')).json();let n=0,slow=0;
for(const name of names){const i=new Image();i.src='/svg/'+name;await i.decode();
const c=document.createElement('canvas');c.width=i.naturalWidth;c.height=i.naturalHeight;const t=performance.now();
c.getContext('2d').drawImage(i,0,0);const b=await new Promise(r=>c.toBlob(r,'image/png'));slow=Math.max(slow,performance.now()-t);
await send('/png/'+name,b);p.textContent=++n+' of '+names.length}
await send('/done',JSON.stringify({agent:navigator.userAgent,pages:n,slowest:Math.round(slow)}));p.textContent='Finished. You can close this tab.'
}catch(e){await send('/done',JSON.stringify({error:String(e)}));p.textContent=e}})()</script>"""


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def reply(self, body=b"", kind="text/html"):
        self.send_response(200); self.send_header("Content-Type", kind); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        name = self.path.rsplit("/", 1)[-1]
        if self.path == "/names": self.reply(json.dumps(list(pages)).encode(), "application/json")
        elif self.path.startswith("/svg/") and name in pages: self.reply(pages[name].encode(), "image/svg+xml")
        elif self.path == "/": self.reply(HTML.encode())
        else: self.send_error(404)
    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"])); name = self.path.rsplit("/", 1)[-1]
        if self.path.startswith("/png/") and name in pages: (out / f"{name}.png").write_bytes(body)
        elif self.path == "/done": info.update(json.loads(body)); done.set()
        self.reply()


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
subprocess.run(["open", "-a", "Safari", f"http://127.0.0.1:{server.server_port}/"], check=True)
print(json.dumps(info) if done.wait(90) else "Safari did not finish in 90 seconds")

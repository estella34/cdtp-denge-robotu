"""Robot yokken onun yerine gecer: uygulamaya ayni adresle ayni bilgiyi verir. Kurulum gerekmez.
Calistir: python3 sahte_robot.py   ->  uygulamada robot adresi: http://<Mac'in adresi>:8080
Tarayicidan yonet: /sarj  (ac/kapa)   /devril  (3 sn devrik)   /kop  (4 sn cevap vermez)"""
import json, math, random, socket, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
D = dict(sarj=False, devril=0., kop=0., t0=time.time())
def durum():
    t = time.time()-D['t0']; dev = time.time() < D['devril']
    return dict(v=1, ms=int(t*1000), egim=62.0 if dev else round(1.6*math.sin(3.8*t)+random.gauss(0, .3), 2), dengede=not dev,
                pil=round(12.1+(.3 if D['sarj'] else 0)-t/36000, 2), sarj=D['sarj'])
class H(BaseHTTPRequestHandler):
    def do_GET(s):
        y = s.path.split('?')[0]; n = time.time()
        if y == '/sarj': D['sarj'] = not D['sarj']
        elif y == '/devril': D['devril'] = n+3
        elif y == '/kop': D['kop'] = n+4
        elif y != '/durum': return s.send_error(404)
        elif n < D['kop']: time.sleep(max(0, D['kop']-n))
        b = json.dumps(durum()).encode(); s.send_response(200)
        for k, v in (('Content-Type', 'application/json'), ('Content-Length', str(len(b))), ('Access-Control-Allow-Origin', '*')): s.send_header(k, v)
        s.end_headers(); s.wfile.write(b)
    def log_message(s, *a): pass
if __name__ == '__main__':
    try: k = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); k.connect(('10.255.255.255', 1)); ip = k.getsockname()[0]
    except OSError: ip = '127.0.0.1'
    print(f'Sahte robot açık. Uygulamaya yaz: http://{ip}:8080', flush=True); ThreadingHTTPServer(('', 8080), H).serve_forever()

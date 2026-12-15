"""Disposable localhost cloud fixture for Safari/Home Screen UI tests.

Never bind this server to a public interface or use a real account.
"""
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from pathlib import Path
from urllib.parse import urlparse, parse_qs
from threading import RLock
from datetime import datetime, timezone
import json
import re
import uuid

ROOT = Path(__file__).resolve().parents[2]
OWNER = '6fb22e3b-c742-4e4f-8790-32e2c7028628'
STAMP = '2026-12-15T16:00:00Z'
NAMES = ['authors','series','collections','books','editions','reading_sessions','short_stories','book_collections','reading_challenges','reading_challenge_wins','user_settings']
TABLES = {name: [] for name in NAMES}
TABLES.update({
    'authors':[dict(id='11111111-1111-4111-8111-111111111111',user_id=OWNER,name='Fixture Author',created_at=STAMP,updated_at=STAMP)],
    'books':[dict(id='22222222-2222-4222-8222-222222222222',user_id=OWNER,author_id='11111111-1111-4111-8111-111111111111',title='Offline Test Book',status='Read',times_read=1,language='English',notes='Original fixture notes',created_at=STAMP,updated_at=STAMP)],
    'reading_sessions':[dict(id='33333333-3333-4333-8333-333333333333',user_id=OWNER,book_id='22222222-2222-4222-8222-222222222222',status='Read',year_read=2026,finished_on='2026-12-01',created_at=STAMP,updated_at=STAMP)],
    'user_settings':[dict(user_id=OWNER,genre_colors={},rating_scale=10,picker_categories=[],library_updated_at=STAMP,updated_at=STAMP)],
})
LOCK = RLock()
OFFLINE = False

def stamp():
    return datetime.now(timezone.utc).isoformat()

class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        print(self.command,self.path,fmt % args,flush=True)

    def respond(self, value, content_type='application/json', status=200):
        data=value if isinstance(value,bytes) else json.dumps(value).encode()
        self.send_response(status)
        self.send_header('Content-Type',content_type)
        self.send_header('Content-Length',str(len(data)))
        self.end_headers();self.wfile.write(data)

    def handle_request(self):
        global OFFLINE
        parsed=urlparse(self.path); path=parsed.path
        if path=='/fixture-control/offline':
            OFFLINE=True;return self.respond({'offline':True})
        if path=='/fixture-control/online':
            OFFLINE=False;return self.respond({'offline':False})
        if path=='/fixture-control/change':
            TABLES['books'][0]['title']='Cloud Conflict Title'
            TABLES['books'][0]['updated_at']=stamp()
            TABLES['user_settings'][0]['library_updated_at']=stamp()
            return self.respond({'changed':True})
        if path=='/fixture-control/state':
            return self.respond(TABLES)
        if OFFLINE:
            self.connection.close();self.close_connection=True;return
        if path in ['/', '/index.html']:
            html=(ROOT/'index.html').read_text()
            html=html.replace("const SUPABASE_URL = 'https://fwjblysdbjcceclzjnkk.supabase.co';", "const SUPABASE_URL = location.origin + '/fixture-cloud';")
            html=html.replace('<script>','<script>'+(Path(__file__).with_name('browser-fixture.js')).read_text()+'\n',1)
            html=re.sub(r'init\(\)\.then\(\(\) => applyHashRoute\(\)\)\.catch\(error => \{.*?\n\}\);','initBrowserFixture();',html,flags=re.S)
            html=html.replace('<title>My Reading Tracker</title>','<title>MRT Offline Test Lab</title><meta name="apple-mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-title" content="MRT Test Lab">')
            return self.respond(html.encode(),'text/html; charset=utf-8')
        if path=='/offline-worker.js':
            return self.respond((ROOT/'offline-worker.js').read_bytes(),'text/javascript')
        if path.startswith('/assets/'):
            file=ROOT/path.lstrip('/')
            if file.is_file() and file.resolve().is_relative_to(ROOT):
                return self.respond(file.read_bytes(),'image/png')
        if path.startswith('/fixture-cloud/rest/v1/'):
            table=path.split('/')[-1]
            rows=TABLES.setdefault(table,[]);params=parse_qs(parsed.query)
            def matches(row):
                for field,values in params.items():
                    if field in ['select','order','limit','offset','on_conflict']:continue
                    value=values[0]
                    actual=str(row.get(field,'')).lower() if isinstance(row.get(field),bool) else str(row.get(field,''))
                    if value.startswith('eq.') and actual!=value[3:]:return False
                    if value=='is.null' and row.get(field) is not None:return False
                return True
            selected=[row for row in rows if matches(row)]
            if self.command=='GET':
                if table=='books' and '(' in params.get('select',[''])[0]:
                    selected=[dict(row,authors=next((a for a in TABLES['authors'] if a['id']==row.get('author_id')),None),series=None,editions=[e for e in TABLES['editions'] if e['book_id']==row['id']],reading_sessions=[s for s in TABLES['reading_sessions'] if s['book_id']==row['id']],short_stories=[]) for row in selected]
                offset=int(params.get('offset',['0'])[0]);limit=int(params.get('limit',['1000'])[0])
                return self.respond(selected[offset:offset+limit])
            body=json.loads(self.rfile.read(int(self.headers.get('Content-Length',0))) or 'null')
            now=stamp()
            if self.command=='POST':
                selected=[]
                for item in body if isinstance(body,list) else [body]:
                    row=dict(item)
                    row.setdefault('id',str(uuid.uuid4()));row.setdefault('user_id',OWNER)
                    row.setdefault('created_at',now);row['updated_at']=now
                    rows.append(row);selected.append(row)
            elif self.command=='PATCH':
                for row in selected:row.update(body,updated_at=now)
            elif self.command=='DELETE':TABLES[table]=[row for row in rows if row not in selected]
            TABLES['user_settings'][0]['library_updated_at']=now
            return self.respond(selected)
        return self.respond([],status=200)

    def do_GET(self):
        with LOCK:self.handle_request()
    do_POST=do_GET
    do_PATCH=do_GET
    do_DELETE=do_GET

if __name__=='__main__':
    print('Isolated MRT fixture at http://127.0.0.1:8765',flush=True)
    ThreadingHTTPServer(('127.0.0.1',8765),Handler).serve_forever()

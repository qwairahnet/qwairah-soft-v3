# قـويــره سوفت — غلاف أندرويد (python-for-android / bootstrap=webview)
# يشغّل خادماً محلياً صغيراً يقدّم ملفات www ثم يعرضها الـ WebView. لا يحتاج إنترنت.
import os, threading, http.server, socketserver
PORT = 5000
WWW = os.path.join(os.path.dirname(os.path.abspath(__file__)), "www")
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=WWW, **k)
    def log_message(self, *a): pass
socketserver.TCPServer.allow_reuse_address = True
srv = socketserver.ThreadingTCPServer(("127.0.0.1", PORT), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
# مع bootstrap=webview يفتح التطبيق http://127.0.0.1:5000 تلقائياً
import time
while True: time.sleep(3600)

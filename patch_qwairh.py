import shutil
import sys
from pathlib import Path

# الاسم الجديد المطلوب للملف عند إرساله إلى ملفات الهاتف (يمكن تمريره كوسيط من سطر الأوامر)
new_name = sys.argv[1] if len(sys.argv) > 1 else "QWAIRH_VOICE.html"
if not new_name.lower().endswith(".html"):
    new_name += ".html"

# مسار الوجهة في ملفات الهاتف (التنزيلات)
dest_dir = Path("/sdcard/Download")
dest_dir.mkdir(parents=True, exist_ok=True)
dest_file = dest_dir / new_name

path = Path("QWAIRH.html")
html = path.read_text(encoding="utf-8")

# 1) إخفاء الأشرطة الأربع العلوية (النقدية والبنوك، مديونية العملاء، مستحقات الموردين، قيمة المخزون) في dash()
old_kpis_line = (
    " return `<div class=\"kpis\">"
    "${kp('💰','النقدية والبنوك',cash)}"
    "${kp('📥','مديونية العملاء',recv,'g')}"
    "${kp('📤','مستحقات الموردين',pay,'o')}"
    "${kp('📦','قيمة المخزون',stock)}"
    "${kp('🛒','مبيعات اليوم',todaySales,'g')}"
    "${kp('📈','صافي ربح الشهر',rev-exp,(rev-exp)>=0?'g':'o')}</div>`"
)

new_kpis_line = (
    " return `<div class=\"kpis\">"
    "${kp('🛒','مبيعات اليوم',todaySales,'g')}"
    "${kp('📈','صافي ربح الشهر',rev-exp,(rev-exp)>=0?'g':'o')}</div>`"
)

if old_kpis_line in html:
    html = html.replace(old_kpis_line, new_kpis_line, 1)
elif not (
    " return `<div class=\"kpis\">"
    "${kp('🛒','مبيعات اليوم',todaySales,'g')}"
    "${kp('📈','صافي ربح الشهر',rev-exp,(rev-exp)>=0?'g':'o')}</div>`"
) in html:
    raise RuntimeError("لم يتم العثور على سطر .kpis المتوقع في dash()")

# 2) إضافة بلاطة الصوت في HOME_TILE_DEFS
old_tile_def = " ['summary','🧮','المركز المالي السريع','نقدية • ديون • موردون • مخزون • مبيعات • ربح',2,'L'],"
new_tile_def = (
    " ['summary','🧮','المركز المالي السريع','مبيعات اليوم • صافي ربح الشهر',2,'L'],\n"
    " ['voice','🎙️','الأوامر الصوتية','إدخال ونطق صوتي للمخزون والنظام',2,'L'],"
)

if old_tile_def in html:
    html = html.replace(old_tile_def, new_tile_def, 1)
elif "['voice','🎙️','الأوامر الصوتية'" not in html:
    raise RuntimeError("لم يتم العثور على تعريف بلاطة summary في HOME_TILE_DEFS")

# 3) ربط مفتاح voice في tileActionFn وإضافة دالة openVoiceMenu()
old_action_map = "  summary:\"go('summary')\","
new_action_map = "  summary:\"go('summary')\",voice:\"openVoiceMenu()\","

if old_action_map in html:
    html = html.replace(old_action_map, new_action_map, 1)
elif 'voice:"openVoiceMenu()"' not in html:
    raise RuntimeError("لم يتم العثور على مفتاح summary في tileActionFn")

voice_helper = """
function openVoiceMenu(){
 const body=`<div class="card">
  <div class="note">تحكم صوتي مباشر: استمع إلى تنبيهات المخزون أو نفّذ أمراً صوتياً للانتقال السريع.</div>
  <div class="actions">
   <button type="button" class="btn orange" onclick="checkStockVoiceAlert(null,null)">📦 نطق حالة المخزون</button>
   <button type="button" class="btn gold" onclick="startVoiceCommand()">🎙️ التحدث بأمر الآن</button>
  </div>
  <div id="vc_cmd_out" class="muted" style="margin-top:8px"></div>
 </div>`;
 modal({title:'🎙️ القائمة الصوتية',body,buttons:[{label:'إغلاق',cls:'btn'}]});
}
function startVoiceCommand(){
 const SR=window.SpeechRecognition||window.webkitSpeechRecognition;
 const out=$('#vc_cmd_out');
 if(!SR){toast('المتصفح/الجهاز لا يدعم التعرف على الصوت','err');return}
 const rec=new SR();
 rec.lang=(DB?.settings?.voice?.lang)||'ar-YE';
 rec.interimResults=false;
 rec.onresult=ev=>{
  const txt=(ev.results[0][0].transcript||'').trim();
  if(out)out.textContent='تم سماع: '+txt;
  const n=normName(txt);
  if(n.includes('مبيع'))go('invoices',{kind:'sale'});
  else if(n.includes('مشتري'))go('invoices',{kind:'purchase'});
  else if(n.includes('سند'))go('vouchers');
  else if(n.includes('قيد'))go('journals');
  else if(n.includes('حساب'))go('accounts');
  else if(n.includes('مخز')||n.includes('صنف'))go('stock');
  else if(n.includes('تقرير'))go('reports');
  else speakText('تم سماع: '+txt,true);
 };
 rec.onerror=()=>toast('تعذّر التقاط الصوت','err');
 rec.start();
}
"""

anchor = "const isActive="
if anchor in html and "function openVoiceMenu()" not in html:
    html = html.replace(anchor, voice_helper + "\n" + anchor, 1)

# حفظ النسخة المحدثة داخل مجلد المشروع وإرسالها بالاسم الجديد إلى ملفات الهاتف
path.write_text(html, encoding="utf-8")
shutil.copy2(path, dest_file)

print("تم التحديث والإرسال بنجاح إلى:", dest_file)

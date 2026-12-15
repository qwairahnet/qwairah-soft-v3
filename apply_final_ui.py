import os
import re
import shutil

path = os.path.expanduser("~/qwairah-soft/index.html")
bak = path + ".bak"

if not os.path.exists(bak):
    shutil.copy2(path, bak)

with open(path, "r", encoding="utf-8", errors="replace") as f:
    lines = f.readlines()

# 1) حذف الأشرطة العلوية في السطر 1028 (0-based index 1027)
if len(lines) > 1027:
    lines[1027] = re.sub(
        r"\$\{kp\('💰','النقدية والبنوك',cash\)\}|\$\{kp\('📥','مديونية العملاء',recv,'g'\)\}|\$\{kp\('📤','مستحقات الموردين',pay,'o'\)\}|\$\{kp\('📦','قيمة المخزون',stock\)\}",
        "",
        lines[1027],
    )

# 2) حذف بطاقات KPI العلوية في الأسطر 4105-4108 (0-based indices 4104..4107)
kpi_targets = ("النقدية والبنوك", "مديونية العملاء", "مستحقات الموردين", "قيمة المخزون")
new_lines = []
for idx, line in enumerate(lines):
    if 4100 <= idx <= 4112 and any(k in line for k in kpi_targets):
        continue
    new_lines.append(line)
lines = new_lines

# 3) إضافة زر الصوت داخل القائمة الرئيسية عند أول <button class="tile" ...> في القائمة الرئيسية
voice_tile_line = (
    '    <button type="button" class="tile" id="home-voice-btn" onclick="qwairahToggleVoice()">'
    '<span class="tic">🎙️</span><span><span class="tt">زر الصوت</span><small>تحكم وإدخال صوتي سريع</small></span></button>\n'
)

voice_js_block = """
<script id="qwairah-voice-controller">
(function(){
  if (window.qwairahToggleVoice) return;
  let rec = null, listening = false;
  window.qwairahToggleVoice = function() {
    const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
    const btn = document.getElementById("home-voice-btn");
    if (!SR) {
      if (typeof toast === "function") toast("التعرف الصوتي غير مدعوم في هذا المتصفح", "err");
      else alert("التعرف الصوتي غير مدعوم في هذا المتصفح");
      return;
    }
    if (listening && rec) {
      rec.stop();
      listening = false;
      if (btn) btn.style.outline = "";
      return;
    }
    rec = new SR();
    rec.lang = "ar-YE";
    rec.interimResults = false;
    rec.onstart = () => {
      listening = true;
      if (btn) btn.style.outline = "2px solid #3ddc97";
      if (typeof toast === "function") toast("جارٍ الاستماع...", "ok");
    };
    rec.onresult = (e) => {
      const txt = e.results[0][0].transcript || "";
      listening = false;
      if (btn) btn.style.outline = "";
      if (typeof toast === "function") toast("تم سماع: " + txt, "ok");
      window.dispatchEvent(new CustomEvent("qwairah:voice-result", { detail: { text: txt } }));
    };
    rec.onerror = () => {
      listening = false;
      if (btn) btn.style.outline = "";
    };
    rec.onend = () => {
      listening = false;
      if (btn) btn.style.outline = "";
    };
    rec.start();
  };
})();
</script>
"""

src = "".join(lines)
added_voice = False

if 'id="home-voice-btn"' not in src:
    # البحث عن أول زر tile بعد تعريف renderHomeBalanced أو بعد السطر 4320
    m = re.search(r'(renderHomeBalanced[\s\S]*?)(<button\b[^>]*class="[^"]*\btile\b[^"]*"[^>]*>)', src)
    if m:
        pos = m.start(2)
        src = src[:pos] + voice_tile_line + src[pos:]
        added_voice = True

if "qwairah-voice-controller" not in src:
    if "</body>" in src:
        src = src.replace("</body>", voice_js_block + "\n</body>", 1)
    else:
        src += voice_js_block

with open(path, "w", encoding="utf-8") as f:
    f.write(src)

print("تم تطبيق التعديلات بنجاح. إضافة زر الصوت:", added_voice)

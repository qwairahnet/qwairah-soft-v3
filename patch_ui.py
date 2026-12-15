import os
import re
import shutil

path = os.path.expanduser("~/qwairah-soft/index.html")
bak_path = path + ".bak"

if not os.path.exists(bak_path):
    shutil.copy2(path, bak_path)

with open(path, "r", encoding="utf-8", errors="replace") as f:
    html = f.read()

# 1) إخفاء/إزالة البطاقات أو الأشرطة التي تحتوي على العناوين الخمسة المطلوبة
# الكلمات: النقدية / البنوك / مديونية العملاء / مستحقات الموردين / قيمة المخزون
target_labels = [
    r"النقدية",
    r"البنوك",
    r"مديونية\s*العملاء",
    r"مستحقات\s*الموردين",
    r"قيمة\s*المخزون",
]

removed_blocks = 0

for label in target_labels:
    # محاولة إزالة عنصر HTML (مثل div أو section أو article أو li) يحوي النص المطلوب دون إزالة حاوية الصفحة بالكامل
    pattern = re.compile(
        r'<(div|section|article|li|aside)\b[^>]*>(?:(?!</?\1\b).)*?' + label + r'(?:(?!</?\1\b).)*?</\1>',
        re.DOTALL | re.IGNORECASE
    )
    new_html, count = pattern.subn("", html)
    if count > 0:
        html = new_html
        removed_blocks += count

# إخفاء أي عنصر متبقٍ يطابق العبارات الخمس عبر CSS احتياطي إذا كان التركيب متداخلاً جداً
hide_css = """
<style id="qwairah-hidden-kpis">
  [data-kpi="cash"], [data-kpi="banks"], [data-kpi="receivables"], [data-kpi="payables"], [data-kpi="inventory"],
  .kpi-cash, .kpi-banks, .kpi-receivables, .kpi-payables, .kpi-inventory,
  .summary-cash, .summary-banks, .summary-receivables, .summary-payables, .summary-inventory {
    display: none !important;
  }
</style>
"""
if "qwairah-hidden-kpis" not in html:
    if "</head>" in html:
        html = html.replace("</head>", hide_css + "\n</head>", 1)
    else:
        html = hide_css + "\n" + html

# 2) دمج زر الصوت في القائمة الرئيسية
voice_btn_html = """
<button type="button" id="main-voice-btn" onclick="qwairahToggleVoice()" aria-label="الصوت" title="الصوت" style="display:inline-flex;align-items:center;gap:8px;padding:8px 14px;margin:4px;border-radius:10px;border:1px solid rgba(16,185,129,0.45);background:rgba(16,185,129,0.12);color:inherit;font-family:inherit;font-size:14px;font-weight:700;cursor:pointer;">
  <span id="main-voice-icon">🎙️</span>
  <span id="main-voice-label">الصوت</span>
</button>
"""

voice_script_html = """
<script id="qwairah-voice-controller">
(function() {
  if (window.qwairahToggleVoice) return;
  let recognition = null;
  let listening = false;

  function setVoiceUI(active, statusText) {
    const icon = document.getElementById("main-voice-icon");
    const label = document.getElementById("main-voice-label");
    if (icon) icon.textContent = active ? "⏹️" : "🎙️";
    if (label) label.textContent = statusText || (active ? "إيقاف الصوت" : "الصوت");
  }

  window.qwairahToggleVoice = function() {
    const SpeechRec = window.SpeechRecognition || window.webkitSpeechRecognition;
    if (!SpeechRec) {
      alert("المتصفح أو بيئة التشغيل لا تدعم التعرف الصوتي المباشر.");
      return;
    }

    if (listening && recognition) {
      recognition.stop();
      listening = false;
      setVoiceUI(false, "الصوت");
      return;
    }

    recognition = new SpeechRec();
    recognition.lang = "ar-YE";
    recognition.interimResults = false;
    recognition.maxAlternatives = 1;

    recognition.onstart = function() {
      listening = true;
      setVoiceUI(true, "جارٍ الاستماع...");
    };

    recognition.onresult = function(event) {
      const transcript = event.results[0][0].transcript || "";
      setVoiceUI(false, "الصوت");
      listening = false;
      window.dispatchEvent(new CustomEvent("qwairah:voice-result", { detail: { text: transcript } }));

      // إذا كان هناك حقل بحث أو أمر نشط يمكن تعبئته تلقائياً
      const activeInput = document.querySelector("input[type='search'], input.voice-target, #searchInput, #commandInput");
      if (activeInput && transcript) {
        activeInput.value = transcript;
        activeInput.dispatchEvent(new Event("input", { bubbles: true }));
      }
    };

    recognition.onerror = function() {
      listening = false;
      setVoiceUI(false, "الصوت");
    };

    recognition.onend = function() {
      listening = false;
      setVoiceUI(false, "الصوت");
    };

    recognition.start();
  };
})();
</script>
"""

added_voice = False
if 'id="main-voice-btn"' not in html:
    # البحث عن حاوية القائمة الرئيسية (nav أو قائمة جانبية/رئيسية)
    nav_match = re.search(r'<(nav|ul)\b[^>]*(?:menu|nav|sidebar|main-menu|drawer)[^>]*>', html, re.IGNORECASE)
    if not nav_match:
        nav_match = re.search(r'<nav\b[^>]*>', html, re.IGNORECASE)

    if nav_match:
        insert_pos = nav_match.end()
        html = html[:insert_pos] + voice_btn_html + html[insert_pos:]
        added_voice = True
    elif "</body>" in html:
        html = html.replace("</body>", voice_btn_html + "\n</body>", 1)
        added_voice = True

if "qwairah-voice-controller" not in html:
    if "</body>" in html:
        html = html.replace("</body>", voice_script_html + "\n</body>", 1)
    else:
        html += voice_script_html

with open(path, "w", encoding="utf-8") as f:
    f.write(html)

print(f"تم الحذف/التعديل لكتل الأشرطة: {removed_blocks}")
print(f"تمت إضافة زر الصوت: {added_voice}")

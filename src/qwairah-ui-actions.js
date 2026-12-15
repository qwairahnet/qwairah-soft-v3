(function (global) {
  function getBridge() {
    return global.QwairahBridge || null;
  }

  function applyEmeraldGoldSideTheme() {
    if (document.getElementById('qwairah-emerald-gold-theme')) return;
    const style = document.createElement('style');
    style.id = 'qwairah-emerald-gold-theme';
    style.textContent = `
      .qwairah-side-frame {
        position: relative;
        background:
          linear-gradient(90deg,
            rgba(212, 175, 55, 0.35) 0%,
            rgba(10, 74, 46, 0.92) 8%,
            rgba(5, 20, 14, 0.97) 22%,
            rgba(5, 20, 14, 0.97) 78%,
            rgba(10, 74, 46, 0.92) 92%,
            rgba(255, 215, 0, 0.38) 100%
          ),
          url('QWAIRAH_SOFT.png') center / contain no-repeat,
          linear-gradient(135deg, #042216 0%, #0b4a2f 50%, #03170f 100%);
        border: 1.5px solid #d4af37;
        box-shadow: 0 0 28px rgba(212, 175, 55, 0.25), inset 0 0 35px rgba(0, 0, 0, 0.55);
      }
      .qwairah-hero-logo-box {
        display: flex;
        align-items: center;
        justify-content: center;
        padding: 14px;
        border-radius: 16px;
        background:
          radial-gradient(circle at left center, rgba(255, 215, 0, 0.28), transparent 45%),
          radial-gradient(circle at right center, rgba(212, 175, 55, 0.28), transparent 45%),
          linear-gradient(90deg, #063822 0%, #05140e 30%, #05140e 70%, #074229 100%);
        border: 1px solid rgba(255, 215, 0, 0.55);
      }
      .qwairah-hero-logo-box img {
        max-height: 210px;
        width: auto;
        max-width: 100%;
        object-fit: contain;
        filter: drop-shadow(0 0 12px rgba(255, 215, 0, 0.45));
      }
      .qwairah-fn-grid {
        display: grid;
        grid-template-columns: repeat(auto-fill, minmax(150px, 1fr));
        gap: 8px;
        margin-top: 10px;
      }
      .qwairah-fn-btn {
        background: linear-gradient(145deg, #07281b, #04150e);
        color: #ffd700;
        border: 1px solid #d4af37;
        border-radius: 9px;
        padding: 9px 10px;
        font-family: "Tajawal", sans-serif;
        font-size: 13px;
        font-weight: 700;
        cursor: pointer;
        transition: transform 0.12s ease, box-shadow 0.12s ease;
      }
      .qwairah-fn-btn:active {
        transform: scale(0.97);
        box-shadow: 0 0 12px rgba(255, 215, 0, 0.4);
      }
      .qwairah-fn-btn.gold-accent {
        background: linear-gradient(135deg, #b88b1e, #ffd700, #d4af37);
        color: #05140e;
        font-weight: 800;
      }
      .qwairah-output-box {
        margin-top: 10px;
        padding: 10px;
        border-radius: 9px;
        background: rgba(2, 12, 8, 0.92);
        border: 1px solid rgba(212, 175, 55, 0.45);
        color: #e8fff4;
        font-family: "Tajawal", monospace;
        font-size: 12.5px;
        max-height: 180px;
        overflow-y: auto;
        white-space: pre-wrap;
        word-break: break-word;
      }
    `;
    document.head.appendChild(style);

    const isGenerator = /actvation_panel|activation_generator/i.test(location.pathname + location.href);
    const bgImg = isGenerator ? 'Generator_Qwairah_soft.png' : 'QWAIRAH_SOFT.png';
    if (!isGenerator) {
      document.body.classList.add('qwairah-side-frame');
    }

    const toolbar = document.getElementById('qwairah-native-toolbar');
    if (toolbar && !document.getElementById('qwairah-logo-preview-banner')) {
      const banner = document.createElement('div');
      banner.id = 'qwairah-logo-preview-banner';
      banner.className = 'qwairah-hero-logo-box';
      banner.style.marginBottom = '10px';
      banner.innerHTML = `<img src="${bgImg}" alt="Qwairah Soft Logo" onerror="this.src='QWAIRAH_SOFT.png'" />`;
      toolbar.prepend(banner);
    }
  }

  function setOutput(text) {
    const out = document.getElementById('qwairah-android-output');
    if (out) {
      out.textContent = typeof text === 'string' ? text : JSON.stringify(text, null, 2);
    }
  }

  async function notifyUser(message) {
    setOutput(message);
    const bridge = getBridge();
    if (bridge && typeof bridge.showToast === 'function') {
      try { await bridge.showToast(message, 'short'); } catch (_) {}
    }
  }

  function collectBackupData() {
    if (typeof global.getQwairahBackupPayload === 'function') {
      return global.getQwairahBackupPayload();
    }
    const dump = { app: 'Qwairah Soft', exportedAt: new Date().toISOString(), localStorage: {} };
    try {
      for (let i = 0; i < localStorage.length; i++) {
        const k = localStorage.key(i);
        if (k) dump.localStorage[k] = localStorage.getItem(k);
      }
    } catch (_) {}
    return dump;
  }

  function applyRestoredData(content) {
    if (typeof global.applyQwairahRestoredBackup === 'function') {
      return global.applyQwairahRestoredBackup(content);
    }
    try {
      const parsed = typeof content === 'string' ? JSON.parse(content) : content;
      if (parsed && parsed.localStorage && typeof parsed.localStorage === 'object') {
        Object.keys(parsed.localStorage).forEach((k) => localStorage.setItem(k, parsed.localStorage[k]));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  function readSharePayload(el) {
    const textInput = document.getElementById('qwairah-share-text') || (el && el.getAttribute('data-text-from') && document.querySelector(el.getAttribute('data-text-from')));
    const phoneInput = document.getElementById('qwairah-share-phone') || (el && el.getAttribute('data-phone-from') && document.querySelector(el.getAttribute('data-phone-from')));
    const text = (textInput && (textInput.value || textInput.textContent)) || (el && el.getAttribute('data-share-text')) || 'رسالة من قويرة سوفت (Qwairah Soft)';
    const phone = (phoneInput && (phoneInput.value || phoneInput.textContent)) || (el && el.getAttribute('data-phone')) || '';
    const imagePath = (el && el.getAttribute('data-image-path')) || 'QWAIRAH_SOFT.png';
    return { text, phone, imagePath };
  }

  const actions = {
    async 'backup-create'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const fileName = (el && el.getAttribute('data-file-name')) || `qwairah_backup_${Date.now()}.json`;
      const res = await bridge.createBackup(collectBackupData(), fileName);
      setOutput(res);
      if (res && res.ok) await notifyUser(`تم حفظ النسخة الاحتياطية: ${res.fileName}\nالمسار: ${res.path}`);
      return res;
    },

    async 'backup-restore'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const fileName = (el && el.getAttribute('data-file-name')) || '';
      const res = await bridge.restoreBackup(fileName);
      setOutput(res);
      if (res && res.ok && res.content) {
        applyRestoredData(res.content);
        await notifyUser(`تمت استعادة النسخة الاحتياطية: ${res.fileName}`);
      }
      return res;
    },

    async 'backup-list'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const res = await bridge.listBackups();
      setOutput(res);
      return res;
    },

    async 'share-whatsapp'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const { text, phone, imagePath } = readSharePayload(el);
      const res = await bridge.shareToWhatsApp({ target: 'whatsapp', phone, text, imagePath, fileName: 'QWAIRAH_SOFT.png' });
      setOutput(res);
      return res;
    },

    async 'share-wa-business'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const { text, phone, imagePath } = readSharePayload(el);
      const res = await bridge.shareToWhatsAppBusiness({ target: 'whatsapp_business', phone, text, imagePath, fileName: 'QWAIRAH_SOFT.png' });
      setOutput(res);
      return res;
    },

    async 'share-telegram'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const { text, phone, imagePath } = readSharePayload(el);
      const res = await bridge.shareToTelegram({ target: 'telegram', phone, text, imagePath, fileName: 'Generator_Qwairah_soft.png' });
      setOutput(res);
      return res;
    },

    async 'check-messengers'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const res = await bridge.checkInstalledMessengers();
      setOutput(res);
      return res;
    },

    async 'pick-contact'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const res = await bridge.pickContact();
      setOutput(res);
      if (res && res.ok) {
        const phoneInput = document.getElementById('qwairah-share-phone');
        if (phoneInput && res.phone) phoneInput.value = res.phone;
        document.dispatchEvent(new CustomEvent('qwairah:contact-picked', { detail: res }));
      }
      return res;
    },

    async 'list-contacts'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const res = await bridge.getContacts(100, '');
      setOutput(res);
      return res;
    },

    async 'play-tutorial'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const source = (el && el.getAttribute('data-media-source')) || 'QwairahSoft_turorail.mp4';
      const res = await bridge.playTutorialMedia({
        source,
        mediaType: 'video',
        title: 'الفيديو التعليمي لقويرة سوفت'
      });
      setOutput(res);
      return res;
    },

    async 'play-audio'(el) {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const source = (el && el.getAttribute('data-media-source')) || 'QwairahSoft_turorail.mp4';
      const res = await bridge.playTutorialMedia({
        source,
        mediaType: 'audio',
        title: 'تشغيل الصوت التعليمي'
      });
      setOutput(res);
      return res;
    },

    async 'stop-media'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح');
      const res = await bridge.stopTutorialMedia();
      setOutput(res);
      return res;
    },

    async 'copy-text'() {
      const bridge = getBridge();
      const { text } = readSharePayload(null);
      if (bridge) {
        const res = await bridge.copyToClipboard(text, 'QwairahSoft');
        setOutput(res);
        await notifyUser('تم نسخ النص إلى الحافظة');
        return res;
      }
      return notifyUser('جسر الأندرويد غير متاح');
    },

    async 'paste-text'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح');
      const res = await bridge.readFromClipboard();
      const input = document.getElementById('qwairah-share-text');
      if (input && res && res.text) input.value = res.text;
      setOutput(res);
      return res;
    },

    async 'vibrate-test'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح');
      const res = await bridge.vibrate(80);
      setOutput(res);
      return res;
    },

    async 'device-info'() {
      const bridge = getBridge();
      if (!bridge) return notifyUser('جسر الأندرويد غير متاح');
      const info = await bridge.getDeviceInfo();
      const net = await bridge.isOnline();
      const merged = { device: info, network: net };
      setOutput(merged);
      return merged;
    }
  };

  function bindUiButtons() {
    applyEmeraldGoldSideTheme();
    document.addEventListener('click', async (event) => {
      const btn = event.target.closest('[data-qw-action]');
      if (!btn) return;
      const act = btn.getAttribute('data-qw-action');
      if (actions[act]) {
        try {
          await actions[act](btn);
        } catch (err) {
          setOutput({ ok: false, error: err && err.message ? err.message : String(err) });
        }
      }
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', bindUiButtons);
  } else {
    bindUiButtons();
  }

  global.QwairahUIActions = Object.assign({}, actions, {
    handleBackupCreate: actions['backup-create'],
    handleBackupRestore: actions['backup-restore'],
    handleMessengerShare: (el, target) => actions[target === 'telegram' ? 'share-telegram' : target === 'whatsapp_business' ? 'share-wa-business' : 'share-whatsapp'](el),
    handlePickContact: actions['pick-contact'],
    handlePlayTutorial: actions['play-tutorial']
  });
})(window);

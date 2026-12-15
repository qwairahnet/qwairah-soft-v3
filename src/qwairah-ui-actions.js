(function (global) {
  function getBridge() {
    return global.QwairahBridge || null;
  }

  async function notifyUser(message, type = 'info') {
    const bridge = getBridge();
    if (bridge && typeof bridge.showToast === 'function') {
      try {
        await bridge.showToast(message, 'short');
      } catch (_) {}
    }

    if (typeof global.showToast === 'function') {
      global.showToast(message, type);
      return;
    }

    let box = document.getElementById('qwairah-ui-toast');
    if (!box) {
      box = document.createElement('div');
      box.id = 'qwairah-ui-toast';
      box.style.cssText = [
        'position:fixed',
        'bottom:18px',
        'left:50%',
        'transform:translateX(-50%)',
        'z-index:99999',
        'background:linear-gradient(135deg,#05140e,#0c2b1f)',
        'color:#ffd700',
        'border:1px solid #d4af37',
        'border-radius:10px',
        'padding:10px 18px',
        'font-family:"Tajawal",sans-serif',
        'font-size:14px',
        'box-shadow:0 6px 20px rgba(0,0,0,.45)',
        'max-width:92vw',
        'text-align:center'
      ].join(';');
      document.body.appendChild(box);
    }
    box.textContent = message;
    box.style.display = 'block';
    clearTimeout(box._timer);
    box._timer = setTimeout(() => {
      box.style.display = 'none';
    }, 2800);
  }

  /**
   * جمع بيانات التطبيق للنسخ الاحتياطي (يمكن تخصيصها أو تمرير دالة getBackupPayload)
   */
  function collectBackupData() {
    if (typeof global.getQwairahBackupPayload === 'function') {
      return global.getQwairahBackupPayload();
    }
    const dump = {
      app: 'Qwairah Soft',
      exportedAt: new Date().toISOString(),
      localStorage: {}
    };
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
        Object.keys(parsed.localStorage).forEach((k) => {
          localStorage.setItem(k, parsed.localStorage[k]);
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /**
   * قراءة النص والصورة المراد مشاركتهما من حقول الصفحة أو سمات الزر
   */
  function readSharePayload(el) {
    const textSelector = el.getAttribute('data-text-from');
    const imageSelector = el.getAttribute('data-image-from');
    const phoneSelector = el.getAttribute('data-phone-from');

    let text = el.getAttribute('data-share-text') || '';
    let imagePath = el.getAttribute('data-image-path') || 'QWAIRAH_SOFT.png';
    let imageBase64 = el.getAttribute('data-image-base64') || '';
    let phone = el.getAttribute('data-phone') || '';

    if (textSelector) {
      const targetTextEl = document.querySelector(textSelector);
      if (targetTextEl) text = targetTextEl.value || targetTextEl.textContent || text;
    }
    if (phoneSelector) {
      const targetPhoneEl = document.querySelector(phoneSelector);
      if (targetPhoneEl) phone = targetPhoneEl.value || targetPhoneEl.textContent || phone;
    }
    if (imageSelector) {
      const imgEl = document.querySelector(imageSelector);
      if (imgEl && imgEl.src) {
        if (imgEl.src.startsWith('data:image')) {
          imageBase64 = imgEl.src;
        } else {
          imagePath = imgEl.getAttribute('src') || imagePath;
        }
      }
    }

    if (!text && typeof global.getQwairahShareText === 'function') {
      text = global.getQwairahShareText(el) || '';
    }
    if (!text) {
      text = 'رسالة من تطبيق قويرة سوفت (Qwairah Soft)';
    }

    return { text, imagePath, imageBase64, phone };
  }

  // ==================== معالجات الإجراءات ====================

  async function handleBackupCreate(el) {
    const bridge = getBridge();
    if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح الحالي');
    const fileName = (el && el.getAttribute('data-file-name')) || `qwairah_backup_${Date.now()}.json`;
    const payload = collectBackupData();
    const res = await bridge.createBackup(payload, fileName);
    if (res && res.ok) {
      await notifyUser(`تم حفظ النسخة الاحتياطية: ${res.fileName}`);
    } else {
      await notifyUser('تعذر إنشاء النسخة الاحتياطية');
    }
    return res;
  }

  async function handleBackupRestore(el) {
    const bridge = getBridge();
    if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح الحالي');
    const fileName = (el && el.getAttribute('data-file-name')) || '';
    const res = await bridge.restoreBackup(fileName);
    if (res && res.ok && res.content) {
      applyRestoredData(res.content);
      await notifyUser(`تمت استعادة النسخة: ${res.fileName}`);
    } else {
      await notifyUser('لم يتم العثور على نسخة احتياطية للاستعادة');
    }
    return res;
  }

  async function handleMessengerShare(el, target) {
    const bridge = getBridge();
    if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح الحالي');
    const { text, imagePath, imageBase64, phone } = readSharePayload(el || document.body);
    const res = await bridge.shareToMessenger({
      target,
      phone,
      text,
      imagePath,
      imageBase64,
      fileName: 'qwairah_share.png'
    });
    return res;
  }

  async function handlePickContact(el) {
    const bridge = getBridge();
    if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح الحالي');
    const res = await bridge.pickContact();
    if (res && res.ok) {
      const phoneInputSel = (el && el.getAttribute('data-phone-target')) || '#customer-phone, [data-field="phone"]';
      const nameInputSel = (el && el.getAttribute('data-name-target')) || '#customer-name, [data-field="name"]';
      const phoneInput = document.querySelector(phoneInputSel);
      const nameInput = document.querySelector(nameInputSel);
      if (phoneInput && res.phone) phoneInput.value = res.phone;
      if (nameInput && res.name) nameInput.value = res.name;

      document.dispatchEvent(new CustomEvent('qwairah:contact-picked', { detail: res }));
      await notifyUser(`تم اختيار: ${res.name} (${res.phone})`);
    }
    return res;
  }

  async function handlePlayTutorial(el) {
    const bridge = getBridge();
    if (!bridge) return notifyUser('جسر الأندرويد غير متاح في المتصفح الحالي');
    const source = (el && el.getAttribute('data-media-source')) || 'QwairahSoft_turorail.mp4';
    const mediaType = (el && el.getAttribute('data-media-type')) || 'video';
    const title = (el && el.getAttribute('data-media-title')) || 'الفيديو التعليمي لقويرة سوفت';
    return await bridge.playTutorialMedia({ source, mediaType, title });
  }

  // ==================== ربط الأزرار تلقائياً ====================

  function bindUiButtons() {
    document.addEventListener('click', async (event) => {
      const btn = event.target.closest(
        [
          '[data-qw-action]',
          '#btn-backup-create, #btnBackupCreate, .btn-backup-create',
          '#btn-backup-restore, #btnBackupRestore, .btn-backup-restore',
          '#btn-share-whatsapp, #btnShareWhatsApp, .btn-share-whatsapp',
          '#btn-share-wa-business, #btnShareWaBusiness, .btn-share-wa-business',
          '#btn-share-telegram, #btnShareTelegram, .btn-share-telegram',
          '#btn-pick-contact, #btnPickContact, .btn-pick-contact',
          '#btn-play-tutorial, #btnPlayTutorial, .btn-play-tutorial'
        ].join(',')
      );
      if (!btn) return;

      const action = btn.getAttribute('data-qw-action') || '';
      if (action === 'backup-create' || btn.matches('#btn-backup-create, #btnBackupCreate, .btn-backup-create')) {
        await handleBackupCreate(btn);
      } else if (action === 'backup-restore' || btn.matches('#btn-backup-restore, #btnBackupRestore, .btn-backup-restore')) {
        await handleBackupRestore(btn);
      } else if (action === 'share-whatsapp' || btn.matches('#btn-share-whatsapp, #btnShareWhatsApp, .btn-share-whatsapp')) {
        await handleMessengerShare(btn, 'whatsapp');
      } else if (action === 'share-wa-business' || btn.matches('#btn-share-wa-business, #btnShareWaBusiness, .btn-share-wa-business')) {
        await handleMessengerShare(btn, 'whatsapp_business');
      } else if (action === 'share-telegram' || btn.matches('#btn-share-telegram, #btnShareTelegram, .btn-share-telegram')) {
        await handleMessengerShare(btn, 'telegram');
      } else if (action === 'pick-contact' || btn.matches('#btn-pick-contact, #btnPickContact, .btn-pick-contact')) {
        await handlePickContact(btn);
      } else if (action === 'play-tutorial' || btn.matches('#btn-play-tutorial, #btnPlayTutorial, .btn-play-tutorial')) {
        await handlePlayTutorial(btn);
      }
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', bindUiButtons);
  } else {
    bindUiButtons();
  }

  global.QwairahUIActions = {
    handleBackupCreate,
    handleBackupRestore,
    handleMessengerShare,
    handlePickContact,
    handlePlayTutorial
  };
})(window);

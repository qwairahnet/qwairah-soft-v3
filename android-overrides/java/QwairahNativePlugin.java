package com.qwairah.soft;

import android.app.Activity;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.provider.ContactsContract;
import android.provider.Settings;
import android.speech.RecognizerIntent;

import androidx.activity.result.ActivityResult;

import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.ActivityCallback;
import com.getcapacitor.annotation.CapacitorPlugin;

import java.util.ArrayList;
import android.Manifest;
import android.content.pm.PackageManager;
import android.telephony.SmsManager;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

/** مكوّن أصلي: جهات الاتصال، التعرف على الصوت، معرّف الجهاز. */
@CapacitorPlugin(name = "QwairahNative")
public class QwairahNativePlugin extends Plugin {

    @PluginMethod
    public void deviceId(PluginCall call) {
        String id = Settings.Secure.getString(getContext().getContentResolver(), Settings.Secure.ANDROID_ID);
        JSObject r = new JSObject();
        r.put("id", id == null ? "" : id);
        call.resolve(r);
    }

    @PluginMethod
    public void pickContact(PluginCall call) {
        Intent i = new Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI);
        startActivityForResult(call, i, "pickContactResult");
    }

    @ActivityCallback
    private void pickContactResult(PluginCall call, ActivityResult result) {
        if (call == null) return;
        if (result.getResultCode() != Activity.RESULT_OK || result.getData() == null) {
            call.reject("cancelled");
            return;
        }
        Uri uri = result.getData().getData();
        try (Cursor c = getContext().getContentResolver().query(uri,
                new String[]{ContactsContract.CommonDataKinds.Phone.NUMBER,
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME},
                null, null, null)) {
            if (c != null && c.moveToFirst()) {
                JSObject r = new JSObject();
                r.put("phone", c.getString(0));
                r.put("name", c.getString(1));
                call.resolve(r);
                return;
            }
        } catch (Exception e) {
            call.reject("contact_error: " + e.getMessage());
            return;
        }
        call.reject("no_contact");
    }

    @PluginMethod
    public void recognizeSpeech(PluginCall call) {
        Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        i.putExtra(RecognizerIntent.EXTRA_LANGUAGE, call.getString("lang", "ar-YE"));
        i.putExtra(RecognizerIntent.EXTRA_PROMPT, call.getString("prompt", "تحدث الآن"));
        i.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1);
        try {
            startActivityForResult(call, i, "speechResult");
        } catch (Exception e) {
            call.reject("speech_unavailable");
        }
    }

    @ActivityCallback
    private void speechResult(PluginCall call, ActivityResult result) {
        if (call == null) return;
        if (result.getResultCode() == Activity.RESULT_OK && result.getData() != null) {
            ArrayList<String> list = result.getData().getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
            if (list != null && !list.isEmpty()) {
                JSObject r = new JSObject();
                r.put("text", list.get(0));
                call.resolve(r);
                return;
            }
        }
        call.reject("cancelled");
    }

    /** إرسال رسالة نصية مباشرة بدون فتح تطبيق الرسائل (يتطلب إذن SEND_SMS). */
    @PluginMethod
    public void sendSms(PluginCall call) {
        String phone = call.getString("phone", "");
        String text = call.getString("text", "");
        if (phone.isEmpty() || text.isEmpty()) { call.reject("bad args"); return; }
        if (ContextCompat.checkSelfPermission(getContext(), Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(getActivity(), new String[]{Manifest.permission.SEND_SMS}, 7731);
            call.reject("permission requested");
            return;
        }
        try {
            SmsManager sm = SmsManager.getDefault();
            ArrayList<String> parts = sm.divideMessage(text);
            sm.sendMultipartTextMessage(phone, null, parts, null, null);
            JSObject r = new JSObject(); r.put("ok", true); call.resolve(r);
        } catch (Exception e) { call.reject(String.valueOf(e.getMessage())); }
    }

    /** يفتح محادثة واتساب مع الرقم مباشرة (بدون قائمة اختيار) ومعها الصورة والنص. */
    @PluginMethod
    public void sendWhatsApp(PluginCall call) {
        String phone = call.getString("phone", "").replaceAll("\\D", "");
        String text = call.getString("text", "");
        String b64 = call.getString("base64", "");
        String mime = call.getString("mime", "image/png");
        String name = call.getString("name", "qwairah.png").replaceAll("[^A-Za-z0-9._-]", "_");
        if (phone.isEmpty()) { call.reject("bad phone"); return; }
        try {
            Intent it = new Intent(Intent.ACTION_SEND);
            it.putExtra(Intent.EXTRA_TEXT, text);
            it.putExtra("jid", phone + "@s.whatsapp.net");
            if (!b64.isEmpty()) {
                byte[] data = android.util.Base64.decode(b64, android.util.Base64.DEFAULT);
                java.io.File dir = new java.io.File(getContext().getCacheDir(), "wa");
                dir.mkdirs();
                java.io.File f = new java.io.File(dir, name);
                java.io.FileOutputStream os = new java.io.FileOutputStream(f);
                os.write(data); os.close();
                Uri u = androidx.core.content.FileProvider.getUriForFile(getContext(), getContext().getPackageName() + ".fileprovider", f);
                it.setType(mime);
                it.putExtra(Intent.EXTRA_STREAM, u);
                it.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            } else { it.setType("text/plain"); }
            String first = call.getString("pkg", "com.whatsapp");
            String[] pk = first.equals("com.whatsapp.w4b") ? new String[]{"com.whatsapp.w4b", "com.whatsapp"} : new String[]{"com.whatsapp", "com.whatsapp.w4b"};
            for (String pkg : pk) {
                try {
                    it.setPackage(pkg);
                    it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                    getContext().startActivity(it);
                    JSObject r = new JSObject(); r.put("ok", true); call.resolve(r);
                    return;
                } catch (Exception ignore) { }
            }
            call.reject("whatsapp not found");
        } catch (Exception e) { call.reject(String.valueOf(e.getMessage())); }
    }
}

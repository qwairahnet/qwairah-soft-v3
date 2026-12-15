# -*- coding: utf-8 -*-
"""
QWAIRAH SOFT - قـويــره سوفت
برنامج الحسابات المالية المتكامل
Financial Accounting System for Android

يعمل هذا الملف على تشغيل التطبيق كـ WebView على الأندرويد
"""

from kivy.app import App
from kivy.uix.boxlayout import BoxLayout
from kivy.uix.label import Label
from kivy.core.window import Window
from kivy.utils import platform
from kivy.clock import Clock

# Set window background to dark green
Window.clearcolor = (0.027, 0.055, 0.027, 1)

APP_VERSION = "1.0.0"
APP_NAME = "قـويــره سوفت"

if platform == 'android':
    from android.runnable import run_on_ui_thread
    from jnius import autoclass

    WebView = autoclass('android.webkit.WebView')
    WebViewClient = autoclass('android.webkit.WebViewClient')
    WebSettings = autoclass('android.webkit.WebSettings')
    PythonActivity = autoclass('org.kivy.android.PythonActivity')
    LinearLayout = autoclass('android.widget.LinearLayout')
    LayoutParams = autoclass('android.view.ViewGroup$LayoutParams')


class QwairahApp(App):
    """Main QWAIRAH SOFT Application"""

    def build(self):
        self.title = APP_NAME

        if platform == 'android':
            return self.build_android()
        else:
            return self.build_desktop()

    def build_desktop(self):
        """Build desktop/PC version (shows info)"""
        layout = BoxLayout(orientation='vertical', padding=20, spacing=10)

        layout.add_widget(Label(
            text=u"قـويــره سوفت\nQWAIRAH SOFT",
            font_size='24sp',
            color=(0.83, 0.84, 0.27, 1),
            halign='center',
            bold=True
        ))
        layout.add_widget(Label(
            text=u"برنامج الحسابات المالية المتكامل\nFinancial Accounting System",
            font_size='14sp',
            color=(0.54, 0.6, 0.48, 1),
            halign='center'
        ))
        layout.add_widget(Label(
            text=u"Version " + APP_VERSION,
            font_size='12sp',
            color=(0.4, 0.5, 0.4, 1),
            halign='center'
        ))

        return layout

    @run_on_ui_thread
    def _setup_webview(self, *args):
        """Setup WebView on Android UI thread"""
        activity = PythonActivity.mActivity

        webview = WebView(activity)
        settings = webview.getSettings()
        settings.setJavaScriptEnabled(True)
        settings.setDomStorageEnabled(True)
        settings.setDatabaseEnabled(True)
        settings.setAllowFileAccess(True)
        settings.setAllowContentAccess(True)
        settings.setLoadsImagesAutomatically(True)
        settings.setMixedContentMode(0)  # MIXED_CONTENT_ALWAYS_ALLOW
        settings.setCacheMode(-1)  # LOAD_DEFAULT
        settings.setBuiltInZoomControls(False)
        settings.setSupportZoom(False)
        settings.setDisplayZoomControls(False)
        settings.setUseWideViewPort(True)
        settings.setLoadWithOverviewMode(True)

        client = WebViewClient()
        webview.setWebViewClient(client)

        # Load the app from assets
        webview.loadUrl("file:///android_asset/webapp/index.html")

        layout = LinearLayout(activity)
        layout.setOrientation(LinearLayout.VERTICAL)
        params = LayoutParams(
            LayoutParams.MATCH_PARENT,
            LayoutParams.MATCH_PARENT
        )
        layout.addView(webview, params)
        activity.setContentView(layout)

    def build_android(self):
        """Build Android WebView version"""
        Clock.schedule_once(self._setup_webview, 0)
        # Return minimal kivy widget (webview will override)
        layout = BoxLayout(orientation='vertical')
        layout.add_widget(Label(
            text=u"جاري التحميل...",
            color=(0.83, 0.84, 0.27, 1),
            font_size='18sp',
            halign='center'
        ))
        return layout

    def on_pause(self):
        return True

    def on_resume(self):
        pass


if __name__ == '__main__':
    QwairahApp().run()

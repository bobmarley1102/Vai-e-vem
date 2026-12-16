package com.vaievem.teste.servidor;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.os.Message;
import android.webkit.GeolocationPermissions;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.JavascriptInterface;
import android.webkit.WebViewClient;
import android.os.Build;
import org.json.JSONObject;

/**
 * VAI & VEM Passageiro v1.2 — sem servidor.
 * A página do app vai embutida em assets/ (vai-e-vem-integrado.html) e abre
 * dentro de uma WebView. CORREÇÃO v1.2.9: o nome antigo (vai-vem-, sem o "e")
 * não existia no APK e causava ERR_FILE_NOT_FOUND no celular.
 * GPS/mapa: Leaflet + Photon + OSRM (gratuitos,
 * sem chave). O pedido é encaminhado pelo WhatsApp (wa.me) para o número
 * de atendimento fixo 5511966622687, com a mensagem já escrita.
 * Links wa.me / api.whatsapp.com / tel: abrem o aplicativo certo no celular.
 */
public class MainActivity extends Activity {

    private static final String APP_URL = "file:///android_asset/index.html";
    private static final int REQ_LOCATION = 101;
    private static final int REQ_NOTIFICATIONS = 102;

    private WebView webView;
    private String pendingAuthUrl;
    private boolean pageLoaded;
    private GeolocationPermissions.Callback pendingGeoCallback;
    private String pendingGeoOrigin;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        webView = new WebView(this);
        setContentView(webView);

        WebSettings settings = webView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setJavaScriptCanOpenWindowsAutomatically(true);
        settings.setSupportMultipleWindows(true);
        settings.setGeolocationEnabled(true);
        // A página embutida busca endereços/rotas (Photon/OSRM) na internet.
        settings.setAllowFileAccessFromFileURLs(true);
        settings.setAllowUniversalAccessFromFileURLs(true);
        settings.setAllowFileAccess(false);
        settings.setGeolocationDatabasePath(getFilesDir().getPath());

        webView.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return handleExternalUrl(request.getUrl().toString());
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView view, String url) {
                return handleExternalUrl(url);
            }

            @Override
            public void onPageFinished(WebView view, String url) {
                pageLoaded = true;
                deliverPendingAuthUrl();
            }
        });

        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onCreateWindow(WebView view, boolean isDialog, boolean isUserGesture, Message resultMsg) {
                WebView newWebView = new WebView(MainActivity.this);
                newWebView.setWebViewClient(new WebViewClient() {
                    @Override
                    public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest request) {
                        return handleExternalUrl(request.getUrl().toString());
                    }

                    @Override
                    public boolean shouldOverrideUrlLoading(WebView v, String url) {
                        return handleExternalUrl(url);
                    }
                });
                WebView.WebViewTransport transport = (WebView.WebViewTransport) resultMsg.obj;
                transport.setWebView(newWebView);
                resultMsg.sendToTarget();
                return true;
            }

            // GPS: a página pede localização; só libera se o usuário
            // autorizar a permissão do Android (ou já tiver autorizado).
            @Override
            public void onGeolocationPermissionsShowPrompt(String origin, GeolocationPermissions.Callback callback) {
                if (checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                        || checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
                    callback.invoke(origin, true, false);
                } else {
                    pendingGeoOrigin = origin;
                    pendingGeoCallback = callback;
                    requestPermissions(new String[]{
                            Manifest.permission.ACCESS_FINE_LOCATION,
                            Manifest.permission.ACCESS_COARSE_LOCATION}, REQ_LOCATION);
                }
            }
        });

        // v11: ponte do servico de ofertas (online, segundo plano/tela bloqueada)
        webView.addJavascriptInterface(new PonteAndroid(), "VaiEVemAndroid");
        captureAuthIntent(getIntent());
        webView.loadUrl(APP_URL);
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        captureAuthIntent(intent);
        deliverPendingAuthUrl();
    }

    private void captureAuthIntent(Intent intent) {
        if (intent == null || intent.getData() == null) return;
        String url = intent.getData().toString();
        if (url.startsWith("vai-e-vem://auth-callback")) pendingAuthUrl = url;
    }

    private void deliverPendingAuthUrl() {
        if (!pageLoaded || pendingAuthUrl == null || webView == null) return;
        String url = pendingAuthUrl;
        pendingAuthUrl = null;
        webView.evaluateJavascript(
                "window.stReceberLinkAuth && window.stReceberLinkAuth("
                        + JSONObject.quote(url) + ")", null);
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == REQ_LOCATION && pendingGeoCallback != null) {
            boolean granted = false;
            for (int r : grantResults) {
                if (r == PackageManager.PERMISSION_GRANTED) { granted = true; break; }
            }
            pendingGeoCallback.invoke(pendingGeoOrigin, granted, false);
            pendingGeoCallback = null;
            pendingGeoOrigin = null;
        }
    }

    /** Ponte JS -> Android (v11). Sem Firebase: servico em primeiro plano
     *  busca ofertas enquanto o profissional esta online. */
    public class PonteAndroid {
        @JavascriptInterface
        public void startOffersService(String url, String anon, String token, String refresh) {
            runOnUiThread(() -> {
                Intent i = new Intent(MainActivity.this, OfertasService.class);
                i.putExtra(OfertasService.EXTRA_URL, url);
                i.putExtra(OfertasService.EXTRA_ANON, anon);
                i.putExtra(OfertasService.EXTRA_TOKEN, token);
                i.putExtra(OfertasService.EXTRA_REFRESH, refresh);
                try {
                    if (Build.VERSION.SDK_INT >= 26) startForegroundService(i);
                    else startService(i);
                } catch (Exception ignored) { }
            });
        }

        @JavascriptInterface
        public void stopOffersService() {
            runOnUiThread(() -> {
                try { stopService(new Intent(MainActivity.this, OfertasService.class)); }
                catch (Exception ignored) { }
            });
        }

        @JavascriptInterface
        public void notifyOffer(String titulo, String texto) {
            runOnUiThread(() -> OfertasService.notificarOferta(MainActivity.this, titulo, texto));
        }

        @JavascriptInterface
        public void requestNotificationPermission() {
            runOnUiThread(() -> {
                if (Build.VERSION.SDK_INT >= 33
                        && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                                != PackageManager.PERMISSION_GRANTED) {
                    requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS},
                            REQ_NOTIFICATIONS);
                }
            });
        }

        @JavascriptInterface
        public String status() {
            boolean notif = Build.VERSION.SDK_INT < 33
                    || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                            == PackageManager.PERMISSION_GRANTED;
            boolean loc = checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)
                            == PackageManager.PERMISSION_GRANTED
                    || checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
                            == PackageManager.PERMISSION_GRANTED;
            return "{\"serviceRunning\":" + OfertasService.rodando
                    + ",\"notificationsGranted\":" + notif
                    + ",\"locationGranted\":" + loc + "}";
        }
    }

    private boolean handleExternalUrl(String url) {
        if (url == null) return false;
        if (url.startsWith("https://wa.me") || url.startsWith("http://wa.me")
                || url.startsWith("https://api.whatsapp.com")
                || url.startsWith("https://www.google.com/maps")
                || url.startsWith("https://maps.google.com")
                || url.startsWith("geo:") || url.startsWith("google.navigation:")
                || url.startsWith("tel:") || url.startsWith("mailto:")) {
            try {
                Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
                startActivity(intent);
            } catch (Exception e) {
                return false;
            }
            return true;
        }
        return false;
    }

    @Override
    public void onBackPressed() {
        if (webView != null && webView.canGoBack()) {
            webView.goBack();
        } else {
            super.onBackPressed();
        }
    }
}

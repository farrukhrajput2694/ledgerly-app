package com.ledgerly.app;

import android.app.Activity;
import android.app.DownloadManager;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.os.Environment;
import android.view.KeyEvent;
import android.view.View;
import android.webkit.CookieManager;
import android.webkit.DownloadListener;
import android.webkit.JavascriptInterface;
import android.webkit.URLUtil;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

import org.json.JSONObject;

public class MainActivity extends Activity {

    private static final int FILE_CHOOSER_REQUEST = 1001;

    private WebView web;
    private ValueCallback<Uri[]> filePathCallback;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        web = new WebView(this);
        setContentView(web);

        getWindow().setStatusBarColor(Color.parseColor("#050607"));
        getWindow().setNavigationBarColor(Color.parseColor("#050607"));
        web.setBackgroundColor(Color.parseColor("#050607"));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setHorizontalScrollBarEnabled(false);
        web.setVerticalScrollBarEnabled(false);

        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setDatabaseEnabled(true);
        settings.setAllowFileAccess(true);
        settings.setAllowContentAccess(true);
        settings.setLoadWithOverviewMode(false);
        settings.setUseWideViewPort(false);
        settings.setSupportZoom(false);
        settings.setBuiltInZoomControls(false);
        settings.setDisplayZoomControls(false);
        settings.setCacheMode(WebSettings.LOAD_NO_CACHE);

        web.addJavascriptInterface(new JsBridge(), "HisaabNative");
        web.setWebViewClient(new WebViewClient());
        web.setDownloadListener(new DownloadListener() {
            @Override
            public void onDownloadStart(String url, String userAgent, String contentDisposition, String mimeType, long contentLength) {
                startDownload(url, contentDisposition, mimeType);
            }
        });

        web.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onShowFileChooser(WebView webView, ValueCallback<Uri[]> callback, FileChooserParams fileChooserParams) {
                if (filePathCallback != null) {
                    filePathCallback.onReceiveValue(null);
                }
                filePathCallback = callback;

                Intent intent = null;
                try {
                    intent = fileChooserParams.createIntent();
                } catch (Exception ignored) {
                }
                if (intent == null) {
                    intent = new Intent(Intent.ACTION_GET_CONTENT);
                    intent.addCategory(Intent.CATEGORY_OPENABLE);
                    intent.setType("image/*");
                }
                if (intent.getType() == null) {
                    intent.setType("image/*");
                }
                intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false);

                try {
                    startActivityForResult(Intent.createChooser(intent, "Select photo"), FILE_CHOOSER_REQUEST);
                } catch (ActivityNotFoundException e) {
                    filePathCallback = null;
                    callback.onReceiveValue(null);
                    Toast.makeText(MainActivity.this, "No app found to pick a photo.", Toast.LENGTH_SHORT).show();
                    return false;
                }
                return true;
            }
        });

        web.loadUrl("file:///android_asset/index.html");
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != FILE_CHOOSER_REQUEST) {
            return;
        }
        if (filePathCallback == null) {
            return;
        }

        Uri[] results = null;
        if (resultCode == RESULT_OK && data != null) {
            if (data.getDataString() != null) {
                results = new Uri[] { Uri.parse(data.getDataString()) };
            } else if (data.getClipData() != null && data.getClipData().getItemCount() > 0) {
                results = new Uri[data.getClipData().getItemCount()];
                for (int i = 0; i < data.getClipData().getItemCount(); i++) {
                    results[i] = data.getClipData().getItemAt(i).getUri();
                }
            }
        }

        filePathCallback.onReceiveValue(results);
        filePathCallback = null;
    }

    @Override
    public boolean onKeyDown(int keyCode, KeyEvent event) {
        if (keyCode == KeyEvent.KEYCODE_BACK && web != null && web.canGoBack()) {
            web.goBack();
            return true;
        }
        return super.onKeyDown(keyCode, event);
    }

    private void startDownload(String url, String contentDisposition, String mimeType) {
        try {
            if (url == null || !url.startsWith("http")) throw new IllegalArgumentException("Invalid download URL");
            DownloadManager.Request request = new DownloadManager.Request(Uri.parse(url));
            String fileName = URLUtil.guessFileName(url, contentDisposition, mimeType);
            if (fileName == null || fileName.length() == 0) fileName = "Hisaab-update.apk";
            String cookies = CookieManager.getInstance().getCookie(url);
            String userAgent = web.getSettings().getUserAgentString();
            if (cookies != null) request.addRequestHeader("cookie", cookies);
            if (userAgent != null) request.addRequestHeader("User-Agent", userAgent);
            request.setMimeType(mimeType == null ? "application/vnd.android.package-archive" : mimeType);
            request.setDescription("Downloading Hisaab update");
            request.setTitle(fileName);
            request.allowScanningByMediaScanner();
            request.setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
            request.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, fileName);
            DownloadManager dm = (DownloadManager) getSystemService(Context.DOWNLOAD_SERVICE);
            if (dm != null) {
                dm.enqueue(request);
                Toast.makeText(this, "Downloading update... open it from Downloads when finished.", Toast.LENGTH_LONG).show();
            } else {
                Toast.makeText(this, "Download manager unavailable.", Toast.LENGTH_LONG).show();
            }
        } catch (Exception e) {
            Toast.makeText(this, "Update download failed: " + e.getMessage(), Toast.LENGTH_LONG).show();
        }
    }

    private class JsBridge {
        @JavascriptInterface
        public void setTheme(final String theme) {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    boolean light = "light".equals(theme);
                    int bar = Color.parseColor(light ? "#F3FAF7" : "#050607");
                    getWindow().setStatusBarColor(bar);
                    getWindow().setNavigationBarColor(bar);
                    web.setBackgroundColor(bar);

                    View decor = getWindow().getDecorView();
                    int flags = decor.getSystemUiVisibility();
                    if (android.os.Build.VERSION.SDK_INT >= 23) {
                        if (light) flags |= View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
                        else flags &= ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
                    }
                    if (android.os.Build.VERSION.SDK_INT >= 26) {
                        if (light) flags |= View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
                        else flags &= ~View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
                    }
                    decor.setSystemUiVisibility(flags);
                }
            });
        }

        @JavascriptInterface
        public void fetchText(final String url) {
            new Thread(new Runnable() {
                @Override
                public void run() {
                    String out = "";
                    HttpURLConnection con = null;
                    try {
                        if (url == null || !url.startsWith("http")) throw new IllegalArgumentException("Invalid URL");
                        con = (HttpURLConnection) new URL(url).openConnection();
                        con.setInstanceFollowRedirects(true);
                        con.setConnectTimeout(15000);
                        con.setReadTimeout(20000);
                        con.setRequestProperty("User-Agent", "Hisaab/2.3");
                        int code = con.getResponseCode();
                        if (code >= 200 && code < 300) {
                            InputStream is = con.getInputStream();
                            ByteArrayOutputStream bos = new ByteArrayOutputStream();
                            byte[] buf = new byte[4096];
                            int n;
                            while ((n = is.read(buf)) != -1) bos.write(buf, 0, n);
                            is.close();
                            out = new String(bos.toByteArray(), "UTF-8");
                        } else {
                            out = "{\"__error\":\"HTTP " + code + "\"}";
                        }
                    } catch (Exception e) {
                        out = "{\"__error\":" + JSONObject.quote(String.valueOf(e.getMessage())) + "}";
                    } finally {
                        if (con != null) con.disconnect();
                    }
                    final String result = out;
                    web.post(new Runnable() {
                        @Override
                        public void run() {
                            web.evaluateJavascript("if(window.__hisaabFetchCallback){window.__hisaabFetchCallback(" + JSONObject.quote(result) + ");window.__hisaabFetchCallback=null}", null);
                        }
                    });
                }
            }).start();
        }

        @JavascriptInterface
        public void downloadApk(final String url) {
            runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    startDownload(url, null, "application/vnd.android.package-archive");
                }
            });
        }
    }
}

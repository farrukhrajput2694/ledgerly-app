# Ledgerly Android app

This folder contains a minimal native Android wrapper that runs the web app entirely offline from bundled assets.

## Build

From this folder, in PowerShell:

```powershell
.\build-apk.ps1
```

The result is `..\Ledgerly.apk` (one folder up).

The script expects:
- Temurin JDK 17 (`winget install --id EclipseAdoptium.Temurin.17.JDK`)
- Android SDK with `platforms;android-34` and `build-tools;34.0.0` (`.\install-android-sdk.ps1`)

The APK is signed with the debug key in `debug.jks`. That's fine for sideloading.

## Install on your phone

1. Copy `Ledgerly.apk` to your phone (USB, email, cloud drive, etc.).
2. On the phone, open the file and allow **Install unknown apps** for the app you used.
3. Open **Ledgerly** from the app drawer.

The app needs no internet and stores data locally on the device. Use **Data & settings → Backup JSON** to move data between phones.

## Notes

- `MainActivity.java` is a WebView host; all UI code lives in `..\index.html`.
- `build-apk.ps1` copies the web files into `assets/`, compiles resources with `aapt2`, builds DEX with `d8`, then signs with `apksigner`.
- To update the app, edit `..\index.html` and rerun `.\build-apk.ps1`.

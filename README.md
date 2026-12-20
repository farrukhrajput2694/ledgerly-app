# Ledgerly — phone expense & income tracker

A single-page, installable app (PWA) and Android APK. Fast, offline-capable, and private: all personal data is encrypted on your device with a passphrase. See [SECURITY.md](SECURITY.md).

## Get it on your phone (recommended: free HTTPS hosting)

Installable apps require a secure (HTTPS) address. The easiest route:

1. Go to <https://app.netlify.com/drop> in your PC browser.
2. Drag the entire `ExpenseTracker` folder onto the page.
3. You get a URL like `https://random-name.netlify.app` — open it on your phone.
4. **iPhone:** Safari → Share → **Add to Home Screen**.
   **Android:** Chrome → ⋮ → **Install app** / **Add to Home screen**.

After the first load it works offline. To update the app later, replace the files in the Netlify site.

### Alternative: GitHub Pages
Push the folder to a GitHub repo, then Settings → Pages → Deploy from a branch → `main` / root. Open the `username.github.io/repo` URL on your phone and add to home screen.

## Quick test on the same Wi-Fi (no hosting)

1. Double-click `start-server.bat` on your Windows PC (uses built-in PowerShell; no install needed).
2. It prints a phone address like `http://192.168.1.23:8000`.
3. Open that address in your phone's browser.

This works fine for using the app, but browsers won't offer "Install app" over plain HTTP. Use the HTTPS option above for a real home-screen app.

## Using the app

- **Expense / Income** toggle → tap an amount → tap a category → **Add**.
- Tap **More details** only when you need a different date or a note.
- **+** button (bottom right) jumps back to quick add.
- Tap a transaction to edit it; swipe/tap ✕ to delete with **Undo**.
- Tap a budget amount in "Where it went" to set a monthly limit per category.
- On first launch, create a passphrase. Ledgerly encrypts your data with it and auto-locks after 10 minutes.
- **Data & settings** has currency, encrypted JSON backup/import, plain-text CSV export, clear, and **Lock now**.

## Moving data between phones

Data is per-device. On the old phone: **Data & settings → Backup JSON**. Send the encrypted file to the new phone, then **Import backup** there using the same passphrase.

## Files

| File | Purpose |
|---|---|
| `index.html` | The whole app (HTML + CSS + JS, no dependencies) |
| `manifest.webmanifest` | Installable app metadata |
| `sw.js` | Offline caching |
| `icon.svg`, `icon-180.png`, `icon-192.png`, `icon-512.png` | Home-screen icons |
| `start-server.bat` / `serve.ps1` | Optional local Wi-Fi server (no Python needed) |

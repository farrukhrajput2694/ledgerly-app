# Ledgerly security

Ledgerly is designed so the source code can be public while your personal data stays private and encrypted on your device.

## What is encrypted

- Transactions, notes, loan details, budgets, currency, and settings.
- Photos attached to transactions.
- JSON backups exported from the app.

Encryption is performed before data is written to browser `localStorage` or IndexedDB.

## How it works

- On first launch you create a passphrase.
- A random 16-byte salt is generated and stored with the encrypted payload.
- A 256-bit AES-GCM key is derived from your passphrase with PBKDF2-HMAC-SHA256, 150,000 iterations.
- Each encrypted record uses a fresh random 12-byte IV.
- The passphrase and derived key are held only in memory while the app is unlocked.
- The app auto-locks after 10 minutes of inactivity. You can also tap **Lock now** in Settings.

## What is not encrypted

- The app source code, icons, and update manifest. These contain no personal data.
- CSV exports. CSV is plain text by design; use the encrypted JSON backup for private transfers.
- Data displayed on screen while the app is unlocked.

## Backups

Encrypted JSON backups use the same passphrase as the app. Import them on another device with the same passphrase.

If you forget your passphrase, Ledgerly cannot recover your data. Keep a copy of your passphrase and at least one encrypted backup.

## Public GitHub repository

Only source files, icons, the APK, and the update manifest are published. No user data, passphrases, keys, backups, or databases are included in the repository.

Never commit files named `ledgerly.secure.v1`, backups, or browser profile data.

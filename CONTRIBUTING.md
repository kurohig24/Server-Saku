# Kontribusi

Terima kasih sudah mau membantu ServerSaku.

## Sebelum mulai

1. Fork repository dan buat branch dari `main`, misalnya `fix/sftp-channel`.
2. Pastikan Flutter 3.50+ terpasang: `flutter --version`.
3. Jalankan `flutter pub get` di folder `app`.

## Alur kerja

```bash
cd app
flutter analyze        # wajib: 0 error, 0 warning
flutter test
flutter build apk --debug
```

## Aturan penting

- **Jangan pernah commit** kredensial VPS, `android/key.properties`, `*.jks`, token API, atau file `.env`.
- Tambahkan string baru ke `lib/core/l10n.dart` dalam bahasa Indonesia **dan** Inggris.
- Ikuti gaya UI yang ada sejak v1.5.0: kartu lembut (radius besar, shadow halus, gradien), palet warna dan preset tema dari `lib/core/theme.dart` (`Palette` / `AppThemes`).
- Untuk perubahan UI, sertakan screenshot sebelum/sesudah di PR.
- Perubahan pada koneksi SSH/SFTP harus diuji dengan server nyata dan disertakan alasan teknisnya.

## Commit & PR

Gunakan pesan commit yang jelas (`fix: ...`, `feat: ...`, `docs: ...`). Jelaskan di PR:
masalah, solusi, cara menguji, dan screenshot bila relevan.

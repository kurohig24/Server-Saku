# Panduan rilis

## Versi

Versi dibaca dari `app/pubspec.yaml` (`version: 1.17.0+38`). Naikkan `versionCode` setiap kali upload ke Play Console.

## Build release

```bash
cd app
flutter pub get
flutter analyze
flutter build apk --release
flutter build appbundle --release
```

Output:
- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

## Signing

Buat keystore sekali saja dan **simpan di tempat aman**:

```bash
keytool -genkeypair -v -keystore app/android/app/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
cp app/android/key.properties.example app/android/key.properties
# lalu isi storeFile, storePassword, keyAlias, keyPassword
```

File `key.properties` dan `*.jks` berada di `.gitignore` dan tidak boleh masuk repository publik.
Jika kunci hilang, aplikasi tidak bisa diperbarui di Play Console.

## Play Console

1. Buat aplikasi dengan package `id.apps.serversaku`.
2. Upload AAB ke jalur Internal testing.
3. Isi store listing dari `app/play_store/store-listing.md`.
4. Gunakan `app/play_store/assets/icon-512.png` dan `feature-graphic-1024x500.png`.
5. Host-kan `docs/PRIVACY.md` ke URL publik dan masukkan di Console.
6. Isi kuesioner Data safety — lihat `app/play_store/data-safety.md`.
7. Ganti screenshot uji di `app/play_store/assets/screenshots/` dengan screenshot marketing bersih.
8. Lakukan uji internal, lalu promosikan ke produksi.

## GitHub Release

Buat tag `v1.2.0` dan lampirkan APK/AAB serta video promo dari `docs/promo/` sebagai asset release.
Halaman README menautkan ke halaman Releases.

## Cek sebelum rilis

- `flutter analyze` → 0 error, 0 warning.
- Login SSH, dashboard, file manager, AI, dan widget diuji di perangkat nyata.
- Tidak ada kredensial/token/keystore di repository.
- `apksigner verify --print-certs app-release.apk` menunjukkan sertifikat upload yang benar.

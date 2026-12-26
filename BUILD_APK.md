# Membuat APK rilis

## Lewat GitHub Actions

Workflow `Android` menjalankan analisis dan tes, lalu membuat APK per arsitektur dan AAB.
Rilis hanya ditandatangani jika repo punya dua secret:

- `SIGNING_KEY_BASE64`: file kunci `.p12` dalam base64
- `SIGNING_KEY_PASSWORD`: kata sandinya

Tanpa secret itu, hasilnya hanya APK debug.

## Di komputer sendiri

Buat `android/key.properties` (sudah diabaikan git):

```properties
storeFile=C:/lokasi/quranizer-release.p12
storePassword=...
keyPassword=...
keyAlias=quranizer
```

Lalu:

```bash
flutter build apk --release --split-per-abi
flutter build appbundle --release
```

Simpan kunci di tempat aman. Jika kunci hilang atau diganti, HP akan menolak
pembaruan dan pengguna harus menghapus aplikasinya lebih dulu.

## Menaikkan versi

Ubah `version` di `pubspec.yaml` dan nilai di `lib/app_info.dart`. Tes akan gagal jika keduanya berbeda.

## Uji di emulator

Workflow **Uji emulator** memasang APK rilis di emulator Android 14 dan
menjalankan `tool/emulator/uji.py`: pemutaran, layar mati, notifikasi, penanda
ayat, tanpa internet, sleep timer, dan rekaman suara alam. Isi `apk_run` dengan
nomor run workflow Android yang APK-nya mau diuji. Tangkapan layar dan log ada
di artifact.

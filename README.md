# Quranizer

Pemutar murattal Al-Quran untuk Android, dibuat dengan Flutter.

## Fitur

- 114 surah dari 170+ qari MP3Quran, lengkap dengan keterangan riwayatnya
- Teks Arab dan terjemahan Indonesia yang bisa dibaca tanpa internet
- Penanda ayat mengikuti bacaan (qari riwayat Hafs yang datanya tersedia)
- Suara alam sebagai latar: hujan, ombak, angin, burung, malam, perapian,
  sungai, air terjun, tenda, katak, derau
- Ganti qari kapan saja, bacaan lanjut dari ayat yang sama bila data waktunya ada
- Ulangi, acak, sleep timer, favorit, dan melanjutkan bacaan terakhir
- Tetap berputar di latar belakang dengan kontrol di notifikasi

Audio diputar secara online dan membutuhkan koneksi internet.

## Menjalankan

```bash
flutter pub get
flutter run
```

Pengujian: `flutter analyze` dan `flutter test`.
Cara membuat APK rilis ada di [BUILD_APK.md](BUILD_APK.md).

## Struktur

| Folder | Isi |
|---|---|
| `lib/services` | Pemutar audio, mixer suara alam, data Quran |
| `lib/screens`, `lib/widgets` | Tampilan |
| `assets/data` | Teks Quran, daftar surah dan qari (dibuat oleh `tool/build_data.mjs`) |
| `packages/just_audio_background` | Fork plugin notifikasi: tanpa tombol stop, next/previous selalu tersedia |

## Sumber data

- Teks Al-Quran: [Tanzil Project](https://tanzil.net), melalui [AlQuran.cloud](https://alquran.cloud)
- Terjemahan: Kementerian Agama RI, melalui AlQuran.cloud
- Nama dan arti surah: [equran.id](https://equran.id)
- Audio dan waktu ayat: [MP3Quran](https://mp3quran.net)
- Suara sungai, air terjun, tenda, dan katak: [BigSoundBank](https://bigsoundbank.com) oleh Joseph Sardin (CC0)
- Video latar, kecuali perapian: [Mixkit](https://mixkit.co), [Stock Video Free License](https://mixkit.co/license/). Klip ini tidak ikut lisensi kode repo ini
- Font: [Amiri Quran](https://github.com/aliftype/amiri), SIL OFL 1.1

## Lisensi

Kode: [MIT](LICENSE). Teks Al-Quran, terjemahan, rekaman, video, dan suara alam
tetap mengikuti ketentuan pemiliknya masing-masing.

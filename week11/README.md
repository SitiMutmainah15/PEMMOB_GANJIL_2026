# Minggu 11 - Performance Optimization

## Identitas

- Nama: Siti Mutmainah
- No. Absen: 22
- Mata Kuliah: Pemrograman Mobile

## Deskripsi

Project ini merupakan pengembangan aplikasi
Pengumuman Kampus dengan menerapkan beberapa
teknik optimasi performa Flutter.

## Implementasi

- Const Constructor
- Widget Extraction
- RepaintBoundary
- Riverpod select
- Lazy Loading
- Pagination
- Repository Cache
- Stale-While-Revalidate
- Logging Interceptor
- Retry Interceptor

## Menjalankan Aplikasi

```bash
flutter pub get
flutter run -d chrome --profile
```

## Hasil Pengujian

### Flutter Analyze

```text
No issues found! (ran in 5.3s)
```

### Flutter Test

```text
+10: All tests passed!
```

## Dokumentasi

- [Performance Report](docs/performance-report.md)
- [Laporan PDF](docs/22_SitiMutmainah_Minggu11_Mobile.pdf)
- [Screenshot Pengujian](screenshots/)

## Kesimpulan

Hasil profiling menunjukkan indikasi penurunan
waktu pemrosesan setelah optimasi. Aplikasi juga
dapat menampilkan cache profil dan menggunakan
notifikasi lokal dalam kondisi offline.
<p align="center">
  <img src="docs/images/brand-lockup.png" alt="Football Club" width="440">
</p>

<p align="center">
  <a href="https://github.com/TheHasCraft/Football-Club-PES2017/releases"><img src="https://img.shields.io/github/downloads/TheHasCraft/Football-Club-PES2017/total?style=flat-square&amp;label=downloads&amp;color=11E86A" alt="downloads"></a>
  <a href="https://github.com/TheHasCraft/Football-Club-PES2017/releases/latest"><img src="https://img.shields.io/github/v/release/TheHasCraft/Football-Club-PES2017?display_name=release&amp;label=version&amp;style=flat-square&amp;color=11E86A" alt="version"></a>
  <a href="https://github.com/TheHasCraft/Football-Club-PES2017/stargazers"><img src="https://img.shields.io/github/stars/TheHasCraft/Football-Club-PES2017?label=stars&amp;style=flat-square&amp;color=11E86A" alt="stars"></a>
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-18181B?style=flat-square" alt="Windows 10/11 x64">
  <img src="https://img.shields.io/badge/stack-.NET%208%20%C2%B7%20WPF-18181B?style=flat-square" alt=".NET 8 WPF">
  <img src="https://img.shields.io/badge/mode-Pure--CPK-18181B?style=flat-square" alt="Pure-CPK Mode">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-18181B?style=flat-square" alt="GPL-3.0 License"></a>
</p>

<p align="center">
  <a href="README.md">English</a> | <strong>Bahasa Indonesia</strong>
</p>

**Football Club** adalah proyek perombakan total antarmuka (_UI overhaul_) berbasis **Pure-CPK** sekaligus aplikasi desktop Windows native untuk **Pro Evolution Soccer 2017**. Proyek ini memadukan desain siaran TV & menu modern dengan **Football Club Studio** — aplikasi desktop murni C# WPF (`.NET 8`) yang menyediakan pratinjau langsung 1:1 Menu Utama & Scoreboard in-game, **Paket Siaran 1-Klik (_Broadcast Packs_)**, editor _focal-point_ untuk 41 menu tile, Studio Bola 3D dengan rasterizer asli `ball.model` Fox Engine, efek suara menu **PES 2006 Classic / PS5**, pemutar video 16:9 bawaan, serta manajer upload `.cpk` & `DpFileList.bin` setara _DpFileList Generator_.

> **Tidak ada file game asli Konami yang disertakan.** Anda memerlukan instalasi Pro Evolution Soccer 2017 milik sendiri (folder `Data\` hanya dibaca tanpa pernah diubah, dan `PES2017.exe` tidak pernah di-patch).
> Proyek ini merupakan mod komunitas dan aplikasi studio independen karya **TheHasCraft**, tidak berafiliasi dengan maupun disponsori oleh Konami Digital Entertainment.

<p align="center">
  <img src="docs/images/studio-overview.png" alt="Tampilan Ringkasan Football Club Studio" width="820">
</p>

## Daftar Isi

- [Persyaratan Sistem](#persyaratan-sistem)
- [Unduhan Pendukung yang Direkomendasikan](#unduhan-pendukung-yang-direkomendasikan)
- [Unduh & Mulai Cepat](#unduh--mulai-cepat)
- [Galeri Studio](#galeri-studio)
- [Fitur yang Tersedia](#fitur-yang-tersedia)
- [Kompatibilitas T99 Patch & Urutan Load Order](#kompatibilitas-t99-patch--urutan-load-order)
- [Pemecahan Masalah (Troubleshooting)](#pemecahan-masalah-troubleshooting)
- [Melaporkan Bug](#melaporkan-bug)
- [Build dari Source Code](#build-dari-source-code)
- [Menjalankan Unit Test](#menjalankan-unit-test)
- [Membuat Paket Rilis Portable](#membuat-paket-rilis-portable)
- [Struktur Proyek](#struktur-proyek)
- [Berkontribusi](#berkontribusi)
- [Kredit & Lisensi](#kredit--lisensi)

## Persyaratan Sistem

|                    | Studio Portable (Pemakaian Harian)                   | Rebuild Penuh / Encode Video / Developer                       |
| ------------------ | ---------------------------------------------------- | -------------------------------------------------------------- |
| **Sistem Operasi** | Windows 10 (1903+) atau Windows 11, 64-bit           | Windows 10/11, 64-bit                                          |
| **Game**           | Pro Evolution Soccer 2017 (`Data\` & `download\`)    | Pro Evolution Soccer 2017 (`Data\` & `download\`)              |
| **.NET Runtime**   | **Tidak diperlukan** (_self-contained portable EXE_) | [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0) |
| **Node.js**        | Hanya perlu untuk rebuild penuh & patch warna        | Node.js v18+ (`node` di `PATH`)                                |
| **FFmpeg**         | Hanya perlu untuk encode video & preview wipe        | FFmpeg (`ffmpeg` di `PATH`)                                    |

**Smart Native Fast-Path:** Mengganti Paket Siaran liga impor, menukar Transisi Replay, mengatur `Hide Version 1.04.01`, memperbarui teks brand, mengemas `FootballClub_UI_Mod.cpk`, dan memperbaiki `DpFileList.bin` berjalan **100% native di C#** dalam waktu ~2–4 detik.

## Unduhan Pendukung yang Direkomendasikan

**Football Club** adalah **mod khusus UI** (menu, scoreboard, font, kartu pemain, transisi replay, dan video) dan dapat berjalan mandiri di PES 2017 vanilla. Proyek ini **tidak menyertakan** database transfer, skuad, wajah, maupun kit klub.

Untuk pengalaman bermain paling lengkap (transfer musim terbaru, liga berlisensi, jersey, dan emblem klub resmi), sangat disarankan memasang patch database pihak ketiga terlebih dahulu sebelum memasang Football Club:

| Komponen                         | Fungsi                                               | Status                        | Sumber Resmi                              |
| -------------------------------- | ---------------------------------------------------- | ----------------------------- | ----------------------------------------- |
| **Pro Evolution Soccer 2017**    | Game utama (`Data\` & `download\`)                   | Wajib                         | Instalasi PES 2017 milik sendiri          |
| **T99 Patch** _(karya Tauvic99)_ | Update skuad, transfer, liga, kit, emblem & database | Opsional _(Direkomendasikan)_ | **[tauvic99.com](https://tauvic99.com/)** |
| **Stadium Pack / Kit Pack**      | Tambahan stadion & jersey musiman                    | Opsional                      | Rilis komunitas PES 2017                  |

> **Catatan Pihak Ketiga:** **T99 Patch** adalah patch pihak ketiga independen karya **Tauvic99** dan **tidak** dibundel di dalam repository ini. Silakan unduh langsung melalui situs resminya di **[https://tauvic99.com/](https://tauvic99.com/)**.

## Unduh & Mulai Cepat

1. _(Opsional, direkomendasikan)_ Pasang **T99 Patch** dari **[tauvic99.com](https://tauvic99.com/)** terlebih dahulu jika menginginkan update skuad, transfer, dan kit terbaru.
2. Unduh `FootballClubStudio-v1.1.0-win-x64.zip` dari halaman [Releases](https://github.com/TheHasCraft/Football-Club-PES2017/releases/latest).
3. Ekstrak seluruh isi ZIP ke folder pilihan Anda (misalnya `D:\Games\FootballClubStudio`). Jangan dijalankan langsung dari dalam ZIP.
4. Buka **`FootballClubStudio.exe`**. Jika Windows menampilkan peringatan _"Windows protected your PC"_, klik **More info** → **Run anyway** (rilis open-source ini belum menggunakan sertifikat _code-signing_ komersial).
5. Di tab **Ringkasan (Overview)**, pastikan lokasi **Folder PES 2017** sudah terdeteksi otomatis (atau klik **Pilih…** untuk mengarahkannya).
6. Kustomisasi palet warna, gambar utama, **Paket Siaran** (_Scoreboard + Live TV + Transisi Replay_), atau video pembuka sesuai selera.
7. Klik **Build Mod** (atau **Rebuild Penuh** untuk pemasangan pertama kali), lalu pastikan di tab **Deploy & Urutan** bahwa `FootballClub_UI_Mod.cpk` berada di posisi paling bawah (klik **Perbaiki Urutan** jika perlu).
8. Jalankan PES 2017 dan pastikan menu **Match Screen Settings → Time & Score = ON**.

## Galeri Studio

### Paket Siaran 1-Klik & 10 Watermark Live TV Otentik

Satu klik memilih **Scoreboard + Transisi Replay 60fps (`.usm`) yang serasi** (termasuk transisi khusus **BRI Super League** + importer transisi `.usm` / `.mp4` kustom). Saat memilih **Football Club Official**, tersedia 10 pilihan watermark siaran TV (`PESN`, `FC`, `beIN SPORTS`, `ESPN`, `Sky Sports`, `TNT SPORTS`, `INDOSIAR`, `DAZN`, `Custom PNG`, `Off`) yang memakai master grafis identik 1:1 antara pratinjau Studio dan tekstur in-game.

<p align="center">
  <img src="docs/images/studio-matchday-fc.png" alt="Paket Siaran Football Club Official dengan 10 Watermark Live TV" width="820">
</p>

### Renderer Pratinjau Scoreboard PES 2017 Asli (1:1)

Setiap papan skor liga impor (Premier League, UEFA Champions League, LaLiga, Serie A, Bundesliga, Ligue 1, BRI Super League, Piala Indonesia, Piala Presiden, maupun `.zip` Sider milik Anda sendiri) didekode langsung di C# dari biner asli `game2dPes.bin` (`TXP2` + `NAMP` + `AFP[5]` + `GE2D`) di atas lapangan stadion 16:9.

<p align="center">
  <img src="docs/images/studio-matchday-epl.png" alt="Pratinjau scoreboard asli Premier League di Football Club Studio" width="820">
</p>

### Pemutar Video 16:9 Native & Pratinjau Potongan Trim

Putar langsung **Video Intro Utama** dan **Opening Splash** di dalam Studio lengkap dengan Play/Pause, _timeline scrubber_, tombol Mute, dan **`Pratinjau Potongan` (_Preview Trim_)** sebelum di-encode ke `.usm`.

<p align="center">
  <img src="docs/images/studio-video-player.png" alt="Pemutar Video 16:9 bawaan di halaman Video dan Audio" width="820">
</p>

## Fitur yang Tersedia

- **Arsitektur Pure-CPK (`FootballClub_UI_Mod.cpk`, 561 file):** Tidak pernah menyentuh `PES2017.exe` maupun folder `Data\` asli.
- **Identitas Brand Penuh:** Rebrand teks menu & title screen menjadi **Football Club** + **© TheHasCraft**, lengkap dengan saklar menyembunyikan teks `Version 1.04.01`.
- **Pratinjau Langsung 1:1 Menu Utama & 9 Profil Palet Warna:** Lihat langsung perubahan palet warna secara _real-time_ pada pratinjau **Menu Utama PES 2017 (`HOME`: `VERSUS`, `myClub`, `TRAINING`)** lengkap dengan switcher cepat `Menu Utama | Title Screen`. Tersedia 9 preset warna terkurasi (_Football Club Green_, _Broadcast Cyan_, _Ultimate Gold_, _Champions Blue_, _Premier Violet_, _LaLiga Coral_, _Derby Crimson_, _Volta Amber_, _Platinum Mono_), warna Hex kustom, Simpan/Hapus preset kustom bernamamu sendiri, serta tombol 1-klik _Selaraskan Warna Menu_.
- **Paket Siaran Terpadu & Watermark TV Otentik:** 10 paket siap pakai (termasuk scoreboard _Piala Indonesia_ & _Piala Presiden_ yang sudah diratakan tepat di titik tengah layar serta transisi 60fps _BRI Super League_ resmi), 6 watermark TV otentik (`Indosiar`, `beIN SPORTS`, `ESPN`, `Sky Sports`, `TNT SPORTS`, `DAZN`) + Custom PNG, importer transisi `.usm`/`.mp4` kustom, dan importer Sider `.zip` aman dengan filter _allowlist_ ketat & deduplikasi SHA256. Detail di [docs/BROADCAST_PACKS.md](docs/BROADCAST_PACKS.md).
- **Studio Bola 3D & Rasterizer Asli `ball.model` Fox Engine:** Kustomisasi `ball018` (Bola Resmi Utama), `ball016` (Bola Pro Modern), dan `ball000` (Bola Klasik 32-Panel) dengan desain bersih Football Club atau unggah tekstur bola 3D / foto menu 2D milik sendiri. Rasterizer mesh 3D **2×-SSAA `ball.model` Fox Engine** otomatis merender thumbnail menu 2D `256×256` DXT3 yang 100% akurat sesuai UV mesh asli PES 2017.
- **41 Menu Tile & Gambar Inti:** Ganti gambar via _drag-and-drop_ + slider posisi fokus (_crop_) horizontal & vertikal real-time.
- **Kartu Pemain _Ultimate Shield_:** Bingkai 3D Gold Shield lengkap dengan pratinjau langsung OVR/Posisi/Nama.
- **Tipografi Modern, Tombol PS5 & SFX Menu PES 2006 / PS5:** Font _Bahnschrift_ tajam, 20 ikon menu Pre-Match/Pause, tombol PlayStation 5 DualSense, serta pemilih 3 profil suara menu (**PES 2006 Classic** retro metalik, **Football Club / PS5**, **PES 2017 Original**) + dukungan override file `.wav`/`.mp3` kustom.
- **Manajer CPK & Load Order ala _DpFileList Generator 1.3_:** Unggah `.cpk` (_drag-and-drop_ / multi-file, mode Salin atau Pindah) dengan proteksi panjang nama 31 karakter, pemilih versi DLC (`No DLC` – `DLC 3.0`), Pilih/Batal Semua, hapus `.cpk` per baris, dan 1-klik **Perbaiki Urutan (Auto-Fix)**.
- **Multi-Bahasa & UI Modern:** Dropdown bahasa (`Bahasa Indonesia` / `English`), titlebar simetris, dan _floating toast_ otomatis menutup.

## Kompatibilitas T99 Patch & Urutan Load Order

**Football Club** 100% kompatibel dengan patch pihak ketiga seperti **[T99 Patch](https://tauvic99.com/)**, stadium pack, kit pack, dan face pack. Pastikan `FootballClub_UI_Mod.cpk` selalu berada di **urutan paling bawah** (prioritas tertinggi) pada `download\DpFileList.bin`, atau cukup klik **Perbaiki Urutan (Auto-Fix)** di tab **Deploy & Urutan**.

Panduan lengkap tersedia di [docs/T99_COMPATIBILITY.md](docs/T99_COMPATIBILITY.md).

## Pemecahan Masalah (Troubleshooting)

| Gejala                                   | Solusi Cepat                                                                                                       |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Scoreboard tidak muncul saat bermain     | Di dalam PES 2017 buka **Match Screen Settings → Time & Score = ON**.                                              |
| Tampilan lama masih muncul setelah build | Buka **Deploy & Urutan → Perbaiki Urutan → Simpan Urutan** (pastikan `FootballClub_UI_Mod.cpk` di baris terbawah). |
| Gagal menimpa file CPK saat build        | Tutup game PES 2017 terlebih dahulu sebelum menekan **Build Mod**.                                                 |
| Peringatan Windows SmartScreen           | Klik **More info → Run anyway** (aplikasi open-source tanpa _code-signing_ komersial).                             |

Panduan pemecahan masalah lengkap: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Melaporkan Bug

Menemukan bug atau ingin mengusulkan fitur baru? Buat tiket melalui halaman [Issues](https://github.com/TheHasCraft/Football-Club-PES2017/issues/new/choose) dan sertakan log dari _Build Console_ atau tangkapan layar.

## Build dari Source Code

```powershell
git clone https://github.com/TheHasCraft/Football-Club-PES2017.git
cd Football-Club-PES2017

# Build aplikasi Studio (Release)
dotnet build .\src\FootballClubStudio.sln -c Release

# Jalankan Studio
.\src\FootballClubStudio.App\bin\Release\net8.0-windows\FootballClubStudio.exe
```

Atau jalankan _full rebuild_ CPK lewat CLI tanpa GUI:

```powershell
powershell -ExecutionPolicy Bypass -File .\pipeline\build_all.ps1 -Deploy
```

## Menjalankan Unit Test

Seluruh unit test xUnit (**8 tes otomatis**) memverifikasi pengemasan CPK, kompresi WESYS, urutan `DpFileList.bin` & validasi upload `.cpk` 31 karakter, patch biner `all.str` & `titlePressStart.bin`, filter Sider ZIP + deduplikasi SHA256, _auto-pairing_ paket siaran & watermark TV, 9 preset tema, rasterizer mesh 3D `ball.model` Fox Engine, dan render scoreboard 1080p TXP2/AFP5:

```powershell
dotnet test .\src\FootballClubStudio.sln -c Release
```

## Membuat Paket Rilis Portable

Membuat paket portable Windows x64 _self-contained_ + arsip ZIP publik ke `dist\` (otomatis mengecualikan file vanilla Konami di `workspace\vanilla_backup\`):

```powershell
powershell -ExecutionPolicy Bypass -File .\pipeline\publish_release.ps1 -Version 1.1.0 -Zip
```

## Struktur Proyek

```text
Football-Club-PES2017/
├── .github/                       # Template Issue & GitHub Actions CI/Release Windows
├── src/                           # Source code C# .NET 8 WPF (App, Core Engine, Tests)
├── pipeline/                      # Script PowerShell & Node.js + publish_release.ps1
├── assets/                        # Artwork sumber, 41 tile, tv_watermarks/, presets/, video, theme_config.json
├── workspace/                     # Area kerja lokal (gitignored: vanilla_backup, staging, output)
├── dist/                          # Hasil rilis portable siap bagikan (gitignored)
├── docs/                          # Arsitektur, Broadcast Packs, Kompatibilitas T99 & screenshot
├── CHANGELOG.md
├── LICENSE
├── README.md                      # Dokumentasi utama (English)
└── README.id.md                   # Dokumentasi Bahasa Indonesia
```

Detail lengkap arsitektur biner dan pipeline tersedia di [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Berkontribusi

Kontribusi komunitas sangat terbuka — mulai dari menambahkan terjemahan bahasa baru di `Loc.cs`, meningkatkan antarmuka WPF, memperbaiki bug, hingga menambah cakupan test.

1. **Fork** repository ini dan buat branch baru dari `main`.
2. Pastikan `dotnet build .\src\FootballClubStudio.sln -c Release` dan `dotnet test` lulus tanpa error.
3. Buka **Pull Request** — GitHub Actions CI akan otomatis memverifikasi build, unit test, dan sintaks seluruh script `pipeline/`.

Baca panduan lengkap kontributor di [CONTRIBUTING.md](CONTRIBUTING.md) serta [Kode Etik Komunitas](CODE_OF_CONDUCT.md).

## Kredit & Lisensi

- Dibuat dan dikelola oleh **TheHasCraft** (`© TheHasCraft`).
- Diuji bersama **[T99 Patch](https://tauvic99.com/)** karya **Tauvic99** (patch database PES 2017 pihak ketiga — didistribusikan terpisah di [tauvic99.com](https://tauvic99.com/)).
- Terima kasih kepada komunitas kreator scoreboard Sider PES 2017 atas paket biner siaran liga yang kompatibel.
- Antarmuka desktop dibangun dengan [.NET 8 WPF](https://github.com/dotnet/wpf), [WPF-UI](https://github.com/lepoco/wpfui), dan [CommunityToolkit.Mvvm](https://github.com/CommunityToolkit/dotnet), mengadopsi estetika [shadcn/ui](https://ui.shadcn.com).
- Dirilis di bawah lisensi [GNU General Public License v3.0](LICENSE).

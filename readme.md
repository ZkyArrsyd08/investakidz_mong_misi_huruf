# 🐵 Mong Misi Huruf

**Game Edukasi Petualangan Mengenal Huruf – INVESTAKIDZ**

Mong Misi Huruf merupakan game edukasi berbasis petualangan 2D yang dikembangkan menggunakan **Godot Engine 4**. Game ini menggabungkan pengalaman bermain platformer dengan tema pembelajaran huruf untuk menghadirkan pengalaman belajar yang lebih interaktif dan menyenangkan bagi anak-anak.

Pemain diajak menjelajahi lingkungan hutan bersama karakter utama, menghadapi berbagai rintangan, dan menjalani petualangan dalam dunia yang penuh warna.

## 🎮 Preview Game

<p align="center">
  <img src="https://investakidzmongmisihuruf.vercel.app/index.png" width="800" alt="Mong Misi Huruf">
</p>

## ✨ Fitur Game

- **Petualangan 2D Platformer** – Menjelajahi lingkungan permainan dengan mekanik platformer.
- **Karakter Utama** – Bermain sebagai karakter monyet dalam petualangan di hutan.
- **Lingkungan Hutan** – Dunia permainan dengan visual hutan berwarna-warni.
- **Rintangan dan Musuh** – Menghadapi tantangan selama perjalanan.
- **Sistem Nyawa** – Memiliki indikator nyawa untuk mendukung tantangan permainan.
- **Item Koleksi** – Mengumpulkan item pisang selama petualangan.
- **Timer Permainan** – Menampilkan waktu permainan.
- **Pause Menu** – Menghentikan permainan sementara.

## 📚 Tujuan Pembelajaran

Mong Misi Huruf dirancang untuk menghadirkan pendekatan belajar melalui permainan. Anak-anak diajak mengenal huruf melalui pengalaman bermain yang interaktif, sehingga kegiatan belajar tidak hanya berfokus pada materi, tetapi juga eksplorasi dan tantangan.

## 🕹️ Gameplay

Pemain mengendalikan karakter utama untuk menjelajahi area permainan.

Selama petualangan, pemain akan:
1. Menggerakkan karakter melewati berbagai platform.
2. Menghindari musuh dan rintangan.
3. Mengumpulkan item yang tersedia.
4. Memperhatikan indikator nyawa dan waktu.
5. Menjalani tantangan dalam lingkungan permainan.

## 🛠️ Teknologi yang Digunakan

| Teknologi | Keterangan |
|---|---|
| Godot Engine 4 | Game Engine |
| GDScript | Bahasa pemrograman |
| 2D Graphics | Tampilan dan lingkungan game |
| HTML5 / Web Export | Platform distribusi web |
| Git & GitHub | Version control dan penyimpanan project |
| Vercel | Hosting versi web |

## 🚀 Cara Menjalankan Project

### Persyaratan
- Godot Engine 4
- Git
- Komputer atau laptop untuk pengembangan

### Instalasi

1. Clone repository:

   ```bash
   git clone https://github.com/ZkyArrsyd08/investakidz_mong_misi_huruf.git
   ```

2. Masuk ke folder project:

   ```bash
   cd investakidz_mong_misi_huruf
   ```

3. Buka Godot Engine 4.
4. Pilih **Import**.
5. Pilih file `project.godot` dari folder project.
6. Tunggu proses import selesai.
7. Jalankan game menggunakan tombol **Run Project (F6/F5 sesuai kebutuhan)**.

### Menjalankan Versi Web

Game juga dapat dimainkan melalui browser:

**[▶ Mainkan Mong Misi Huruf](https://investakidzmongmisihuruf.vercel.app/)**

## 📁 Struktur Project

```text
investakidz_mong_misi_huruf/
│
├── assets/
│   ├── audio/
│   │   ├── amb/            # Suara latar (hutan, goa, laut, angkasa)
│   │   ├── bgm/            # Musik latar (menu & tiap level)
│   │   ├── preview/        # Suara pembuka tiap level
│   │   └── sfx/            # Efek suara
│   ├── levels/
│   │   └── level_1 … level_4/
│   │       └── background, blocks, collectibles, enemies,
│   │           objects, platforms, player, overlay, ui
│   ├── story/              # Gambar prolog, cutscene antar level, epilog
│   └── ui/                 # dialog, hud, level_select, main_menu, pause, result, settings, speech
│
├── scenes/
│   ├── entities/           # Musuh, objek interaktif, NPC
│   ├── levels/             # level_1 … level_4
│   ├── story/              # prolog, cutscene
│   └── ui/                 # main_menu, level_select
│
├── scripts/
│   ├── autoload/           # Singleton (GameState, Fx, AudioSettings, dll.)
│   ├── gameplay/           # Player, musuh, item, blok
│   ├── levels/             # Controller tiap level
│   ├── minigames/          # Susun kata & latihan pengucapan
│   ├── story/              # Prolog & cutscene
│   └── ui/                 # Menu, dialog, popup, hasil level
│
├── tools/audio/            # Skrip pembuat audio (Python)
│
├── project.godot           # Konfigurasi project Godot
├── export_presets.cfg      # Pengaturan export
├── index.html              # Web entry point (hasil export)
├── index.js                # Web runtime (hasil export)
├── index.pck               # Data game (hasil export)
├── index.wasm              # WebAssembly (hasil export)
│
└── README.md
```

## 🌐 Platform

- Windows / Desktop melalui Godot Engine.
- Web Browser melalui hasil export HTML5.
- Android melalui browser web yang mendukung WebAssembly dan WebGL.

*Performa dan kompatibilitas dapat berbeda tergantung perangkat dan browser.*

## 🎨 Tentang INVESTAKIDZ

Mong Misi Huruf merupakan salah satu bagian dari **INVESTAKIDZ**, sebuah proyek pengembangan game edukasi yang menggabungkan unsur pembelajaran dan permainan interaktif untuk anak-anak.

---

<p align="center">
  **INVESTAKIDZ – Learn Through Play!** 🐵
</p>

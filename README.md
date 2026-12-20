# Pemilih & Pelacak Warna Halus (AutoHotkey v2)

Proyek eksperimen Windows berbasis **AutoHotkey v2** yang menggabungkan alat pengambil warna layar (*screen freeze color picker*) dengan pelacak piksel warna *real-time* menggunakan pergerakan kursor terhaluskan (*smoothing*). Proyek ini juga disertai halaman simulasi lokal (`index.html`) untuk pengujian dan pembelajaran.

> **PERINGATAN / DISCLAIMER — JANGAN DISALAHGUNAKAN**
>
> Proyek ini dibuat **murni untuk tujuan edukasi, pembelajaran otomasi AutoHotkey v2, eksperimen pembacaan piksel GDI, dan pengujian pada simulasi lokal (`index.html`)**.
>
> - **Dilarang keras** menggunakan alat ini untuk berbuat curang (*cheating*), merugikan pemain lain, atau melanggar *Terms of Service* (ToS) / EULA pada game kompetitif *online* maupun aplikasi pihak ketiga.
> - Segala risiko, konsekuensi hukum, maupun pemblokiran akun akibat penyalahgunaan di luar tujuan pembelajaran **sepenuhnya menjadi tanggung jawab pengguna**.

---

## Fitur Utama

### 1. Pemilih Warna Layar (*Mode Freeze*)
- Membekukan layar penuh sementara untuk pengambilan sampel piksel presisi.
- Dilengkapi kaca pembesar (**Zoom 12×**) yang mengikuti kursor.
- Menampilkan dan menyalin nilai warna dalam format **HEX**, **RGB**, dan format **AHK (`0x...`)**.
- Menyimpan riwayat **6 warna terakhir** untuk dipilih ulang cepat.
- Tombol bawaan: **`F1`** (`Klik Kanan` atau `Esc` untuk batal).

### 2. Pelacak Warna Halus (*Smooth Tracking*)
- Pemindaian layar cepat di sekitar titik tengah menggunakan **Windows GDI** (`BitBlt` + `CreateDIBSection`).
- Pengelompokan piksel (*blob clustering*) **8-arah** untuk membedakan area target utama dari *noise* kecil.
- Pemulihan mikro lokal (`TryLocalMicroRecover`) saat target kecil/jauh sempat terlewat 1–2 frame.
- **Mekanisme gerak halus:**
  - *Adaptive Exponential Moving Average* (EMA) untuk meredam getaran.
  - Estimasi kecepatan target yang dikompensasi pergeseran kamera agar tidak *overshoot*.
  - Prediksi kecepatan ringan (*velocity lead*) yang dapat diredam lewat slider kehalusan.
  - Akumulator sub-piksel (*fractional carry*) agar gerakan kecil pada target jauh tetap mengalir mulus.
  - Pencegahan dobel-frame (*frame signature*) agar input tidak dikirim dua kali pada frame layar yang sama.
- Overlay kotak area scan & kotak target bersifat **click-through** dan menggunakan `SetWindowDisplayAffinity` agar kotak tidak ikut terbaca oleh pemindai warna.

### 3. Pengaturan Dinamis & Penyimpanan Otomatis
- Hotkey **Freeze** dan **Lacak** bebas diubah (F1–F12, tombol samping/tengah mouse, CapsLock, atau kombinasi keyboard kustom).
- Mode lacak **Hold (Tahan)** atau **Toggle (On/Off)** (default: tahan **`Klik Kanan`**).
- Opsi **Mouse Passthrough (`~*`)** agar klik tetap diteruskan ke aplikasi/canvas saat melacak.
- Seluruh slider dan hotkey otomatis tersimpan ke file `pengaturan_warna.ini` di folder yang sama dengan aplikasi.

---

## Struktur File

```text
.
├── index.html             # Halaman simulasi lokal untuk pengujian warna & target
├── pilih_warna_bola.ahk   # Kode sumber utama (AutoHotkey v2)
└── pengaturan_warna.ini   # File konfigurasi (dibuat otomatis saat dijalankan)
```

*(Jika tersedia, versi siap pakai `pilih_warna_bola.exe` dapat diunduh melalui halaman **Releases**.)*

---

## Cara Menggunakan

### Opsi A — Langsung Pakai (`.exe`)
1. Unduh `pilih_warna_bola.exe` dari menu **Releases** (jika sudah dirilis).
2. Letakkan bersama `index.html` (atau di folder sendiri), lalu jalankan `pilih_warna_bola.exe`.
3. Buka `index.html` di browser untuk pengujian lokal.

### Opsi B — Menjalankan dari Kode Sumber (`.ahk`)
1. Pasang **AutoHotkey v2.0** di Windows.
2. Klik dua kali file `pilih_warna_bola.ahk`.

### Langkah Dasar Pengujian
1. Tekan **`F1`** (Mode Freeze), lalu klik kiri pada warna target di layar.
2. Klik area canvas di `index.html` jika simulasi membutuhkan fokus / *Pointer Lock*.
3. Tahan **`Klik Kanan`** (atau tombol kustom pilihanmu) untuk mulai melacak.

---

## Penjelasan Pengaturan (Slider)

| Pengaturan | Rentang | Default | Fungsi |
| :--- | :---: | :---: | :--- |
| **Toleransi Warna** | 0 – 80 | `22` | Batas kemiripan RGB terhadap warna yang dipilih. |
| **Area Scan (px)** | 200 – 960 | `460` | Lebar kotak pemindaian di sekitar tengah layar. |
| **Kekuatan Kunci** | 20% – 110% | `42%` | Seberapa kuat kursor mengejar titik target. |
| **Kehalusan Aim** | 0% – 90% | `68%` | Tingkat redaman EMA dan batas kehalusan gerak. |
| **Batas Loncat** | 12 – 110 | `22` | Batas maksimal pergeseran mouse per siklus. |
| **Anti-Recoil (px)** | 0 – 15 | `0 px` | Kompensasi tarik bawah opsional saat `Klik Kiri` ditahan. |
| **Offset Y (px)** | -120 – 120 | `0` | Pergeseran vertikal titik acuan tengah layar. |

**Tips setelan awal:** untuk target kecil/jauh yang cepat berubah arah, kisaran aman biasanya `Kekuatan Kunci: 35%–45%`, `Kehalusan Aim: 65%–75%`, dan `Batas Loncat: 18–24`.

---

## Catatan Kompilasi & Antivirus

Jika ingin membangun file `.exe` sendiri:
1. Buka **AutoHotkey Dash → Compile** (*Ahk2Exe*).
2. Pilih `pilih_warna_bola.ahk` sebagai source dan gunakan base file **AutoHotkey v2 (64-bit)**.
3. Biarkan opsi kompresi (UPX/MPRESS) tidak aktif.

> **Catatan keamanan:** Karena file `.exe` hasil kompilasi AutoHotkey tidak memiliki tanda tangan digital (*unsigned*) serta memanggil Windows API layar dan mouse, sebagian antivirus (termasuk Windows Defender) mungkin memunculkan peringatan *false positive*. Pengguna yang ragu disarankan memeriksa dan menjalankan langsung dari file sumber `pilih_warna_bola.ahk`.

---

## Lisensi & Etika Penggunaan

Kode sumber ini dibagikan secara terbuka hanya untuk referensi belajar dan eksperimen pribadi. Sebelum memodifikasi atau mendistribusikan ulang, harap tetap sertakan peringatan penggunaan yang bertanggung jawab.

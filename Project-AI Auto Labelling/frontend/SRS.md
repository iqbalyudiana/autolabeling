Berikut contoh **Software Requirements Specification (SRS)** atau **Kebutuhan Sistem** untuk aplikasi **Pengumpul Dataset Sampah dengan Auto Labeling menggunakan Model YOLO**. Susunannya dimulai dari kebutuhan autentikasi, database, hingga fitur utama.

---

# 3.1 Kebutuhan Sistem (System Requirements)

Aplikasi pengumpul dataset sampah dengan auto labeling dirancang untuk mempermudah proses pengumpulan citra sampah sekaligus menghasilkan anotasi secara otomatis menggunakan model YOLO yang telah dilatih sebelumnya. Aplikasi ini dikembangkan berbasis desktop menggunakan Python dengan penyimpanan data lokal menggunakan SQLite.

## 3.1.1 Kebutuhan Fungsional

### 1. Autentikasi Pengguna

Sistem harus menyediakan fitur autentikasi agar hanya pengguna yang terdaftar yang dapat mengakses aplikasi.

#### a. Login

* Pengguna dapat masuk menggunakan username dan password.
* Sistem melakukan validasi terhadap data pengguna.
* Jika data benar, pengguna diarahkan ke halaman utama.
* Jika data salah, sistem menampilkan pesan kesalahan.

#### b. Register

* Pengguna dapat membuat akun baru.
* Username harus unik.
* Password disimpan dalam bentuk hash.
* Setelah registrasi berhasil, data pengguna disimpan ke database SQLite.

---

### 2. Manajemen Pengguna

Sistem menyediakan pengelolaan akun pengguna.

Fungsinya meliputi:

* Melihat informasi akun.
* Mengubah password.
* Logout dari aplikasi.

---

### 3. Manajemen Dataset

Sistem menyediakan fasilitas untuk mengelola dataset citra.

Fitur yang tersedia:

* Menambahkan gambar dari folder.
* Mengambil gambar menggunakan kamera.
* Menghapus gambar.
* Melihat daftar dataset.
* Melakukan pencarian dataset.

---

### 4. Auto Labeling Menggunakan YOLO

Sistem menggunakan model YOLO yang telah dilatih sebelumnya untuk melakukan deteksi objek secara otomatis.

Fungsinya meliputi:

* Memuat model YOLO.
* Melakukan inferensi terhadap gambar.
* Menghasilkan bounding box.
* Memberikan label kelas sampah secara otomatis.
* Menyimpan hasil anotasi dalam format YOLO (.txt).

---

### 5. Validasi Label

Pengguna dapat melakukan pemeriksaan terhadap hasil auto labeling.

Fitur yang tersedia:

* Mengubah label objek.
* Menghapus bounding box yang salah.
* Menambahkan bounding box baru.
* Menyimpan hasil revisi.

---

### 6. Penyimpanan Dataset

Sistem menyimpan seluruh dataset yang telah dibuat.

Data yang disimpan meliputi:

* Nama gambar.
* Lokasi file.
* Label objek.
* Bounding box.
* Waktu pengambilan.
* Pengguna yang melakukan upload.

---

### 7. Manajemen Model YOLO

Sistem memungkinkan administrator menggunakan model YOLO yang tersedia.

Fitur:

* Memilih file model (.pt).
* Memuat model.
* Mengganti model.
* Menampilkan status model.

---

### 8. Riwayat Dataset

Sistem menyimpan riwayat seluruh aktivitas dataset.

Riwayat meliputi:

* Upload gambar.
* Auto labeling.
* Edit label.
* Hapus dataset.

---

### 9. Export Dataset

Sistem dapat mengekspor dataset.

Format yang didukung:

* YOLO
* ZIP Dataset

---

### 10. Pencarian Dataset

Pengguna dapat mencari dataset berdasarkan:

* Nama gambar
* Tanggal
* Jenis sampah
* Pengguna

---

## 3.1.2 Kebutuhan Non-Fungsional

### a. Perangkat Lunak

| Komponen           | Keterangan         |
| ------------------ | ------------------ |
| Sistem Operasi     | Windows 10/11      |
| Bahasa Pemrograman | Python 3.11        |
| Framework GUI      | PySide6 / PyQt6    |
| Database           | SQLite             |
| AI Framework       | Ultralytics YOLOv8 |
| OpenCV             | Pengolahan citra   |
| Pillow             | Manipulasi gambar  |

---

### b. Perangkat Keras

| Komponen  | Minimal                                 |
| --------- | --------------------------------------- |
| Processor | Intel Core i5 Gen-8 / Ryzen 5           |
| RAM       | 8 GB                                    |
| Storage   | 20 GB kosong                            |
| Kamera    | Webcam HD                               |
| GPU       | Opsional (NVIDIA CUDA lebih disarankan) |

---

### c. Keamanan

* Password disimpan menggunakan hashing.
* Validasi login.
* Session pengguna.
* Hak akses berdasarkan akun.

---

### d. Performa

* Auto labeling maksimal 2 detik per gambar (bergantung spesifikasi perangkat).
* Mendukung dataset ribuan gambar.
* SQLite mampu menangani penyimpanan metadata dataset.

---

# 3.2 Kebutuhan Basis Data (SQLite)

Aplikasi menggunakan SQLite sebagai database lokal.

## Tabel users

| Field      | Tipe         |
| ---------- | ------------ |
| id         | INTEGER (PK) |
| username   | TEXT         |
| email      | TEXT         |
| password   | TEXT         |
| created_at | DATETIME     |

---

## Tabel datasets

| Field       | Tipe         |
| ----------- | ------------ |
| id          | INTEGER (PK) |
| filename    | TEXT         |
| filepath    | TEXT         |
| upload_date | DATETIME     |
| user_id     | INTEGER      |

---

## Tabel annotations

| Field      | Tipe         |
| ---------- | ------------ |
| id         | INTEGER (PK) |
| dataset_id | INTEGER      |
| class_name | TEXT         |
| x_center   | REAL         |
| y_center   | REAL         |
| width      | REAL         |
| height     | REAL         |
| confidence | REAL         |

---

## Tabel models

| Field      | Tipe         |
| ---------- | ------------ |
| id         | INTEGER (PK) |
| model_name | TEXT         |
| model_path | TEXT         |
| created_at | DATETIME     |

---

## Tabel activity_logs

| Field      | Tipe         |
| ---------- | ------------ |
| id         | INTEGER (PK) |
| user_id    | INTEGER      |
| activity   | TEXT         |
| created_at | DATETIME     |

---

# 3.3 Alur Kerja Sistem

1. Pengguna melakukan **Register** dan data akun disimpan pada database SQLite.
2. Pengguna melakukan **Login** menggunakan username dan password.
3. Setelah berhasil login, pengguna masuk ke halaman utama aplikasi.
4. Pengguna memilih gambar dari folder atau mengambil gambar melalui kamera.
5. Sistem memuat model YOLO yang telah tersedia.
6. Model YOLO melakukan deteksi objek sampah pada gambar.
7. Sistem menghasilkan **bounding box** beserta **label kelas** secara otomatis.
8. Pengguna dapat meninjau dan mengedit hasil auto labeling apabila diperlukan.
9. Hasil anotasi disimpan dalam format **YOLO (.txt)** beserta metadata pada database SQLite.
10. Dataset yang telah terkumpul dapat diekspor untuk digunakan pada proses pelatihan model berikutnya.

Struktur kebutuhan ini sudah mencakup kebutuhan utama untuk aplikasi pengumpul dataset berbasis desktop dengan fitur autentikasi, penyimpanan metadata menggunakan SQLite, serta proses **auto labeling** menggunakan model YOLO yang telah tersedia.

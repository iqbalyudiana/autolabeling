# Dokumen Style Guide

## Aplikasi Flutter Bergaya Neo Brutalism (Green Theme)

# 1. Pendahuluan

Dokumen ini menjadi pedoman desain antarmuka (UI) aplikasi Flutter yang mengusung konsep **Neo Brutalism**. Gaya ini menonjolkan bentuk sederhana, warna solid, border tebal, bayangan yang kontras, dan tipografi yang kuat sehingga menghasilkan tampilan modern, unik, dan mudah dikenali.

Tema utama aplikasi menggunakan warna hijau sebagai identitas visual yang memberikan kesan segar, ramah lingkungan, dan modern.

---

# 2. Karakteristik Desain

Konsep Neo Brutalism memiliki karakteristik sebagai berikut:

* Menggunakan warna solid tanpa gradasi.
* Border hitam tebal pada setiap komponen.
* Shadow berbentuk offset tanpa blur.
* Sudut membulat (Rounded Corner) berukuran sedang.
* Tipografi tebal (Bold).
* Ikon sederhana dan mudah dikenali.
* Minim efek transparansi.

---

# 3. Color Palette

## Primary Color

| Nama          | Hex     |
| ------------- | ------- |
| Green Primary | #4CAF50 |

Digunakan untuk:

* AppBar
* Tombol utama
* Floating Action Button
* Icon aktif
* Progress Indicator

---

## Secondary Color

| Nama        | Hex     |
| ----------- | ------- |
| Light Green | #8BC34A |

Digunakan untuk:

* Card
* Badge
* Highlight

---

## Accent Color

| Nama | Hex     |
| ---- | ------- |
| Lime | #CDDC39 |

Digunakan untuk:

* Hover
* Loading
* Switch
* Checkbox

---

## Background

| Nama       | Hex     |
| ---------- | ------- |
| Background | #F5FFF5 |

Memberikan nuansa terang dan bersih.

---

## Surface

| Nama  | Hex     |
| ----- | ------- |
| White | #FFFFFF |

Digunakan pada:

* Card
* Dialog
* Bottom Sheet

---

## Border

| Nama  | Hex     |
| ----- | ------- |
| Black | #000000 |

Semua komponen memiliki border hitam tebal.

---

## Error

| Nama | Hex     |
| ---- | ------- |
| Red  | #F44336 |

---

## Warning

| Nama   | Hex     |
| ------ | ------- |
| Orange | #FF9800 |

---

## Success

| Nama       | Hex     |
| ---------- | ------- |
| Green Dark | #2E7D32 |

---

# 4. Typography

## Font Family

Poppins

Alternatif:

* Inter
* Nunito
* Outfit

---

## Font Size

| Komponen | Size | Weight   |
| -------- | ---- | -------- |
| Display  | 40   | Bold     |
| Headline | 32   | Bold     |
| Title    | 24   | Bold     |
| Subtitle | 18   | SemiBold |
| Body     | 16   | Medium   |
| Caption  | 14   | Regular  |
| Small    | 12   | Regular  |

Seluruh teks menggunakan warna hitam.

---

# 5. Border Radius

| Komponen  | Radius |
| --------- | ------ |
| Button    | 16     |
| Card      | 20     |
| Dialog    | 24     |
| TextField | 16     |
| Image     | 16     |

---

# 6. Border

Semua komponen menggunakan:

* Warna Hitam
* Ketebalan 3 px

Contoh:

Border.all(
color: Colors.black,
width: 3,
)

---

# 7. Shadow

Neo Brutalism menggunakan shadow sederhana.

Offset:

(6,6)

Blur:

0

Warna:

Black 25%

Contoh:

BoxShadow(
color: Colors.black26,
offset: Offset(6,6),
blurRadius: 0,
)

---

# 8. Button Style

## Filled Button

Background

Hijau (#4CAF50)

Text

Putih

Border

3 px Hitam

Radius

16 px

Shadow

Offset 6x6

---

## Outlined Button

Background

Putih

Border

3 px Hitam

Text

Hitam

---

# 9. Card Style

Background

Putih

Border

3 px Hitam

Radius

20 px

Shadow

Offset 6x6

Padding

16 px

---

# 10. TextField

Background

Putih

Border

3 px Hitam

Radius

16 px

Hint

Abu-abu

Text

Hitam

Focused Border

Hijau

---

# 11. Floating Action Button

Background

Hijau

Border

3 px Hitam

Icon

Putih

Shadow

6x6

---

# 12. AppBar

Background

Hijau

Title

Putih Bold

Elevation

0

Border Bottom

3 px Hitam

---

# 13. Bottom Navigation

Background

Putih

Border Top

3 px Hitam

Selected

Hijau

Unselected

Hitam

---

# 14. Icon Style

Ukuran standar:

24 px

Warna:

Hitam

Active:

Hijau

---

# 15. Spacing System

| Nama | Nilai |
| ---- | ----- |
| XS   | 4     |
| S    | 8     |
| M    | 16    |
| L    | 24    |
| XL   | 32    |
| XXL  | 40    |

---

# 16. Animasi

Durasi

200–300 ms

Curve

easeOut

Tidak menggunakan animasi kompleks agar tetap mempertahankan karakter Neo Brutalism.

---

# 17. Komponen UI

Komponen yang mengikuti style guide:

* AppBar
* Button
* Card
* Dialog
* Alert
* Bottom Sheet
* Floating Action Button
* TextField
* Search Bar
* Navigation Bar
* Drawer
* Chip
* Badge
* Snackbar
* Progress Indicator
* Switch
* Checkbox
* Radio Button

Semua komponen menggunakan border hitam tebal, warna solid, dan bayangan offset tanpa blur.

---

# 18. Prinsip Desain

1. Konsisten menggunakan warna hijau sebagai identitas utama aplikasi.
2. Menghindari penggunaan gradien dan efek glassmorphism.
3. Mempertahankan border hitam tebal pada seluruh komponen.
4. Menggunakan tipografi tebal agar mudah dibaca.
5. Menjaga kontras tinggi untuk meningkatkan aksesibilitas.
6. Memastikan seluruh komponen memiliki bentuk sederhana, fungsional, dan mudah dikenali sesuai karakter Neo Brutalism.

# ♻️ Rencana Proyek Deteksi Sampah YOLOv8m (CRISP-DM Framework)

Dokumen ini berisi panduan dan langkah-langkah implementasi proyek pelatihan model **YOLOv8m** untuk klasifikasi sampah, terstruktur berdasarkan standar industri **CRISP-DM** (Cross-Industry Standard Process for Data Mining).

---

```mermaid
graph TD
    A[1. Business Understanding] --> B[2. Data Understanding]
    B --> C[3. Data Preparation]
    C --> D[4. Modeling]
    D --> E[5. Evaluation]
    E --> F[6. Deployment]
    E --> A
```

---

## 🎯 1. Business Understanding (Pemahaman Bisnis)

### A. Latar Belakang & Masalah
Pemilahan sampah secara manual memerlukan waktu lama, tidak higienis, dan rentan terhadap kesalahan manusia. Diperlukan sistem otomatis yang dapat mendeteksi dan mengelompokkan sampah secara real-time ke dalam kategori tertentu agar dapat diproses lebih lanjut oleh mesin pemilah atau digunakan pada tempat sampah pintar (*Smart Trash Bin*).

### B. Tujuan Proyek
Mengembangkan model deteksi objek berbasis **YOLOv8m** yang mampu mengidentifikasi **6 kategori pembuangan sampah** secara akurat:
1.  `BIODEGRADABLE` (Organik/Sampah basah)
2.  `CARDBOARD` (Kardus)
3.  `GLASS` (Kaca)
4.  `METAL` (Logam)
5.  `PAPER` (Kertas)
6.  `PLASTIC` (Plastik)

### C. Kriteria Keberhasilan
*   **Keberhasilan Teknis:** Model mencapai akurasi deteksi keseluruhan (mAP50) minimal **75% - 80%**.
*   **Keberhasilan Operasional:** Inferensi model cukup cepat (< 30ms per frame) agar dapat diintegrasikan dengan kamera real-time.

---

## 📊 2. Data Understanding (Pemahaman Data)

Langkah eksplorasi data yang telah dilakukan sebelumnya:
*   **Eksplorasi Format:** Dataset telah dipastikan berformat YOLO (koordinat bounding box ternormalisasi) dengan ukuran gambar **416x416 RGB**.
*   **Statistik Dataset:** Total gambar adalah **10,464 pasang** gambar-label.
*   **Analisis Temuan Awal:**
    *   Terdapat dominasi besar dari kategori `BIODEGRADABLE` (~61% dari seluruh objek) dengan beberapa gambar memiliki kepadatan tinggi (lebih dari 300 box per gambar).
    *   Ada ketimpangan parah pada split bawaan di mana foldering awal memisahkan kategori sehingga evaluasi tidak valid.

---

## 🛠️ 3. Data Preparation (Persiapan Data)

Langkah persiapan data yang **telah diselesaikan**:
1.  **Re-splitting Seimbang (Stratified Random Split):** Menggabungkan dan membagi ulang dataset secara acak ke dalam proporsi **80% Train (8,371 gambar)**, **10% Valid (1,046 gambar)**, dan **10% Test (1,047 gambar)**. Ini menjamin semua kelas tersebar merata di setiap split.
2.  **Koreksi Path `data.yaml`**: Mengubah konfigurasi path menjadi absolut agar proses training tidak mengalami error *file not found*.

---

## 💻 4. Modeling (Pemodelan)

Model yang digunakan adalah **YOLOv8m (Medium)** dari Ultralytics, yang memiliki keseimbangan optimal antara kecepatan inferensi dan akurasi (mAP).

### A. Persiapan Environment
Pastikan pustaka `ultralytics` sudah terinstal:
```bash
pip install ultralytics
```

### B. Script Training Python (`train.py`)
Gunakan script berikut untuk memulai proses pelatihan. Buatlah file bernama `train.py` di folder proyek Anda:

```python
import os
from ultralytics import YOLO

def main():
    # 1. Load pre-trained model (YOLOv8m)
    # Model akan otomatis terunduh saat pertama kali dijalankan
    model = YOLO("yolov8m.pt")

    # 2. Mulai training model
    # Sesuaikan parameter berdasarkan kemampuan GPU/CPU Anda
    results = model.train(
        data=r"c:\Users\Rahman\Pictures\projectiqbal\dataset\data.yaml", 
        epochs=100,             # Jumlah iterasi pelatihan
        imgsz=416,              # Ukuran gambar input (sesuai dataset)
        batch=16,               # Ukuran batch (kurangi ke 8 atau 4 jika VRAM GPU habis)
        device=0,               # Gunakan device=0 untuk GPU (NVIDIA), atau device="cpu"
        workers=4,              # Jumlah thread loader
        project="garbage_yolo", # Folder utama output
        name="yolov8m_run",     # Subfolder nama run saat ini
        save=True,              # Simpan checkpoint bobot model (.pt)
        plots=True              # Buat plot visualisasi performa training
    )
    
    print("Pelatihan model YOLOv8m selesai!")

if __name__ == "__main__":
    main()
```

---

## 📈 5. Evaluation (Evaluasi)

Setelah proses training selesai, model terbaik akan disimpan di folder `garbage_yolo/yolov8m_run/weights/best.pt`. Kita harus mengevaluasi kinerjanya pada data **Test** yang belum pernah dilihat model sebelumnya.

### Script Evaluasi Model (`evaluate.py`)
Buat file `evaluate.py` untuk mengukur performa model pada data pengujian:

```python
from ultralytics import YOLO

# 1. Load model yang sudah dilatih (weights terbaik)
model = YOLO(r"garbage_yolo/yolov8m_run/weights/best.pt")

# 2. Lakukan evaluasi pada data test yang didefinisikan di data.yaml
metrics = model.val(
    data=r"c:\Users\Rahman\Pictures\projectiqbal\dataset\data.yaml",
    split="test" # Evaluasi khusus pada data test
)

# 3. Cetak metrik utama ke terminal
print("\n--- HASIL EVALUASI MODEL ---")
print(f"Mean Average Precision (mAP50): {metrics.results_dict['metrics/mAP50(B)'] * 100:.2f}%")
print(f"Mean Average Precision (mAP50-95): {metrics.results_dict['metrics/mAP50-95(B)'] * 100:.2f}%")
print(f"Precision: {metrics.results_dict['metrics/precision(B)'] * 100:.2f}%")
print(f"Recall: {metrics.results_dict['metrics/recall(B)'] * 100:.2f}%")
```

Metrik evaluasi penting yang harus dianalisis di folder output (`garbage_yolo/yolov8m_run/`):
*   **Confusion Matrix:** Melihat kelas apa saja yang sering salah diklasifikasikan oleh model (misal, apakah `PAPER` sering tertukar dengan `CARDBOARD`).
*   **F1-Curve / PR-Curve:** Mengamati trade-off antara presisi dan recall.

---

## 🚀 6. Deployment (Penyebaran)

Setelah model lulus evaluasi, langkah terakhir adalah mengintegrasikannya ke sistem produksi.

### A. Ekspor Model ke Format Lain
Untuk kebutuhan deployment pada perangkat keras yang terbatas (seperti Raspberry Pi atau perangkat mobile), ekspor model ke format yang dioptimalkan:
```python
from ultralytics import YOLO

model = YOLO(r"garbage_yolo/yolov8m_run/weights/best.pt")
# Ekspor ke format ONNX (umum digunakan untuk CPU cepat/Web)
model.export(format="onnx")
# Atau ekspor ke format TFLite (untuk Android/Raspberry Pi)
# model.export(format="tflite")
```

### B. Script Penggunaan Inferensi Real-Time (`inference.py`)
Gunakan script ini untuk menguji deteksi objek secara langsung menggunakan kamera (webcam) atau gambar masukan:

```python
import cv2
from ultralytics import YOLO

# Load model terlatih
model = YOLO(r"garbage_yolo/yolov8m_run/weights/best.pt")

# Inisialisasi video capture (0 untuk webcam internal)
cap = cv2.VideoCapture(0)

print("Tekan 'q' pada keyboard untuk keluar dari aplikasi deteksi.")

while cap.isOpened():
    ret, frame = cap.read()
    if not ret:
        break
        
    # Jalankan model YOLO untuk deteksi frame gambar saat ini
    # conf=0.5 berarti tampilkan box dengan akurasi keyakinan di atas 50%
    results = model(frame, conf=0.5)
    
    # Visualisasikan hasil deteksi pada frame gambar
    annotated_frame = results[0].plot()
    
    # Tampilkan jendela video
    cv2.imshow("Garbage Detection YOLOv8m", annotated_frame)
    
    # Keluar jika tombol 'q' ditekan
    if cv2.waitKey(1) & 0xFF == ord('q'):
        break

cap.release()
cv2.destroyAllWindows()
```

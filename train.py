import torch
from ultralytics import YOLO

def main():
    # 1. Deteksi device secara otomatis (menggunakan GPU jika tersedia, jika tidak kembali ke CPU)
    if torch.cuda.is_available():
        device_to_use = 0
        print("[INFO] GPU NVIDIA (CUDA) terdeteksi. Proses training akan menggunakan GPU.")
    else:
        device_to_use = "cpu"
        print("[INFO] GPU tidak terdeteksi. Proses training akan menggunakan CPU (mungkin lambat).")

    # 2. Load pre-trained model (YOLOv8m - Medium)
    # File yolov8m.pt akan diunduh secara otomatis ke direktori kerja Anda jika belum ada
    model = YOLO("yolov8m.pt")

    # 3. Memulai proses training dengan parameter kustom
    # Dokumentasi argumen penting:
    # - data: Path ke file data.yaml
    # - epochs: Jumlah siklus pelatihan maksimal
    # - patience: Jumlah epoch tanpa peningkatan metrik validasi sebelum training dihentikan (Early Stopping)
    # - imgsz: Ukuran gambar input (resolusi dataset kita adalah 416)
    # - batch: Ukuran batch (kurangi menjadi 8 atau 4 jika memori GPU Anda tidak cukup / Out of Memory)
    # - device: Device komputasi (0 untuk GPU, atau 'cpu')
    print("\n[INFO] Memulai training model YOLOv8m...")
    results = model.train(
        data=r"c:\Users\Rahman\Pictures\projectiqbal\dataset\data.yaml",
        epochs=100,             # Batas maksimal epoch
        patience=15,            # Early Stopping: Berhenti jika dalam 15 epoch tidak ada kenaikan mAP50-95
        imgsz=416,              # Ukuran gambar input
        batch=16,               # Batch size
        device=device_to_use,   # GPU (0) atau CPU ('cpu')
        workers=4,              # Jumlah loader thread
        project="garbage_yolo", # Nama folder proyek output utama
        name="yolov8m_run",     # Nama subfolder untuk eksperimen saat ini
        save=True,              # Simpan bobot model (.pt) secara berkala
        plots=True              # Buat visualisasi grafik training (loss, map, dll)
    )

    print("\n[SUCCESS] Proses training selesai!")
    print("Bobot model terbaik disimpan di: garbage_yolo/yolov8m_run/weights/best.pt")

if __name__ == "__main__":
    main()

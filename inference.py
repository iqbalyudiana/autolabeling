import cv2
from ultralytics import YOLO

def main():
    # Load model terlatih
    model_path = r"garbage_yolo/yolov8m_run/weights/best.pt"
    print(f"[INFO] Memuat model terbaik dari {model_path}...")
    model = YOLO(model_path)

    # Inisialisasi video capture (0 untuk webcam internal bawaan laptop/PC)
    cap = cv2.VideoCapture(0)

    if not cap.isOpened():
        print("[ERROR] Tidak dapat membuka webcam. Pastikan kamera terhubung.")
        return

    print("\n==================================================")
    print("🚀 MEMULAI DETEKSI SAMPAH REAL-TIME (WEBCAM)")
    print("Arahkan sampah ke kamera Anda.")
    print("Tekan tombol 'q' di keyboard pada jendela video untuk keluar.")
    print("==================================================")

    while cap.isOpened():
        ret, frame = cap.read()
        if not ret:
            print("[WARNING] Gagal membaca frame dari webcam.")
            break
            
        # Jalankan model YOLO untuk deteksi frame gambar saat ini
        # conf=0.5: Tampilkan deteksi dengan tingkat keyakinan (confidence) > 50%
        results = model(frame, conf=0.5, verbose=False)
        
        # Visualisasikan hasil deteksi langsung pada frame gambar
        annotated_frame = results[0].plot()
        
        # Tampilkan jendela video hasil deteksi
        cv2.imshow("Garbage Detection YOLOv8m - Realtime", annotated_frame)
        
        # Jeda 1ms, keluar jika tombol 'q' ditekan
        if cv2.waitKey(1) & 0xFF == ord('q'):
            break

    # Lepas resource kamera dan tutup jendela
    cap.release()
    cv2.destroyAllWindows()
    print("[INFO] Deteksi selesai. Sampai jumpa!")

if __name__ == "__main__":
    main()

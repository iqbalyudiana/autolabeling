from ultralytics import YOLO

def main():
    # 1. Load model yang sudah dilatih (weights terbaik)
    # Sesuaikan path di bawah jika Anda memindahkan folder output training Anda
    model_path = r"garbage_yolo/yolov8m_run/weights/best.pt"
    
    print(f"[INFO] Memuat model terbaik dari {model_path}...")
    model = YOLO(model_path)

    # 2. Lakukan evaluasi pada data test yang didefinisikan di data.yaml
    print("[INFO] Melakukan validasi pengujian (evaluation) pada split 'test'...")
    metrics = model.val(
        data=r"c:\Users\Rahman\Pictures\projectiqbal\dataset\data.yaml",
        split="test" # Gunakan data test khusus untuk evaluasi akhir
    )

    # 3. Cetak metrik utama ke terminal
    print("\n==================================================")
    print("📈 HASIL EVALUASI MODEL PADA DATA TEST")
    print("==================================================")
    print(f"Mean Average Precision (mAP50): {metrics.results_dict['metrics/mAP50(B)'] * 100:.2f}%")
    print(f"Mean Average Precision (mAP50-95): {metrics.results_dict['metrics/mAP50-95(B)'] * 100:.2f}%")
    print(f"Precision: {metrics.results_dict['metrics/precision(B)'] * 100:.2f}%")
    print(f"Recall: {metrics.results_dict['metrics/recall(B)'] * 100:.2f}%")
    print("==================================================")

if __name__ == "__main__":
    main()

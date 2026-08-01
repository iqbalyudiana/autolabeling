import os
import yaml
from collections import Counter
from PIL import Image

def analyze_dataset(data_yaml_path):
    print("==================================================")
    print("[INFO] MEMULAI EKSPLORASI DAN ANALISIS KUALITAS DATA")
    print("==================================================")

    # 1. Load data.yaml
    if not os.path.exists(data_yaml_path):
        print(f"[ERROR] File {data_yaml_path} tidak ditemukan!")
        return
        
    with open(data_yaml_path, 'r') as f:
        data_cfg = yaml.safe_load(f)
        
    base_path = data_cfg.get('path', '')
    train_dir = os.path.join(base_path, data_cfg.get('train', ''))
    val_dir = os.path.join(base_path, data_cfg.get('val', ''))
    test_dir = os.path.join(base_path, data_cfg.get('test', ''))
    
    classes = data_cfg.get('names', [])
    num_classes = data_cfg.get('nc', len(classes))
    
    print(f"Informasi data.yaml:")
    print(f"  - Root Path: {base_path}")
    print(f"  - Jumlah Kelas: {num_classes}")
    print(f"  - Daftar Kelas: {classes}\n")

    splits = {
        "TRAIN": train_dir,
        "VALIDATION": val_dir,
        "TEST": test_dir
    }
    
    report_content = []
    report_content.append("# 📊 Laporan Eksplorasi Kualitas dan Distribusi Data (EDA)\n")
    report_content.append(f"- **Root Path**: `{base_path}`")
    report_content.append(f"- **Jumlah Kelas**: {num_classes} ({', '.join(classes)})\n")

    # Analisis per Split
    for split_name, img_dir_path in splits.items():
        print(f"Analyzing {split_name} split...")
        # Sesuaikan folder labels
        # Biasanya sejajar dengan folder images, misal: train/images -> train/labels
        parent_dir = os.path.dirname(img_dir_path)
        lbl_dir_path = os.path.join(parent_dir, "labels")
        
        if not os.path.exists(img_dir_path) or not os.path.exists(lbl_dir_path):
            print(f"  [WARNING] Folder untuk {split_name} tidak ditemukan secara lengkap.")
            continue
            
        images = os.listdir(img_dir_path)
        labels = os.listdir(lbl_dir_path)
        
        # Validasi Integritas File
        img_names = {os.path.splitext(f)[0] for f in images if f.lower().endswith(('.jpg', '.jpeg', '.png'))}
        lbl_names = {os.path.splitext(f)[0] for f in labels if f.endswith('.txt')}
        
        missing_labels = img_names - lbl_names
        missing_images = lbl_names - img_names
        corrupt_images = 0
        image_resolutions = Counter()
        image_modes = Counter()
        
        # Cek resolusi dan format gambar (sampel 100 gambar pertama untuk efisiensi jika terlalu banyak)
        sample_size = min(len(images), 100)
        for img_name in list(images)[:sample_size]:
            img_path = os.path.join(img_dir_path, img_name)
            try:
                with Image.open(img_path) as img:
                    image_resolutions[img.size] += 1
                    image_modes[img.mode] += 1
            except Exception:
                corrupt_images += 1
                
        # Hitung Distribusi Kelas & Bounding Box
        class_counts = Counter()
        total_boxes = 0
        objects_per_image = []
        box_areas = []
        
        for lbl_file in labels:
            if not lbl_file.endswith('.txt'):
                continue
            lbl_path = os.path.join(lbl_dir_path, lbl_file)
            with open(lbl_path, 'r') as lf:
                lines = lf.read().strip().split('\n')
                lines = [l.strip() for l in lines if l.strip()]
                
                objects_per_image.append(len(lines))
                
                for line in lines:
                    parts = line.split()
                    if len(parts) >= 5:
                        try:
                            cls_id = int(parts[0])
                            w = float(parts[3])
                            h = float(parts[4])
                            
                            class_counts[cls_id] += 1
                            total_boxes += 1
                            box_areas.append(w * h)
                        except ValueError:
                            pass
                            
        # Statistika deskriptif
        avg_obj = sum(objects_per_image) / len(objects_per_image) if objects_per_image else 0
        max_obj = max(objects_per_image) if objects_per_image else 0
        min_obj = min(objects_per_image) if objects_per_image else 0
        
        # Pengelompokkan ukuran objek (berdasarkan persentase area gambar)
        # Small: area < 0.005 (0.5%), Medium: 0.005 <= area < 0.1 (10%), Large: area >= 0.1
        small_obj = sum(1 for a in box_areas if a < 0.005)
        medium_obj = sum(1 for a in box_areas if 0.005 <= a < 0.1)
        large_obj = sum(1 for a in box_areas if a >= 0.1)
        
        # Menyusun Laporan Markdown
        report_content.append(f"## 📁 Split: {split_name}")
        report_content.append(f"- **Total Gambar**: {len(images)}")
        report_content.append(f"- **Total File Label**: {len(labels)}")
        report_content.append(f"- **Integritas File**:")
        report_content.append(f"  - Gambar tanpa label: {len(missing_labels)}")
        report_content.append(f"  - Label tanpa gambar: {len(missing_images)}")
        report_content.append(f"  - Sampel gambar rusak/corrupt: {corrupt_images} (dari {sample_size} sampel)")
        report_content.append(f"- **Karakteristik Gambar (Sampel)**:")
        report_content.append(f"  - Resolusi terdeteksi: {dict(image_resolutions)}")
        report_content.append(f"  - Color mode: {dict(image_modes)}")
        report_content.append(f"- **Statistik Kepadatan Objek**:")
        report_content.append(f"  - Total objek terdeteksi: {total_boxes}")
        report_content.append(f"  - Rata-rata objek per gambar: {avg_obj:.2f}")
        report_content.append(f"  - Jumlah objek terbanyak dalam 1 gambar: {max_obj}")
        report_content.append(f"  - Jumlah objek tersedikit dalam 1 gambar: {min_obj}")
        report_content.append(f"- **Distribusi Ukuran Objek (Bounding Box Area)**:")
        if total_boxes > 0:
            report_content.append(f"  - Objek Kecil (Area < 0.5% gambar): {small_obj} ({small_obj/total_boxes*100:.2f}%)")
            report_content.append(f"  - Objek Sedang (Area 0.5% - 10% gambar): {medium_obj} ({medium_obj/total_boxes*100:.2f}%)")
            report_content.append(f"  - Objek Besar (Area > 10% gambar): {large_obj} ({large_obj/total_boxes*100:.2f}%)")
        else:
            report_content.append("  - (Tidak ada objek terdeteksi)")
            
        report_content.append("\n### 🏷️ Distribusi Kelas Bounding Box:")
        for idx, name in enumerate(classes):
            cnt = class_counts[idx]
            pct = (cnt / total_boxes * 100) if total_boxes > 0 else 0
            report_content.append(f"- **{name}** (ID {idx}): {cnt} objek ({pct:.2f}%)")
        report_content.append("\n---\n")

    # Tulis hasil laporan ke file markdown
    report_file_path = os.path.join(os.path.dirname(data_yaml_path), "kualitas_dan_distribusi_data.md")
    with open(report_file_path, 'w', encoding='utf-8') as rf:
        rf.write('\n'.join(report_content))
        
    print("==================================================")
    print("[SUCCESS] ANALISIS SELESAI!")
    print(f"Laporan lengkap disimpan di:")
    print(f"  -> {report_file_path}")
    print("==================================================")

if __name__ == "__main__":
    yaml_path = r"c:\Users\Rahman\Pictures\projectiqbal\dataset\data.yaml"
    analyze_dataset(yaml_path)

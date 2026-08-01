import os
import tkinter as tk
from tkinter import filedialog
from PIL import Image, ImageTk
import cv2
from ultralytics import YOLO

class YOLOImageTester:
    def __init__(self, root):
        self.root = root
        self.root.title("YOLOv8 Garbage Detection - Image Tester")
        self.root.geometry("1000x750")
        self.root.configure(bg="#1e1e2e") # Dark modern theme

        # Path ke model terbaik
        self.model_path = r"garbage_yolo/yolov8m_run/weights/best.pt"
        
        # Cek apakah model ada di folder default
        if not os.path.exists(self.model_path):
            print(f"[WARNING] Model tidak ditemukan di '{self.model_path}'.")
            self.model_path = filedialog.askopenfilename(
                title="Pilih file bobot model YOLO (.pt)",
                filetypes=[("PyTorch Weights", "*.pt")]
            )
        
        if self.model_path:
            print(f"[INFO] Memuat model dari {self.model_path}...")
            self.model = YOLO(self.model_path)
            print("[INFO] Model berhasil dimuat!")
        else:
            print("[ERROR] Model tidak dimuat. Aplikasi ditutup.")
            self.root.destroy()
            return

        # --- UI LAYOUT ---
        # 1. Header
        header = tk.Frame(self.root, bg="#313244", height=80)
        header.pack(fill="x")
        
        title_label = tk.Label(
            header, 
            text="🔍 Uji Deteksi Gambar - YOLOv8m", 
            font=("Helvetica", 18, "bold"), 
            fg="#cdd6f4", 
            bg="#313244"
        )
        title_label.pack(pady=15)

        # 2. Main Area (Tempat Gambar)
        self.image_frame = tk.Frame(self.root, bg="#11111b")
        self.image_frame.pack(expand=True, fill="both", padx=20, pady=20)
        
        self.image_label = tk.Label(
            self.image_frame, 
            text="Silakan klik tombol di bawah untuk memilih gambar", 
            fg="#a6adc8", 
            bg="#11111b", 
            font=("Helvetica", 12)
        )
        self.image_label.pack(expand=True, fill="both")

        # 3. Footer (Tombol Aksi)
        footer = tk.Frame(self.root, bg="#313244", height=90)
        footer.pack(fill="x", side="bottom")

        btn_browse = tk.Button(
            footer, 
            text="📂 Pilih Gambar & Deteksi", 
            command=self.browse_and_detect,
            font=("Helvetica", 12, "bold"), 
            bg="#a6e3a1", 
            fg="#11111b", 
            activebackground="#94e2d5", 
            activeforeground="#11111b",
            padx=20,
            pady=10,
            relief="flat"
        )
        btn_browse.pack(pady=20)

    def browse_and_detect(self):
        file_path = filedialog.askopenfilename(
            title="Pilih Gambar untuk Dideteksi",
            filetypes=[("Image Files", "*.jpg *.jpeg *.png *.bmp *.webp")]
        )
        
        if not file_path:
            return

        print(f"[INFO] Memproses gambar: {file_path}")
        
        # Jalankan inferensi YOLO
        # conf=0.25 adalah threshold keyakinan minimal 25%
        results = self.model(file_path, conf=0.25)
        
        # Plot hasil deteksi ke numpy array (format BGR)
        res_plotted = results[0].plot()
        
        # Ubah dari BGR (OpenCV) ke RGB (PIL)
        res_rgb = cv2.cvtColor(res_plotted, cv2.COLOR_BGR2RGB)
        
        # Ubah ke objek PIL Image
        pil_img = Image.fromarray(res_rgb)
        
        # Sesuaikan ukuran agar pas di jendela (maksimal lebar 950, tinggi 550)
        max_size = (950, 550)
        pil_img.thumbnail(max_size, Image.Resampling.LANCZOS)
        
        # Ubah ke format ImageTk agar bisa ditampilkan di Tkinter
        img_tk = ImageTk.PhotoImage(pil_img)
        
        # Perbarui tampilan UI
        self.image_label.configure(image=img_tk, text="")
        self.image_label.image = img_tk  # Simpan referensi agar tidak dihapus garbage collector
        
        print("[SUCCESS] Deteksi selesai dan ditampilkan.")

if __name__ == "__main__":
    root = tk.Tk()
    app = YOLOImageTester(root)
    root.mainloop()

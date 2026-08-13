from fastapi import FastAPI, File, UploadFile, Form, HTTPException
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from ultralytics import YOLO
import uvicorn
from PIL import Image
import io
import os
import database

app = FastAPI(title="YOLOv8 Auto Labelling API")

@app.on_event("startup")
def startup_event():
    database.init_db()

os.makedirs("datasets", exist_ok=True)
os.makedirs("datasets/avatars", exist_ok=True)
app.mount("/datasets", StaticFiles(directory="datasets"), name="datasets")
app.mount("/avatars", StaticFiles(directory="datasets/avatars"), name="avatars")

# Path ke file model YOLO (pastikan file best.pt diletakkan satu folder dengan main.py)
MODEL_PATH = "best.pt"

import torch
_original_load = torch.load
def _patched_load(*args, **kwargs):
    kwargs['weights_only'] = False
    return _original_load(*args, **kwargs)
torch.load = _patched_load

# Memuat model YOLO
try:
    if os.path.exists(MODEL_PATH):
        model = YOLO(MODEL_PATH)
        print("Model berhasil dimuat!")
    else:
        model = None
        print(f"Warning: File model '{MODEL_PATH}' tidak ditemukan. Silakan masukkan file best.pt di folder backend.")
except Exception as e:
    model = None
    print(f"Error memuat model: {e}")

@app.get("/")
def read_root():
    return {"message": "YOLOv8 API berjalan. Kirim POST request ke /predict dengan gambar."}

@app.get("/classes")
def get_classes():
    if model:
        return {"classes": model.names}
    return {"classes": {}}

@app.get("/stats")
def get_stats(username: str):
    return database.get_user_stats(username)

@app.post("/predict")
async def predict(file: UploadFile = File(...)):
    if model is None:
        return JSONResponse(status_code=500, content={"error": "Model belum dimuat. Pastikan file best.pt ada di folder backend."})
    
    try:
        # Membaca file gambar yang diupload
        contents = await file.read()
        image = Image.open(io.BytesIO(contents)).convert("RGB")
        
        # Titik tengah gambar untuk referensi fokus
        img_width, img_height = image.size
        img_center_x = img_width / 2
        img_center_y = img_height / 2
        
        # Menjalankan deteksi (inference)
        results = model(image)
        
        # Memformat hasil deteksi
        predictions = []
        for result in results:
            boxes = result.boxes
            for box in boxes:
                # Koordinat bounding box
                x1, y1, x2, y2 = box.xyxy[0].tolist()
                
                # Titik tengah bounding box
                box_center_x = (x1 + x2) / 2
                box_center_y = (y1 + y2) / 2
                
                # Hitung jarak kuadrat (squared distance) dari kotak ke tengah gambar
                distance_sq = (box_center_x - img_center_x)**2 + (box_center_y - img_center_y)**2
                
                # Confidence score (kepercayaan)
                confidence = float(box.conf[0])
                
                # Class (ID dan Nama)
                class_id = int(box.cls[0])
                class_name = model.names[class_id]
                
                predictions.append({
                    "class_id": class_id,
                    "class_name": class_name,
                    "confidence": confidence,
                    "distance_sq": distance_sq, # Simpan jarak
                    "bbox": {
                        "x1": x1,
                        "y1": y1,
                        "x2": x2,
                        "y2": y2
                    }
                })
                
        # FOKUS KE TENGAH: Jika ada deteksi, urutkan berdasarkan yang posisinya paling dekat ke tengah gambar
        if predictions:
            # Mengurutkan dari jarak terkecil ke terbesar
            predictions.sort(key=lambda p: p["distance_sq"])
            # Ambil 1 objek pertama (paling tengah)
            predictions = [predictions[0]]
                
        return {
            "filename": file.filename, 
            "predictions": predictions
        }

    except Exception as e:
        import traceback
        traceback.print_exc()
        return JSONResponse(status_code=500, content={"error": str(e)})

@app.post("/register")
def register(username: str = Form(...), password: str = Form(...)):
    success = database.create_user(username, password)
    if success:
        return {"message": "User registered successfully"}
    else:
        raise HTTPException(status_code=400, detail="Username already exists")

@app.post("/login")
def login(username: str = Form(...), password: str = Form(...)):
    user = database.get_user(username)
    if not user:
        raise HTTPException(status_code=401, detail="Invalid credentials")
    
    if database.verify_password(password, user["password_hash"]):
        return {"message": "Login successful", "username": username}
    else:
        raise HTTPException(status_code=401, detail="Invalid credentials")

@app.post("/change-password")
def change_password(username: str = Form(...), old_password: str = Form(...), new_password: str = Form(...)):
    success = database.change_password(username, old_password, new_password)
    if success:
        return {"message": "Password changed successfully"}
    else:
        raise HTTPException(status_code=400, detail="Invalid old password or username")

import time

@app.post("/dataset/upload")
async def upload_dataset(
    username: str = Form(...), 
    directory_id: int = Form(...),
    labels: str = Form(None),
    new_class_name: str = Form(None),
    file: UploadFile = File(...)
):
    if model is None and labels is None:
        return JSONResponse(status_code=500, content={"error": "Model belum dimuat dan label tidak diberikan."})
    
    try:
        contents = await file.read()
        image = Image.open(io.BytesIO(contents)).convert("RGB")
        img_width, img_height = image.size
        img_center_x, img_center_y = img_width / 2, img_height / 2
        
        final_yolo_lines = []
        class_name = "Tidak Ada Deteksi"
        
        if labels is not None and new_class_name is not None:
            # Gunakan label manual dari frontend
            class_name = new_class_name
            import json
            try:
                manual_labels = json.loads(labels)
                for lbl in manual_labels:
                    final_yolo_lines.append(f"{lbl['class_id']} {lbl['x_c_norm']} {lbl['y_c_norm']} {lbl['w_norm']} {lbl['h_norm']}")
            except Exception as e:
                print(f"Error parsing manual labels: {e}")
        else:
            # Inference dengan YOLO jika tidak ada label manual
            results = model(image)
            predictions = []
            for result in results:
                for box in result.boxes:
                    x1, y1, x2, y2 = box.xyxy[0].tolist()
                    box_center_x, box_center_y = (x1 + x2) / 2, (y1 + y2) / 2
                    distance_sq = (box_center_x - img_center_x)**2 + (box_center_y - img_center_y)**2
                    
                    class_id = int(box.cls[0])
                    c_name = model.names[class_id]
                    
                    x_c_norm = box_center_x / img_width
                    y_c_norm = box_center_y / img_height
                    w_norm = (x2 - x1) / img_width
                    h_norm = (y2 - y1) / img_height
                    
                    predictions.append({
                        "class_id": class_id,
                        "class_name": c_name,
                        "distance_sq": distance_sq,
                        "yolo_line": f"{class_id} {x_c_norm} {y_c_norm} {w_norm} {h_norm}"
                    })
                    
            if predictions:
                predictions.sort(key=lambda p: p["distance_sq"])
                final_prediction = predictions[0]
                class_name = final_prediction["class_name"]
                final_yolo_lines.append(final_prediction["yolo_line"])
            
        # Struktur direktori yang lebih rapi (Skema Direktori per User/Dataset)
        base_dir = f"datasets/{username}/dir_{directory_id}"
        images_dir = os.path.join(base_dir, "images")
        labels_dir = os.path.join(base_dir, "labels")
        os.makedirs(images_dir, exist_ok=True)
        os.makedirs(labels_dir, exist_ok=True)
            
        timestamp = int(time.time())
        original_ext = os.path.splitext(file.filename)[1]
        if not original_ext:
            original_ext = ".jpg"
            
        safe_class_name = class_name.replace(" ", "_")
        new_filename = f"{safe_class_name}_{timestamp}{original_ext}"
        base_name = os.path.splitext(new_filename)[0]
        
        image_path = os.path.join(images_dir, new_filename)
        label_path = os.path.join(labels_dir, f"{base_name}.txt")
        
        # Save image
        image.save(image_path)
        
        # Save labels
        with open(label_path, "w") as f:
            for line in final_yolo_lines:
                f.write(line + "\n")
                
        # Insert to DB
        dataset_id = database.add_dataset(new_filename, image_path, label_path, class_name, username, directory_id)
        
        return {
            "message": "Dataset berhasil diunggah",
            "dataset_id": dataset_id,
            "filename": new_filename,
            "class_name": class_name
        }

    except Exception as e:
        return JSONResponse(status_code=500, content={"error": str(e)})

from typing import Optional

@app.get("/dataset")
def get_datasets(username: Optional[str] = None, directory_id: Optional[int] = None):
    datasets = database.get_datasets(directory_id=directory_id, username=username)
    return {"datasets": datasets}

@app.delete("/dataset/{dataset_id}")
def delete_dataset(dataset_id: int):
    record = database.delete_dataset(dataset_id)
    if record:
        try:
            if os.path.exists(record["image_path"]):
                os.remove(record["image_path"])
            if record["label_path"] and os.path.exists(record["label_path"]):
                os.remove(record["label_path"])
            return {"message": "Dataset deleted successfully"}
        except Exception as e:
            return JSONResponse(status_code=500, content={"error": f"Failed to delete files: {str(e)}"})
    else:
        raise HTTPException(status_code=404, detail="Dataset not found")

@app.post("/directory")
def create_directory(name: str = Form(...), username: str = Form(...)):
    dir_id = database.create_directory(name, username)
    if dir_id:
        return {"message": "Directory created successfully", "id": dir_id}
    else:
        raise HTTPException(status_code=500, detail="Failed to create directory")

@app.get("/directory")
def get_directories(username: str):
    dirs = database.get_directories(username)
    return {"directories": dirs}

from pydantic import BaseModel
from typing import List

class BBoxUpdate(BaseModel):
    class_id: int
    x_c_norm: float
    y_c_norm: float
    w_norm: float
    h_norm: float

class LabelsUpdateRequest(BaseModel):
    labels: List[BBoxUpdate]
    new_class_name: str

@app.get("/dataset/{dataset_id}/labels")
def get_dataset_labels(dataset_id: int):
    # Fetch from database to get label_path
    conn = database.get_db_connection()
    c = conn.cursor()
    c.execute("SELECT label_path FROM dataset WHERE id = ?", (dataset_id,))
    record = c.fetchone()
    conn.close()
    
    if not record or not record["label_path"]:
        raise HTTPException(status_code=404, detail="Dataset or labels not found")
        
    labels = []
    if os.path.exists(record["label_path"]):
        with open(record["label_path"], "r") as f:
            for line in f:
                parts = line.strip().split()
                if len(parts) == 5:
                    labels.append({
                        "class_id": int(parts[0]),
                        "x_c_norm": float(parts[1]),
                        "y_c_norm": float(parts[2]),
                        "w_norm": float(parts[3]),
                        "h_norm": float(parts[4])
                    })
    return {"labels": labels}

@app.put("/dataset/{dataset_id}/labels")
def update_dataset_labels(dataset_id: int, request: LabelsUpdateRequest):
    conn = database.get_db_connection()
    c = conn.cursor()
    c.execute("SELECT label_path FROM dataset WHERE id = ?", (dataset_id,))
    record = c.fetchone()
    conn.close()
    
    if not record or not record["label_path"]:
        raise HTTPException(status_code=404, detail="Dataset not found")
        
    # Write new labels to the file
    try:
        with open(record["label_path"], "w") as f:
            for lbl in request.labels:
                f.write(f"{lbl.class_id} {lbl.x_c_norm} {lbl.y_c_norm} {lbl.w_norm} {lbl.h_norm}\n")
    except Exception as e:
        return JSONResponse(status_code=500, content={"error": f"Failed to save labels: {str(e)}"})
        
    # Update class_name in database
    database.update_dataset_class(dataset_id, request.new_class_name)
    
    return {"message": "Labels updated successfully"}

from export_utils import process_export

class ChangePasswordRequest(BaseModel):
    username: str
    old_password: str
    new_password: str

class UpdateUsernameRequest(BaseModel):
    old_username: str
    new_username: str

@app.get("/user/profile")
def get_user_profile(username: str):
    profile = database.get_user_profile(username)
    if profile:
        return profile
    raise HTTPException(status_code=404, detail="User not found")

@app.post("/user/update_username")
def update_username(request: UpdateUsernameRequest):
    success = database.update_username(request.old_username, request.new_username)
    if success:
        # Pindahkan folder dataset eksisting jika ada
        import shutil
        old_dir = f"datasets/exports/{request.old_username}"
        new_dir = f"datasets/exports/{request.new_username}"
        if os.path.exists(old_dir):
            if not os.path.exists(new_dir):
                os.makedirs(os.path.dirname(new_dir), exist_ok=True)
                shutil.move(old_dir, new_dir)
        return {"message": "Username berhasil diubah"}
    raise HTTPException(status_code=400, detail="Username gagal diubah atau nama pengguna sudah digunakan")

@app.post("/user/upload_photo")
async def upload_photo(username: str = Form(...), file: UploadFile = File(...)):
    ext = file.filename.split('.')[-1].lower()
    if ext not in ['jpg', 'jpeg', 'png', 'webp', 'bmp']:
        raise HTTPException(status_code=400, detail="File harus berupa gambar (jpg, png, dsb)")
        
    photo_filename = f"{username}_{os.urandom(4).hex()}.{ext}"
    photo_path = os.path.join("datasets", "avatars", photo_filename)
    os.makedirs(os.path.join("datasets", "avatars"), exist_ok=True)
    
    with open(photo_path, "wb") as buffer:
        buffer.write(await file.read())
        
    database.update_profile_photo(username, photo_filename)
    return {"message": "Foto profil berhasil diperbarui", "photo_url": photo_filename}

class ExportRequest(BaseModel):
    username: str
    directory_id: int
    directory_name: str
    export_type: str
    train_ratio: float
    val_ratio: float
    augmentations: dict

@app.post("/dataset/export")
def export_dataset(request: ExportRequest):
    datasets = database.get_datasets(directory_id=request.directory_id)
    if not datasets:
        raise HTTPException(status_code=404, detail="No data found in directory")
    
    zip_path, export_dir = process_export(
        datasets, 
        request.export_type, 
        request.train_ratio, 
        request.val_ratio,
        request.augmentations, 
        request.username, 
        request.directory_id,
        request.directory_name
    )
    
    if request.export_type == "yolo" and model:
        classes_dict = model.names
        has_test = (request.train_ratio + request.val_ratio) < 0.99
        with open(os.path.join(export_dir, "data.yaml"), "w") as f:
            f.write("train: images/train\n")
            f.write("val: images/val\n")
            if has_test:
                f.write("test: images/test\n")
            f.write("\n")
            f.write(f"nc: {len(classes_dict)}\n")
            f.write(f"names: {list(classes_dict.values())}\n")
        
        # Re-zip to include data.yaml
        import shutil
        shutil.make_archive(export_dir, 'zip', export_dir)
        
    return {"download_url": f"/{zip_path}"}

if __name__ == "__main__":
    # Menjalankan server pada 0.0.0.0 agar bisa diakses dari Flutter via WiFi/Hotspot
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)

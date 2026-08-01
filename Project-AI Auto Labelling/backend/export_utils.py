import os
import shutil
import zipfile
import json
import random
from PIL import Image, ImageEnhance

def convert_yolo_to_bbox(x_c, y_c, w, h, img_w, img_h):
    x1 = (x_c - w / 2) * img_w
    y1 = (y_c - h / 2) * img_h
    x2 = (x_c + w / 2) * img_w
    y2 = (y_c + h / 2) * img_h
    return x1, y1, x2, y2

def convert_bbox_to_yolo(x1, y1, x2, y2, img_w, img_h):
    x_c = ((x1 + x2) / 2) / img_w
    y_c = ((y1 + y2) / 2) / img_h
    w = (x2 - x1) / img_w
    h = (y2 - y1) / img_h
    return x_c, y_c, w, h

def apply_augmentation(image, labels, config):
    """
    Applies augmentation based on the config.
    labels: list of dicts: {'class_id': int, 'x_c': float, 'y_c': float, 'w': float, 'h': float}
    Returns a list of (aug_image, aug_labels, suffix)
    """
    results = [ (image.copy(), [l.copy() for l in labels], "") ]
    img_w, img_h = image.size

    # Horizontal Flip
    if config.get("flip_horizontal", False):
        new_img = image.transpose(Image.FLIP_LEFT_RIGHT)
        new_labels = []
        for lbl in labels:
            x_c = lbl['x_c']
            # Mirror the x center
            new_x_c = 1.0 - x_c
            new_labels.append({
                'class_id': lbl['class_id'],
                'x_c': new_x_c, 'y_c': lbl['y_c'],
                'w': lbl['w'], 'h': lbl['h']
            })
        results.append((new_img, new_labels, "_flipH"))

    # Brightness adjustment
    if config.get("random_brightness", False):
        # We create one brightened version
        enhancer = ImageEnhance.Brightness(image)
        factor = random.uniform(0.5, 1.5)
        new_img = enhancer.enhance(factor)
        results.append((new_img, [l.copy() for l in labels], f"_bright_{factor:.2f}"))

    # Grayscale
    if config.get("grayscale", False):
        new_img = image.convert("L").convert("RGB") # Keep 3 channels but grayscale
        results.append((new_img, [l.copy() for l in labels], "_gray"))

    return results

def resize_image_and_labels(image, labels, target_size=(640, 640)):
    """
    Resizes image. YOLO labels are normalized (0-1), so they remain mathematically identical 
    relative to the new width/height, as long as aspect ratio is ignored (simple resize).
    If we pad to maintain aspect ratio, label coordinates would change. 
    For simplicity and standard YOLOv8, standard resizing is common.
    """
    new_img = image.resize(target_size, Image.LANCZOS)
    return new_img, labels

def process_export(datasets, export_type, train_ratio, val_ratio, augmentations, username, dir_id, dir_name):
    # Sanitize dir_name for safe path
    safe_dir_name = "".join([c for c in dir_name if c.isalpha() or c.isdigit() or c==' ']).rstrip().replace(" ", "_")
    if not safe_dir_name:
        safe_dir_name = f"dir_{dir_id}"
        
    export_dir = f"datasets/exports/{username}/{safe_dir_name}"
    if os.path.exists(export_dir):
        shutil.rmtree(export_dir)
    os.makedirs(export_dir)

    random.shuffle(datasets)
    train_split = int(len(datasets) * train_ratio)
    val_split = train_split + int(len(datasets) * val_ratio)
    
    train_data = datasets[:train_split]
    val_data = datasets[train_split:val_split]
    test_data = datasets[val_split:]
    
    resize_option = augmentations.get("resize", "None")
    do_resize = resize_option != "None"
    
    if resize_option == "640":
        target_size = (640, 640)
    elif resize_option == "416":
        target_size = (416, 416)
    elif resize_option == "320":
        target_size = (320, 320)
    elif resize_option == "224":
        target_size = (224, 224)
    elif resize_option == "299":
        target_size = (299, 299)
    else:
        target_size = (640, 640) # Fallback

    classes_found = set()

    def process_split(split_name, data_list):
        if export_type == "yolo":
            img_dir = os.path.join(export_dir, "images", split_name)
            lbl_dir = os.path.join(export_dir, "labels", split_name)
            os.makedirs(img_dir, exist_ok=True)
            os.makedirs(lbl_dir, exist_ok=True)
        else:
            # Classification
            split_dir = os.path.join(export_dir, split_name)
            os.makedirs(split_dir, exist_ok=True)

        for record in data_list:
            img_path = record['image_path']
            lbl_path = record['label_path']
            class_name = record['class_name']
            if class_name:
                classes_found.add(class_name)

            if not os.path.exists(img_path):
                continue

            try:
                img = Image.open(img_path).convert("RGB")
            except:
                continue
                
            labels = []
            if os.path.exists(lbl_path):
                with open(lbl_path, "r") as f:
                    for line in f:
                        parts = line.strip().split()
                        if len(parts) == 5:
                            labels.append({
                                'class_id': int(parts[0]),
                                'x_c': float(parts[1]),
                                'y_c': float(parts[2]),
                                'w': float(parts[3]),
                                'h': float(parts[4])
                            })
            
            # Apply augmentations
            aug_results = apply_augmentation(img, labels, augmentations)
            
            base_filename = os.path.splitext(os.path.basename(img_path))[0]

            for i, (a_img, a_lbl, suffix) in enumerate(aug_results):
                if do_resize:
                    a_img, a_lbl = resize_image_and_labels(a_img, a_lbl, target_size)
                
                new_file_name = f"{base_filename}{suffix}.jpg"
                
                if export_type == "yolo":
                    # Save Image
                    a_img.save(os.path.join(img_dir, new_file_name))
                    # Save Label
                    with open(os.path.join(lbl_dir, f"{os.path.splitext(new_file_name)[0]}.txt"), "w") as f:
                        for l in a_lbl:
                            f.write(f"{l['class_id']} {l['x_c']:.6f} {l['y_c']:.6f} {l['w']:.6f} {l['h']:.6f}\n")
                else:
                    # Classification
                    # Only take the first bounding box's class, or use record class_name
                    c_name = "Unknown"
                    if len(a_lbl) > 0:
                        # Assuming classification image corresponds to the first bounding box class
                        # Need a mapping if class_id is known, but record['class_name'] is overall class
                        pass
                    if class_name:
                        c_name = class_name
                        
                    cls_dir = os.path.join(split_dir, c_name)
                    os.makedirs(cls_dir, exist_ok=True)
                    a_img.save(os.path.join(cls_dir, new_file_name))

    process_split("train", train_data)
    process_split("val", val_data)
    if len(test_data) > 0:
        process_split("test", test_data)

    # Generate data.yaml for YOLO
    if export_type == "yolo":
        # Create a basic data.yaml. We need class mapping.
        # Ideally, we should pass class dictionary. We'll fetch it in main.py.
        pass

    # Zip the folder
    zip_filename = f"{export_dir}.zip"
    shutil.make_archive(export_dir, 'zip', export_dir)
    
    # Return the path to the zip file and export dir
    return zip_filename, export_dir

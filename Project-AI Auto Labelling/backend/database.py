import sqlite3
import bcrypt
import os

DB_NAME = "dataset.db"

def init_db():
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()
    # Create users table
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            password_hash TEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )
    ''')
    # Directories table
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS directories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            username TEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        )
    ''')
    # Dataset table
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS dataset (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            filename TEXT NOT NULL,
            image_path TEXT NOT NULL,
            label_path TEXT,
            class_name TEXT,
            uploaded_by TEXT NOT NULL,
            directory_id INTEGER,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ''')
    
    # Try adding directory_id column if it doesn't exist (for existing databases)
    try:
        cursor.execute('ALTER TABLE dataset ADD COLUMN directory_id INTEGER')
    except sqlite3.OperationalError:
        pass # Column already exists
        
    # Try adding profile_photo column to users
    try:
        cursor.execute('ALTER TABLE users ADD COLUMN profile_photo TEXT')
    except sqlite3.OperationalError:
        pass # Column already exists
        
    conn.commit()
    conn.close()

def hash_password(password: str) -> str:
    salt = bcrypt.gensalt()
    hashed = bcrypt.hashpw(password.encode('utf-8'), salt)
    return hashed.decode('utf-8')

def verify_password(plain_password: str, hashed_password: str) -> bool:
    return bcrypt.checkpw(plain_password.encode('utf-8'), hashed_password.encode('utf-8'))

def create_user(username: str, password: str):
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()
    try:
        hashed = hash_password(password)
        cursor.execute("INSERT INTO users (username, password_hash) VALUES (?, ?)", (username, hashed))
        conn.commit()
        return True
    except sqlite3.IntegrityError:
        # Username already exists
        return False
    finally:
        conn.close()

def get_user(username: str):
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()
    cursor.execute("SELECT id, username, password_hash FROM users WHERE username = ?", (username,))
    user = cursor.fetchone()
    conn.close()
    if user:
        return {"id": user[0], "username": user[1], "password_hash": user[2]}
    return None

def change_password(username: str, old_password: str, new_password: str) -> bool:
    user = get_user(username)
    if not user:
        return False
        
    if verify_password(old_password, user["password_hash"]):
        new_hashed = hash_password(new_password)
        conn = sqlite3.connect(DB_NAME)
        cursor = conn.cursor()
        cursor.execute("UPDATE users SET password_hash = ? WHERE username = ?", (new_hashed, username))
        conn.commit()
        conn.close()
        return True
    return False

def get_user_profile(username: str):
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()
    cursor.execute("SELECT id, username, profile_photo, created_at FROM users WHERE username = ?", (username,))
    user = cursor.fetchone()
    conn.close()
    if user:
        return {"id": user[0], "username": user[1], "profile_photo": user[2], "created_at": user[3]}
    return None

def update_profile_photo(username: str, photo_path: str) -> bool:
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()
    cursor.execute("UPDATE users SET profile_photo = ? WHERE username = ?", (photo_path, username))
    conn.commit()
    conn.close()
    return True

def update_username(old_username: str, new_username: str) -> bool:
    conn = sqlite3.connect(DB_NAME)
    cursor = conn.cursor()
    try:
        # Check if new_username already exists
        cursor.execute("SELECT id FROM users WHERE username = ?", (new_username,))
        if cursor.fetchone():
            return False
            
        cursor.execute("UPDATE users SET username = ? WHERE username = ?", (new_username, old_username))
        cursor.execute("UPDATE directories SET username = ? WHERE username = ?", (new_username, old_username))
        cursor.execute("UPDATE dataset SET uploaded_by = ? WHERE uploaded_by = ?", (new_username, old_username))
        conn.commit()
        return True
    except sqlite3.Error as e:
        print(f"Error updating username: {e}")
        return False
    finally:
        conn.close()

def get_db_connection():
    conn = sqlite3.connect(DB_NAME)
    conn.row_factory = sqlite3.Row
    return conn

def add_dataset(filename, image_path, label_path, class_name, uploaded_by, directory_id):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        c.execute("INSERT INTO dataset (filename, image_path, label_path, class_name, uploaded_by, directory_id) VALUES (?, ?, ?, ?, ?, ?)", 
                  (filename, image_path, label_path, class_name, uploaded_by, directory_id))
        conn.commit()
        inserted_id = c.lastrowid
        conn.close()
        return inserted_id
    except sqlite3.Error as e:
        print(f"Error adding dataset: {e}")
        return None

def get_datasets(directory_id=None, username=None):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        if directory_id:
            c.execute("SELECT * FROM dataset WHERE directory_id = ? ORDER BY created_at DESC", (directory_id,))
        elif username:
            c.execute("SELECT * FROM dataset WHERE uploaded_by = ? ORDER BY created_at DESC", (username,))
        else:
            c.execute("SELECT * FROM dataset ORDER BY created_at DESC")
        datasets = [dict(row) for row in c.fetchall()]
        conn.close()
        return datasets
    except sqlite3.Error as e:
        print(f"Error fetching datasets: {e}")
        return []

def delete_dataset(dataset_id):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        c.execute("SELECT image_path, label_path FROM dataset WHERE id = ?", (dataset_id,))
        record = c.fetchone()
        
        c.execute("DELETE FROM dataset WHERE id = ?", (dataset_id,))
        conn.commit()
        conn.close()
        return dict(record) if record else None
    except sqlite3.Error as e:
        print(f"Error deleting dataset: {e}")
        return None

def update_dataset_class(dataset_id, new_class_name):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        c.execute("UPDATE dataset SET class_name = ? WHERE id = ?", (new_class_name, dataset_id))
        conn.commit()
        
        c.execute("SELECT * FROM dataset WHERE id = ?", (dataset_id,))
        record = c.fetchone()
        conn.close()
        return dict(record) if record else None
    except sqlite3.Error as e:
        print(f"Error updating dataset class: {e}")
        return None

# --- Directories CRUD ---

def create_directory(name: str, username: str):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        c.execute("INSERT INTO directories (name, username) VALUES (?, ?)", (name, username))
        conn.commit()
        inserted_id = c.lastrowid
        conn.close()
        return inserted_id
    except sqlite3.Error as e:
        print(f"Error creating directory: {e}")
        return None

def get_directories(username: str):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        c.execute("SELECT * FROM directories WHERE username = ? ORDER BY created_at DESC", (username,))
        dirs = [dict(row) for row in c.fetchall()]
        
        # Tambahkan informasi jumlah dataset untuk setiap direktori
        for d in dirs:
            c.execute("SELECT COUNT(*) FROM dataset WHERE directory_id = ?", (d['id'],))
            d['dataset_count'] = c.fetchone()[0]
            
        conn.close()
        return dirs
    except sqlite3.Error as e:
        print(f"Error fetching directories: {e}")
        return []

def get_user_stats(username: str):
    try:
        conn = get_db_connection()
        c = conn.cursor()
        c.execute("SELECT COUNT(*) FROM dataset WHERE uploaded_by = ?", (username,))
        total_images = c.fetchone()[0]
        
        c.execute("SELECT COUNT(*) FROM directories WHERE username = ?", (username,))
        total_dirs = c.fetchone()[0]
        
        conn.close()
        return {"total_images": total_images, "total_directories": total_dirs}
    except sqlite3.Error as e:
        print(f"Error fetching stats: {e}")
        return {"total_images": 0, "total_directories": 0}

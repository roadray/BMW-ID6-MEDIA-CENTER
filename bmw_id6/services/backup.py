import hashlib, shutil
from datetime import datetime
from pathlib import Path
from .logger import data_dir

def backup_files(paths):
    dest = data_dir() / "backups" / datetime.now().strftime("%Y%m%d_%H%M%S")
    dest.mkdir(parents=True, exist_ok=False)
    rows = []
    for item in paths:
        src = Path(item)
        if src.is_file():
            target = dest / src.name
            shutil.copy2(src, target)
            rows.append(f"{src.name},{target.stat().st_size},{hashlib.sha256(target.read_bytes()).hexdigest()}")
    (dest / "SHA256_MANIFEST.csv").write_text("filename,size,sha256\n"+"\n".join(rows), encoding="utf-8")
    return dest, len(rows)

import json, uuid
from datetime import datetime, timezone
from .logger import data_dir, get_logger

def record_event(name, details=None):
    get_logger().info("%s | %s", name, details or {})
    folder = data_dir() / "sessions"
    folder.mkdir(exist_ok=True)
    row = {"id":str(uuid.uuid4()), "time":datetime.now(timezone.utc).isoformat(),
           "event":name, "details":details or {}}
    with (folder / f"{datetime.now():%Y%m%d}.jsonl").open("a",encoding="utf-8") as f:
        f.write(json.dumps(row,ensure_ascii=False)+"\n")

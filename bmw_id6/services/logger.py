import logging
from logging.handlers import RotatingFileHandler
from pathlib import Path
from PySide6.QtCore import QStandardPaths

def data_dir():
    p = Path(QStandardPaths.writableLocation(QStandardPaths.AppLocalDataLocation))
    p.mkdir(parents=True, exist_ok=True)
    return p

def get_logger():
    log = logging.getLogger("BMW_ID6")
    log.setLevel(logging.INFO)
    if not log.handlers:
        h = RotatingFileHandler(data_dir() / "application.log", maxBytes=2000000,
                                backupCount=5, encoding="utf-8")
        h.setFormatter(logging.Formatter("%(asctime)s | %(levelname)s | %(message)s"))
        log.addHandler(h)
    return log

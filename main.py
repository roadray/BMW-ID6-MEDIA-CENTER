import sys
from PySide6.QtWidgets import QApplication
from bmw_id6.ui.main_window import MainWindow
if __name__ == "__main__":
    app = QApplication(sys.argv)
    app.setApplicationName("BMW ID6 MEDIA CENTER")
    app.setStyle("Fusion")
    w = MainWindow()
    w.show()
    sys.exit(app.exec())

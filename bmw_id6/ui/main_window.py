import sys
from PySide6.QtCore import QUrl
from PySide6.QtGui import QDesktopServices
from PySide6.QtWidgets import (
    QApplication, QCheckBox, QFileDialog, QFrame, QGridLayout, QHBoxLayout,
    QLabel, QMainWindow, QMessageBox, QPushButton, QTextEdit, QVBoxLayout,
    QWidget, QTabWidget
)
from bmw_id6.services.ssh_external import launch_client, check_port
from bmw_id6.services.github_release import latest_release
from bmw_id6.services.backup import backup_files
from bmw_id6.services.battery import read_battery_status
from bmw_id6.services.session import record_event
from bmw_id6.services.logger import get_logger

VERSION = "0.1.1"
TELEGRAM_PHONE = "+82 10 4573 1281"
TELEGRAM_URL = "https://t.me/+821045731281"
log = get_logger()


class MainWindow(QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle(f"BMW ID6 MEDIA CENTER v{VERSION}")
        self.resize(1180, 780)
        self.setMinimumSize(900, 620)
        self.ssh_path = ""
        self.setStyleSheet("""
            QMainWindow,QWidget { background:#101820; color:#E8EEF2; font-family:'Segoe UI'; font-size:14px; }
            QFrame#card { background:#1B2A34; border:1px solid #304652; border-radius:10px; }
            QLabel#title { font-size:27px; font-weight:700; color:white; }
            QPushButton { background:#176B87; color:white; border:0; border-radius:7px; padding:10px 14px; }
            QPushButton:hover { background:#2186A5; }
            QLineEdit { background:#243746; border:1px solid #405968; border-radius:6px; padding:8px; color:white; }
            QTextEdit { background:#0B1116; border:1px solid #304652; border-radius:7px; }
            QListWidget { background:#172630; border:0; padding:7px; }
            QTabWidget::pane { border:1px solid #304652; }
            QTabBar::tab { background:#1B2A34; padding:10px 16px; }
            QTabBar::tab:selected { background:#24536A; }
        """)
        self.build()
        record_event("application_started", {"version": VERSION})

    def card(self, title, widget):
        frame = QFrame()
        frame.setObjectName("card")
        layout = QVBoxLayout(frame)
        heading = QLabel(title)
        heading.setStyleSheet("font-size:15px;font-weight:bold;color:#65B5FF")
        layout.addWidget(heading)
        layout.addWidget(widget)
        return frame

    def build(self):
        root = QWidget()
        self.setCentralWidget(root)
        outer = QHBoxLayout(root)

        nav = QVBoxLayout()
        brand = QLabel("BMW\nID6 MEDIA")
        brand.setStyleSheet("font-size:23px;font-weight:800;color:#4BA8FF;padding:8px")
        nav.addWidget(brand)
        menu = QLabel("DASHBOARD\n\nVEHICLE PROFILE\n\nPRE-CHECKLIST\n\nACTIVITY LOG\n\nABOUT")
        menu.setStyleSheet("color:#AFC2D2;padding:12px;line-height:1.5")
        nav.addWidget(menu)
        nav.addStretch()
        outer.addLayout(nav, 1)

        body = QVBoxLayout()
        title = QLabel("BMW ID6 MEDIA CENTER")
        title.setObjectName("title")
        body.addWidget(title)
        body.addWidget(QLabel(f"Version {VERSION}  |  Windows 10 / 11  |  BMW G30 · NBT EVO · iDrive 6"))

        self.tabs = QTabWidget()
        body.addWidget(self.tabs, 1)

        dashboard = QWidget()
        grid = QGridLayout(dashboard)
        self.vehicle = QLabel("BMW G30 / NBT EVO / iDrive 6\n차량 통신 상태: 확인되지 않음")
        self.battery = QLabel("실제 배터리 데이터 미수신")
        self.status = QLabel("PC용 보조 도구 · ECU 쓰기 기능 없음")
        grid.addWidget(self.card("VEHICLE PROFILE", self.vehicle), 0, 0)
        grid.addWidget(self.card("BATTERY STATUS", self.battery), 0, 1)
        grid.addWidget(self.card("SAFETY STATUS", self.status), 1, 0, 1, 2)
        grid.addWidget(QLabel("차량 연결 및 ECU 통신은 별도 진단 장비로 검증해야 합니다."), 2, 0, 1, 2)
        self.tabs.addTab(dashboard, "대시보드")

        checklist = QWidget()
        check_layout = QVBoxLayout(checklist)
        check_layout.addWidget(QLabel("차량 작업 전 확인 사항"))
        for item in (
            "차량이 안전한 장소에 주차되어 있습니다.",
            "OBD/ENET 케이블 연결 상태를 확인했습니다.",
            "차량 소프트웨어 작업 전 원본 설정과 백업을 확보했습니다.",
            "본 프로그램은 ECU 코딩이나 플래싱을 수행하지 않습니다.",
        ):
            box = QCheckBox(item)
            box.stateChanged.connect(lambda state, text=item: self.say(("확인: " if state else "해제: ") + text))
            check_layout.addWidget(box)
        check_layout.addStretch()
        self.tabs.addTab(checklist, "준비 체크리스트")

        tools = QWidget()
        tool_layout = QVBoxLayout(tools)
        self.host = __import__("PySide6.QtWidgets", fromlist=["QLineEdit"]).QLineEdit()
        self.host.setPlaceholderText("장비 IP 주소 (선택)")
        self.port = __import__("PySide6.QtWidgets", fromlist=["QLineEdit"]).QLineEdit("22")
        self.port.setMaximumWidth(100)
        tool_layout.addWidget(self.card("SSH TARGET HOST", self.host))
        tool_layout.addWidget(self.port)
        row = QHBoxLayout()
        actions = [
            ("SSH 프로그램 선택", self.pick),
            ("SSH 프로그램 실행", self.launch),
            ("TCP 포트 확인", self.check_ssh),
            ("배터리 상태 확인", self.battery_check),
            ("파일 백업", self.backup),
            ("GitHub 업데이트 확인", self.update),
        ]
        for label, callback in actions:
            button = QPushButton(label)
            button.clicked.connect(callback)
            row.addWidget(button)
        tool_layout.addLayout(row)
        tool_layout.addWidget(QLabel("SSH 잠금 해제/차량 설정 변경 기능은 포함하지 않습니다."))
        tool_layout.addStretch()
        self.tabs.addTab(tools, "도구")

        logs = QWidget()
        log_layout = QVBoxLayout(logs)
        self.output = QTextEdit()
        self.output.setReadOnly(True)
        log_layout.addWidget(self.output)
        self.tabs.addTab(logs, "작업 로그")

        about = QWidget()
        about_layout = QVBoxLayout(about)
        about_layout.addWidget(QLabel(
            f"<h2>BMW ID6 MEDIA CENTER v{VERSION}</h2>"
            "<p>Windows PC용 초기 GUI 도구입니다.</p>"
            "<p>차량 ECU 코딩, 플래싱, SSH 잠금 해제, 펌웨어 변경, YouTube/OTT 재생 기능은 제공하지 않습니다.</p>"
            f"<p><b>Telegram 문의:</b> {TELEGRAM_PHONE}</p>"
        ))
        telegram = QPushButton("Telegram으로 문의하기")
        telegram.clicked.connect(self.open_telegram)
        telegram.setMaximumWidth(240)
        about_layout.addWidget(telegram)
        about_layout.addStretch()
        self.tabs.addTab(about, "정보 / 문의")

        outer.addLayout(body, 5)

    def say(self, message):
        if hasattr(self, "output"):
            self.output.append(message)
        log.info(message)

    def open_telegram(self):
        if not QDesktopServices.openUrl(QUrl(TELEGRAM_URL)):
            QMessageBox.warning(self, "Telegram", "Telegram 링크를 열지 못했습니다. 전화번호를 사용해 Telegram에서 직접 검색하세요.")
        else:
            self.say("Telegram 문의 링크를 열었습니다.")

    def pick(self):
        path, _ = QFileDialog.getOpenFileName(self, "외부 SSH 프로그램 선택", "", "Programs (*.exe)")
        if path:
            self.ssh_path = path
            self.say("SSH 프로그램 경로 설정 완료")
            record_event("ssh_selected")

    def launch(self):
        try:
            if not self.ssh_path:
                raise ValueError("먼저 SSH 프로그램을 선택하세요.")
            launch_client(self.ssh_path)
            self.say("외부 SSH 클라이언트를 실행했습니다.")
            record_event("ssh_launched")
        except Exception as exc:
            self.say(f"SSH 실행 실패: {exc}")
            log.exception("SSH launch failed")

    def check_ssh(self):
        try:
            host = self.host.text().strip()
            if not host:
                raise ValueError("IP 주소를 입력하세요.")
            port = int(self.port.text())
            if not 1 <= port <= 65535:
                raise ValueError("포트는 1~65535 사이여야 합니다.")
            check_port(host, port)
            self.say("TCP 포트 응답 확인. SSH 로그인/인증 성공을 의미하지 않습니다.")
            record_event("ssh_tcp_reachable", {"port": port})
        except Exception as exc:
            self.say(f"TCP 포트 확인 실패: {exc}")
            record_event("ssh_check_failed", {"error": str(exc)})

    def battery_check(self):
        result = read_battery_status()
        self.battery.setText(result["message"])
        self.say(result["message"])
        record_event("battery_check", {"available": result["available"]})

    def backup(self):
        paths, _ = QFileDialog.getOpenFileNames(self, "백업할 파일 선택", "", "All files (*.*)")
        if not paths:
            return
        try:
            destination, count = backup_files(paths)
            self.say(f"{count}개 파일 백업 완료: {destination}")
            record_event("backup_completed", {"count": count})
        except Exception as exc:
            QMessageBox.critical(self, "백업 오류", str(exc))

    def update(self):
        try:
            release = latest_release()
            QMessageBox.information(
                self, "GitHub Release",
                f"최신 릴리스: {release['tag']}\n{release['url']}\n\n현재 버전은 릴리스 조회만 지원합니다. 자동 설치는 비활성화되어 있습니다."
            )
            self.say(f"GitHub Release 확인: {release['tag']}")
            record_event("release_checked", {"tag": release["tag"]})
        except Exception as exc:
            self.say(f"업데이트 확인 실패: {exc}")

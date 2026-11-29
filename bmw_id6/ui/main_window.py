from PySide6.QtWidgets import *
from bmw_id6.services.ssh_external import launch_client, check_port
from bmw_id6.services.github_release import latest_release
from bmw_id6.services.backup import backup_files
from bmw_id6.services.battery import read_battery_status
from bmw_id6.services.session import record_event
from bmw_id6.services.logger import get_logger
log=get_logger()

class MainWindow(QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("BMW ID6 MEDIA CENTER")
        self.resize(1260,820)
        self.ssh_path=""
        self.setStyleSheet("""
        QMainWindow,QWidget{background:#101722;color:#E8EEF7;font-family:'Segoe UI';font-size:14px}
        QFrame#card{background:#1B2939;border:1px solid #2B4058;border-radius:14px}
        QLabel#title{font-size:27px;font-weight:700;color:white}
        QPushButton{background:#1677D2;color:white;border:0;border-radius:8px;padding:11px}
        QPushButton:hover{background:#258CEB}
        QLineEdit{background:#24364A;border:1px solid #40556D;border-radius:7px;padding:9px;color:white}
        QTextEdit{background:#111D2B;border:1px solid #34475C;border-radius:8px}
        QListWidget{background:#172333;border:0;padding:8px}
        """)
        self.build()
        record_event("application_started",{"version":"0.1.0"})

    def card(self,title,widget):
        f=QFrame(); f.setObjectName("card"); l=QVBoxLayout(f)
        t=QLabel(title); t.setStyleSheet("font-size:16px;font-weight:bold;color:#65B5FF")
        l.addWidget(t); l.addWidget(widget); return f

    def build(self):
        c=QWidget(); self.setCentralWidget(c); outer=QHBoxLayout(c)
        nav=QVBoxLayout(); brand=QLabel("BMW\nID6 MEDIA")
        brand.setStyleSheet("font-size:24px;font-weight:800;color:#4BA8FF")
        nav.addWidget(brand); menu=QListWidget()
        menu.addItems(["Dashboard","Vehicle","Compatibility","SSH Connection","Battery Monitor",
                       "Backup","Monitoring","License","Settings"])
        nav.addWidget(menu); outer.addLayout(nav,1)
        body=QVBoxLayout()
        title=QLabel("BMW ID6 MEDIA CENTER"); title.setObjectName("title"); body.addWidget(title)
        body.addWidget(QLabel("Universal Edition  |  Windows 10 / 11"))
        self.vehicle=QLabel("차량 정보 미연결")
        self.battery=QLabel("실제 배터리 데이터 미수신")
        self.license=QLabel("관리자 승인 연동은 서버 설정 후 제공")
        row=QHBoxLayout()
        for name,w in [("VEHICLE",self.vehicle),("BATTERY",self.battery),("LICENSE",self.license)]:
            row.addWidget(self.card(name,w))
        body.addLayout(row)
        self.host=QLineEdit(); self.host.setPlaceholderText("차량/장비 IP 주소")
        self.port=QLineEdit("22"); self.port.setMaximumWidth(120)
        body.addWidget(self.card("SSH TARGET",self.host))
        body.addWidget(self.port)
        buttons=QHBoxLayout()
        for label,fn in [("SSH 프로그램 선택",self.pick),("SSH 프로그램 실행",self.launch),
                         ("SSH 포트 확인",self.check_ssh),("배터리 확인",self.battery_check),
                         ("파일 백업",self.backup),("GitHub 업데이트 확인",self.update)]:
            b=QPushButton(label); b.clicked.connect(fn); buttons.addWidget(b)
        body.addLayout(buttons)
        self.output=QTextEdit(); self.output.setReadOnly(True)
        body.addWidget(self.card("ACTIVITY MONITOR",self.output),1)
        outer.addLayout(body,4)

    def say(self,text): self.output.append(text)

    def pick(self):
        p,_=QFileDialog.getOpenFileName(self,"외부 SSH 프로그램 선택","","Programs (*.exe)")
        if p: self.ssh_path=p; self.say("SSH 프로그램 경로 설정 완료"); record_event("ssh_selected")

    def launch(self):
        try:
            if not self.ssh_path: raise ValueError("먼저 SSH 프로그램을 선택하세요.")
            launch_client(self.ssh_path); self.say("외부 SSH 클라이언트 실행"); record_event("ssh_launched")
        except Exception as e:
            self.say(f"SSH 실행 실패: {e}"); log.exception("SSH launch failed")

    def check_ssh(self):
        try:
            host=self.host.text().strip()
            if not host: raise ValueError("IP 주소를 입력하세요.")
            check_port(host,int(self.port.text()))
            self.say("TCP 포트 응답 확인. SSH 로그인/인증 성공을 의미하지 않습니다.")
            record_event("ssh_tcp_reachable",{"port":int(self.port.text())})
        except Exception as e:
            self.say(f"SSH 포트 확인 실패: {e}"); record_event("ssh_check_failed",{"error":str(e)})

    def battery_check(self):
        r=read_battery_status()
        self.battery.setText(r["message"]); self.say(r["message"])
        record_event("battery_check",{"available":r["available"]})

    def backup(self):
        paths,_=QFileDialog.getOpenFileNames(self,"백업할 파일 선택","","All files (*.*)")
        if not paths: return
        try:
            dest,count=backup_files(paths); self.say(f"{count}개 파일 백업: {dest}")
            record_event("backup_completed",{"count":count})
        except Exception as e: QMessageBox.critical(self,"백업 오류",str(e))

    def update(self):
        try:
            r=latest_release()
            QMessageBox.information(self,"GitHub Release",
                f"최신 릴리스: {r['tag']}\n{r['url']}\n\n초기 버전은 조회만 합니다. 자동 설치는 비활성화되어 있습니다.")
            self.say(f"GitHub Release 확인: {r['tag']}")
            record_event("release_checked",{"tag":r["tag"]})
        except Exception as e:
            self.say(f"업데이트 확인 실패: {e}")

import platform, socket, sys
from datetime import datetime
from pathlib import Path
from PySide6.QtCore import Qt
from PySide6.QtGui import QFont
from PySide6.QtWidgets import QApplication,QCheckBox,QFileDialog,QFrame,QGridLayout,QHBoxLayout,QLabel,QMainWindow,QMessageBox,QPushButton,QTextEdit,QVBoxLayout,QWidget,QTabWidget

VERSION="0.1.1"
class MainWindow(QMainWindow):
 def __init__(self):
  super().__init__(); self.setWindowTitle("BMW ID6 MEDIA CENTER v"+VERSION); self.resize(960,660); self.setMinimumSize(780,520); self.logs=[]; self.build_ui(); self.log("프로그램이 시작되었습니다."); self.refresh()
 def build_ui(self):
  root=QWidget(); box=QVBoxLayout(root); title=QLabel("BMW ID6 MEDIA CENTER"); title.setObjectName("title"); box.addWidget(title); box.addWidget(QLabel("G30 · NBT EVO · iDrive 6 | Windows PC 도구")); self.tabs=QTabWidget(); box.addWidget(self.tabs); self.setCentralWidget(root)
  home=QWidget(); grid=QGridLayout(home); self.pc=self.card("PC 정보","확인 중"); grid.addWidget(self.pc,0,0); grid.addWidget(self.card("차량 프로필","BMW G30 / NBT EVO / iDrive 6\n차량 통신 상태: 확인되지 않음"),0,1); grid.addWidget(self.card("안전 범위","ECU 쓰기, 코딩, 플래싱, SSH 변경 기능은 포함되지 않습니다."),1,0,1,2); b=QPushButton("PC 정보 새로고침"); b.clicked.connect(self.refresh); grid.addWidget(b,2,0); self.tabs.addTab(home,"대시보드")
  check=QWidget(); v=QVBoxLayout(check); v.addWidget(QLabel("차량 연결 전 확인 사항"))
  for t in ["차량이 안전한 장소에 주차되어 있습니다.","OBD/ENET 케이블 연결을 물리적으로 확인했습니다.","차량 소프트웨어 작업 전 원본 설정과 백업을 확보했습니다.","본 프로그램은 ECU 변경 작업을 수행하지 않습니다."]:
   c=QCheckBox(t); c.stateChanged.connect(lambda s,x=t:self.log(("확인: " if s else "해제: ")+x)); v.addWidget(c)
  v.addStretch(); self.tabs.addTab(check,"준비 체크리스트")
  page=QWidget(); p=QVBoxLayout(page); self.view=QTextEdit(); self.view.setReadOnly(True); p.addWidget(self.view); row=QHBoxLayout(); save=QPushButton("로그 저장"); clear=QPushButton("로그 지우기"); save.clicked.connect(self.save); clear.clicked.connect(self.clear); row.addWidget(save); row.addWidget(clear); p.addLayout(row); self.tabs.addTab(page,"작업 로그")
  about=QWidget(); a=QVBoxLayout(about); a.addWidget(QLabel("<h2>버전 0.1.1</h2><p>Windows용 초기 GUI 버전</p><p>PC 네트워크 정보는 차량 연결 성공을 의미하지 않습니다.</p>")); a.addStretch(); self.tabs.addTab(about,"정보")
  self.setStyleSheet("QMainWindow,QWidget{background:#101820;color:#e8eef2} QLabel#title{font-size:26px;font-weight:bold;padding:12px} QFrame{background:#1b2a34;border:1px solid #304652;border-radius:8px} QTabBar::tab{background:#1b2a34;padding:10px} QTabBar::tab:selected{background:#24536a} QPushButton{background:#176b87;border:0;border-radius:5px;padding:9px} QTextEdit{background:#0b1116}")
 def card(self,title,text):
  f=QFrame(); l=QVBoxLayout(f); h=QLabel(title); h.setFont(QFont("",12,QFont.Bold)); self.body=QLabel(text); self.body.setWordWrap(True); self.body.setTextInteractionFlags(Qt.TextSelectableByMouse); l.addWidget(h); l.addWidget(self.body); f.value=self.body; return f
 def refresh(self):
  try: ip=socket.gethostbyname(socket.gethostname())
  except OSError: ip="확인할 수 없음"
  self.pc.value.setText(f"컴퓨터: {socket.gethostname()}\n로컬 IP: {ip}\nOS: {platform.platform()}\n※ PC 정보이며 차량 통신 상태가 아닙니다."); self.log("PC 정보를 새로고침했습니다.")
 def log(self,msg):
  line=f"[{datetime.now():%Y-%m-%d %H:%M:%S}] {msg}"; self.logs.append(line)
  if hasattr(self,"view"): self.view.append(line)
 def save(self):
  p,_=QFileDialog.getSaveFileName(self,"로그 저장","id6_media_center.log","Log (*.log);;Text (*.txt)")
  if p: Path(p).write_text("\n".join(self.logs),encoding="utf-8"); QMessageBox.information(self,"완료","로그를 저장했습니다.")
 def clear(self): self.logs=[]; self.view.clear(); self.log("로그를 초기화했습니다.")
if __name__=="__main__":
 app=QApplication(sys.argv); w=MainWindow(); w.show(); sys.exit(app.exec())

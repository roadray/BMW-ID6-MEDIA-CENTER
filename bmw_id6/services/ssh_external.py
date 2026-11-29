import socket
import subprocess
from pathlib import Path

def launch_client(executable):
    p = Path(executable)
    if not p.is_file() or p.suffix.lower() != ".exe":
        raise ValueError("유효한 SSH 클라이언트 EXE를 선택하세요.")
    return subprocess.Popen([str(p)], shell=False)

def check_port(host, port=22, timeout=3):
    # TCP 포트 응답만 확인합니다. SSH 로그인/차량 호환성 인증이 아닙니다.
    with socket.create_connection((host, int(port)), timeout=timeout):
        return True

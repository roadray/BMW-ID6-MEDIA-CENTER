def read_battery_status(adapter=None):
    if adapter is None:
        return {"available":False, "voltage_v":None, "soc_percent":None,
                "message":"진단 어댑터 미연결 — 실제 배터리 데이터를 읽지 못했습니다."}
    return adapter.read_battery_status()

def voltage_alert(voltage_v, engine_running=False):
    if voltage_v is None: return "UNKNOWN", "전압 데이터 없음"
    if not engine_running and voltage_v < 12.0:
        return "CRITICAL", "저전압. ECU 코딩/프로그래밍을 진행하지 마세요."
    if not engine_running and voltage_v < 12.3:
        return "WARNING", "배터리 충전을 권장합니다."
    if not engine_running and voltage_v < 12.5:
        return "CAUTION", "배터리 상태와 측정 조건을 확인하세요."
    return "OK", "경고 기준 미만"

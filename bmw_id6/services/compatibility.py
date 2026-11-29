def evaluate_vehicle(info):
    hu = (info.get("head_unit") or "").upper()
    drive = (info.get("idrive") or "").upper()
    if not hu or not drive:
        return "UNKNOWN", "차량/헤드유닛 정보를 확인하지 못했습니다."
    if "NBT EVO" in hu and "ID6" in drive:
        return "CANDIDATE", "ID6 후보입니다. 펌웨어/하드웨어별 추가 검증이 필요합니다."
    return "UNVERIFIED", "지원 여부를 확인할 수 없습니다."

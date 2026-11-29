from bmw_id6.services.compatibility import evaluate_vehicle
from bmw_id6.services.battery import voltage_alert

def test_unknown_vehicle_not_approved():
    assert evaluate_vehicle({})[0] == "UNKNOWN"

def test_id6_only_candidate():
    assert evaluate_vehicle({"head_unit":"NBT EVO","idrive":"ID6"})[0] == "CANDIDATE"

def test_low_voltage():
    assert voltage_alert(11.8)[0] == "CRITICAL"

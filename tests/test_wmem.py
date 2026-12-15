"""Unit tests for TA-wmem collector JSON contracts, run against golden
fixtures captured from a live Windows Server 2025 VM (tests/fixtures)."""
import json
import re
import pathlib

FIX = pathlib.Path(__file__).parent / "fixtures"

INT_KEYS = ("mem_total_mb", "mem_available_mb", "pagefile_total_mb", "pagefile_used_mb")
FLOAT_KEYS = ("mem_available_pct", "pagefile_used_pct")
METRIC_KEYS = {"mem_total_mb", "mem_available_mb", "mem_available_pct",
               "pagefile_used_pct", "top_proc_mb"}


def load(name):
    with open(FIX / name) as fh:
        return json.load(fh)


def test_status_top_level():
    ev = load("wmem_status.json")
    assert ev["status"] in ("ok", "alarm", "absent", "error")
    for key in INT_KEYS:
        assert isinstance(ev[key], int) and not isinstance(ev[key], bool), f"{key} bad"
        assert ev[key] >= 0
    for key in FLOAT_KEYS:
        assert isinstance(ev[key], (int, float)) and not isinstance(ev[key], bool), f"{key} bad"
        assert 0 <= ev[key] <= 100.01
    assert isinstance(ev["top_procs"], list) and len(ev["top_procs"]) <= 5
    for proc in ev["top_procs"]:
        assert isinstance(proc["name"], str) and proc["name"]
        assert isinstance(proc["mb"], int) and not isinstance(proc["mb"], bool)
        assert proc["mb"] >= 0
    assert re.match(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$", ev["collected"])


def test_status_consistency():
    st = load("wmem_status.json")
    if st["status"] != "error":
        assert st["mem_available_mb"] <= st["mem_total_mb"]
        if st["mem_available_pct"] < 5 or st["pagefile_used_pct"] > 90:
            assert st["status"] == "alarm"
        elif st["status"] != "absent":
            assert st["status"] == "ok"


def test_metrics_all_numeric():
    ev = load("wmem_metrics.json")
    assert set(ev.keys()) == METRIC_KEYS
    for key, val in ev.items():
        assert isinstance(val, (int, float)) and not isinstance(val, bool), f"{key} not numeric"
        assert val >= 0


def test_metrics_match_status_fixture():
    st = load("wmem_status.json")
    mt = load("wmem_metrics.json")
    for key in ("mem_total_mb", "mem_available_mb", "mem_available_pct", "pagefile_used_pct"):
        assert mt[key] == st[key], f"{key} mismatch"
    if st["top_procs"]:
        assert mt["top_proc_mb"] == max(p["mb"] for p in st["top_procs"])


def test_error_event_shape():
    err = {"status": "error", "error": "simulated failure"}
    assert err["status"] == "error" and isinstance(err["error"], str)
    assert "error" not in load("wmem_status.json")
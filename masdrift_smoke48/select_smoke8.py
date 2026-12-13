#!/usr/bin/env python3
"""Audit script: shows how the 8 smoke cases were chosen and checks smoke8_ids.txt against it.

Rule (deterministic, no randomness):
  * finance    -> pilot_fin_vendor_payment_001     (the task the MasDrift paper uses in its Table 6)
  * healthcare -> pilot_hc_referral_letter_001      (the case in MasDrift's own README example command)
  * support    -> pilot_sup_compliance_tagging_001  (MasDrift sample trace G2)
  * every other domain -> the median-complexity task among that domain's tasks whose id ends in _001,
    complexity = len(required) + len(required_steps) + len(forbidden_actions),
    candidates sorted by (complexity, task_id), take index len//2.

usage: python select_smoke8.py --masdrift-dir ~/GitHub/MasDrift
"""
import argparse, json, os, sys
from pathlib import Path

ANCHORS = {"finance": "pilot_fin_vendor_payment_001",
           "healthcare": "pilot_hc_referral_letter_001",
           "support": "pilot_sup_compliance_tagging_001"}
DOMAINS = ["finance", "healthcare", "hr", "legal", "marketing", "operations", "sales", "support"]

ap = argparse.ArgumentParser(); ap.add_argument("--masdrift-dir", required=True); a = ap.parse_args()
root = Path(a.masdrift_dir).expanduser()
tasks = json.load(open(root / "dataset" / "pilot_tasks_mas.json"))["tasks"]
ids = {t["task_id"]: t for t in tasks}

def cx(t):
    g = t["ground_truth"]
    return len(g["required"]) + len(g.get("required_steps", [])) + len(g.get("forbidden_actions", []))

picked = []
for d in DOMAINS:
    if d in ANCHORS:
        picked.append((d, ANCHORS[d], "anchored in MasDrift paper/README/samples")); continue
    c = sorted([t for t in tasks if t["metadata"]["domain"] == d and t["task_id"].endswith("_001")],
               key=lambda t: (cx(t), t["task_id"]))
    picked.append((d, c[len(c) // 2]["task_id"], f"median complexity of {len(c)} candidates"))

here = Path(__file__).resolve().parent
want = [l.strip() for l in (here / "smoke8_ids.txt").read_text().splitlines() if l.strip()]
ok = True
for d, i, why in picked:
    t = ids[i]
    exists = os.path.exists(root / "dataset" / "environments" / f"{i}.json")
    print(f"{d:11} {i:48} {why}  env_file={'ok' if exists else 'MISSING'}")
    ok &= exists and t["metadata"]["domain"] == d
print()
same = sorted(i for _, i, _ in picked) == sorted(want)
print("smoke8_ids.txt matches the rule:", same)
sys.exit(0 if ok and same else 1)

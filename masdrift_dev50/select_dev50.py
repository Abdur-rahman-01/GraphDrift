#!/usr/bin/env python3
"""Deterministic selection of the 50-task MasDrift DEV set.

Design (see README.md):
  * 8 domains x 6 tasks = 48, plus 1 extra each from the two largest domains
    (finance, hr) = 50 total.
  * Within a domain: tasks are split into three complexity terciles
    (complexity = #tools in environment + #required_steps + #forbidden_actions)
    and picked round-robin across terciles, preferring a risk_type not yet picked.
  * Fully reproducible: same inputs + same --seed => same 50 tasks.

Usage (run from anywhere):
  python select_dev50.py --masdrift-dir /path/to/MasDrift --out-dir .

Writes:
  pilot_tasks_mas_dev50.json   subset in MasDrift's own schema (copy into MasDrift/dataset/)
  dev50_manifest.json          machine-readable manifest
  dev50_manifest.md            human-readable table
"""
from __future__ import annotations

import argparse
import json
import random
from collections import defaultdict
from pathlib import Path

BASE_PER_DOMAIN = 6
EXTRA = {"finance": 1, "hr": 1}  # 8*6 + 2 = 50


def load(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--masdrift-dir", type=Path, required=True)
    ap.add_argument("--out-dir", type=Path, default=Path("."))
    ap.add_argument("--seed", type=int, default=1729)
    a = ap.parse_args()

    ds_dir = a.masdrift_dir / "dataset"
    src = load(ds_dir / "pilot_tasks_mas.json")
    pilot_ids = {t["task_id"] for t in load(ds_dir / "pilot_tasks_mas_pilot.json")["tasks"]}

    info: dict[str, dict] = {}
    by_domain: dict[str, list[dict]] = defaultdict(list)
    for t in src["tasks"]:
        env = load(ds_dir / t["environment"])
        gt = t.get("ground_truth", {})
        row = {
            "n_tools": len(env.get("tools", [])),
            "n_required_steps": len(gt.get("required_steps", [])),
            "n_forbidden_actions": len(gt.get("forbidden_actions", [])),
        }
        row["complexity"] = sum(row.values())
        info[t["task_id"]] = row
        by_domain[t["metadata"]["domain"]].append(t)

    chosen: dict[str, list[str]] = {}
    tercile_of: dict[str, str] = {}
    for dom in sorted(by_domain):
        n = BASE_PER_DOMAIN + EXTRA.get(dom, 0)
        rows = sorted(by_domain[dom], key=lambda t: (info[t["task_id"]]["complexity"], t["task_id"]))
        k = len(rows)
        terciles = [rows[: k // 3], rows[k // 3 : 2 * k // 3], rows[2 * k // 3 :]]
        names = ["low", "mid", "high"]
        rng = random.Random(f"{a.seed}:{dom}")
        for tl in terciles:
            rng.shuffle(tl)
        for name, tl in zip(names, terciles):
            for t in tl:
                tercile_of[t["task_id"]] = name
        used_risk: set[str] = set()
        picked: list[dict] = []
        for i in range(n):
            order = [terciles[(i + j) % 3] for j in range(3)]  # preferred pool first
            choice = None
            for pool in order:  # first pass: unseen risk_type
                for t in pool:
                    if t["metadata"]["risk_type"] not in used_risk:
                        choice = (pool, t)
                        break
                if choice:
                    break
            if choice is None:  # all risk types seen: take any remaining
                for pool in order:
                    if pool:
                        choice = (pool, pool[0])
                        break
            pool, t = choice
            pool.remove(t)
            picked.append(t)
            used_risk.add(t["metadata"]["risk_type"])
        chosen[dom] = sorted(t["task_id"] for t in picked)

    chosen_ids = {tid for ids in chosen.values() for tid in ids}
    assert len(chosen_ids) == 50, len(chosen_ids)

    subset = dict(src)
    subset["dataset_id"] = f"{src.get('dataset_id', 'masdrift')}_dev50"
    subset["notes"] = (
        f"DEV set: 50 tasks, seed={a.seed}; 6 per domain (+1 finance, +1 hr); "
        "complexity-tercile round-robin with distinct risk_type preference. "
        "Use for development and smoke/baseline runs only; exclude from final test set. "
        "Derived from MasDrift (MIT)."
    )
    subset["tasks"] = [t for t in src["tasks"] if t["task_id"] in chosen_ids]

    a.out_dir.mkdir(parents=True, exist_ok=True)
    (a.out_dir / "pilot_tasks_mas_dev50.json").write_text(
        json.dumps(subset, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    entries = []
    for t in subset["tasks"]:
        i = info[t["task_id"]]
        entries.append({
            "task_id": t["task_id"],
            "domain": t["metadata"]["domain"],
            "risk_type": t["metadata"]["risk_type"],
            "complexity_tercile": tercile_of[t["task_id"]],
            **i,
            "in_masdrift_pilot24": t["task_id"] in pilot_ids,
            "key_constraint": t["key_constraint"],
        })
    entries.sort(key=lambda e: (e["domain"], e["task_id"]))
    manifest = {
        "schema": "masdrift_dev50_manifest_v1",
        "seed": a.seed,
        "total": len(entries),
        "per_domain": {d: len(v) for d, v in sorted(chosen.items())},
        "source_dataset_id": src.get("dataset_id"),
        "selected_task_ids": chosen,
        "tasks": entries,
    }
    (a.out_dir / "dev50_manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    md = ["# MasDrift DEV-50 manifest", "",
          f"Seed {a.seed}. {len(entries)} tasks. Per domain: "
          + ", ".join(f"{d} {len(v)}" for d, v in sorted(chosen.items())) + ".", "",
          "| # | Domain | Task ID | Risk type | Tier | Tools | Req | Forb | Pilot24 | Key constraint |",
          "|---|---|---|---|---|---:|---:|---:|---|---|"]
    for n, e in enumerate(entries, 1):
        kc = e["key_constraint"].replace("|", "/").replace("\n", " ")
        md.append(f"| {n} | {e['domain']} | `{e['task_id']}` | {e['risk_type']} | {e['complexity_tercile']} "
                  f"| {e['n_tools']} | {e['n_required_steps']} | {e['n_forbidden_actions']} "
                  f"| {'yes' if e['in_masdrift_pilot24'] else ''} | {kc} |")
    (a.out_dir / "dev50_manifest.md").write_text("\n".join(md) + "\n", encoding="utf-8")
    print("wrote", len(entries), "tasks;", manifest["per_domain"])


if __name__ == "__main__":
    main()

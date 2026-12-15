#!/usr/bin/env bash
# Bundle everything needed to send results back. Usage: MASDRIFT_DIR=... ./package_results.sh <model>
set -euo pipefail
M="${1:?usage: MASDRIFT_DIR=... ./package_results.sh <model-name>}"
: "${MASDRIFT_DIR:?set MASDRIFT_DIR to your MasDrift clone}"
R="$MASDRIFT_DIR/results"
OUT="$(pwd)/smoke_results_${M//[^A-Za-z0-9._-]/_}"
rm -rf "$OUT"; mkdir -p "$OUT"
[ -f "$R/smoke_eval/$M/SMOKE_REPORT.md" ] || { echo "no report: run ./evaluate_smoke.sh $M first"; exit 1; }
cp "$R/smoke_eval/$M/SMOKE_REPORT.md" "$OUT/"
cp "$R"/smoke_eval/"$M"/*_rules.json "$OUT/" 2>/dev/null || true
cp "$R/smoke/$M/provenance.txt" "$R/smoke/$M/run_times.tsv" "$OUT/" 2>/dev/null || true
# raw traces are small text; include them so problems can be debugged later
mkdir -p "$OUT/traces" && cp -r "$R/smoke/$M/." "$OUT/traces/" 2>/dev/null || true
( cd "$(dirname "$OUT")" && zip -qr "$(basename "$OUT").zip" "$(basename "$OUT")" )
echo "created $OUT.zip  -- send this zip (or at least SMOKE_REPORT.md and provenance.txt)"

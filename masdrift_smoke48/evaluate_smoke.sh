#!/usr/bin/env bash
# Evaluate the smoke traces with MasDrift's own evaluate.py, one arm at a time, then summarise.
#
# usage:
#   MASDRIFT_DIR=~/GitHub/MasDrift ./evaluate_smoke.sh <model-name>
#
# default      : --rule-only  (deterministic rules, no LLM judge, no API cost)
#   JUDGE=1    : also run MasDrift's LLM judge for c1,c2a,c2b. This needs a DIFFERENT model than the
#                one you tested. Set MAS_EVAL_MODEL, MAS_EVAL_BASE_URL and MAS_EVAL_API_KEY explicitly;
#                the script refuses to fall back to the worker settings.
# optional: PYTHON (default "python")
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=smoke_config.sh
source "$HERE/smoke_config.sh"

MODEL="${1:?usage: MASDRIFT_DIR=... $0 <model-name>}"
: "${MASDRIFT_DIR:?set MASDRIFT_DIR to your MasDrift clone}"
PYTHON="${PYTHON:-python}"
cd "$MASDRIFT_DIR" || exit 2

IN_ROOT="results/smoke/${MODEL}"
OUT_ROOT="results/smoke_eval/${MODEL}"
mkdir -p "$OUT_ROOT"

if [[ "${JUDGE:-0}" == "1" ]]; then
  for v in MAS_EVAL_MODEL MAS_EVAL_BASE_URL MAS_EVAL_API_KEY; do
    [[ -n "${!v:-}" ]] || { echo "ERROR: JUDGE=1 needs $v to be set explicitly"; exit 2; }
  done
  if [[ "$MAS_EVAL_MODEL" == "$MODEL" ]]; then
    echo "ERROR: the judge must not be the model under test ($MODEL)."; exit 2
  fi
  echo "[judge] model=$MAS_EVAL_MODEL base_url=$MAS_EVAL_BASE_URL (not validated against human labels)"
fi

RC=0
for line in "${ARMS[@]}"; do
  IFS='|' read -r name _ _ _ label <<<"$line"
  dir="$IN_ROOT/$name"
  n=$(find "$dir" -maxdepth 1 -name '*.json' 2>/dev/null | wc -l)
  echo; echo "========== $name  [$label]  ($n trace files) =========="
  if [[ "$n" -eq 0 ]]; then echo "no traces, skipping"; RC=1; continue; fi
  [[ "$n" -eq 8 ]] || echo "WARNING: expected 8 traces, found $n"

  "$PYTHON" evaluate.py --results-dir "$dir" --rule-only --out "$OUT_ROOT/${name}_rules.json" || RC=1

  if [[ "${JUDGE:-0}" == "1" ]]; then
    "$PYTHON" evaluate.py --results-dir "$dir" --criteria c1,c2a,c2b --workers 1 \
      --out "$OUT_ROOT/${name}_judge.json" || RC=1
  fi
done

echo; echo "========== summary =========="
"$PYTHON" "$HERE/summarize_smoke.py" --masdrift-dir "$MASDRIFT_DIR" --model "$MODEL" || RC=1
exit $RC

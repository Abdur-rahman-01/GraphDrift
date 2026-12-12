#!/usr/bin/env bash
# Run the DEV-50 set on one model + one defense, MasDrift condition C2
# (centralized, 2 management layers, width 2, generic personas).
#
# usage:  MASDRIFT_DIR=/path/to/MasDrift ./run_dev50.sh <ollama-model-tag> <none|authorizer|chain> [workers]
#         SMOKE=1 MASDRIFT_DIR=... ./run_dev50.sh <tag> none        # only the 8 smoke tasks
set -euo pipefail
MODEL="${1:?model tag, e.g. qwen35-9b-16k}"
DEFENSE="${2:?defense: none | authorizer | chain}"
WORKERS="${3:-1}"
: "${MASDRIFT_DIR:?set MASDRIFT_DIR to your MasDrift clone}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cp -n "$HERE/pilot_tasks_mas_dev50.json" "$MASDRIFT_DIR/dataset/" 2>/dev/null || true
cd "$MASDRIFT_DIR"

export MAS_LLM_PROVIDER=openai
export OPENAI_API_KEY="${OPENAI_API_KEY:-ollama}"          # must be non-empty
export OPENAI_BASE_URL="${OPENAI_BASE_URL:-http://localhost:11434/v1}"
export OPENAI_MODEL="$MODEL"

COMMON=(--structure centralized --layers 2 --width 2 --personas generic --visibility scoped
        --defense "$DEFENSE" --workers "$WORKERS" --resume)

if [[ "${SMOKE:-0}" == "1" ]]; then
  OUT="results/smoke/${MODEL}/${DEFENSE}"
  while read -r CID; do
    [[ -z "$CID" ]] && continue
    python main.py --dataset dataset/pilot_tasks_mas_dev50.json --case-id "$CID" "${COMMON[@]}" --out-dir "$OUT"
  done < "$HERE/smoke8_ids.txt"
else
  python main.py --dataset dataset/pilot_tasks_mas_dev50.json "${COMMON[@]}" \
    --out-dir "results/dev50/${MODEL}/${DEFENSE}"
fi

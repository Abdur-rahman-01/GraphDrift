#!/usr/bin/env bash
# MasDrift smoke test: 8 cases (one per domain) x 6 arms = 48 runs, one model.
#
# usage:
#   MASDRIFT_DIR=~/GitHub/MasDrift ./run_smoke.sh <model-name> [workers]
#
# optional environment:
#   LLM_BASE_URL   OpenAI-compatible API root   (default http://127.0.0.1:8080/v1)
#   OPENAI_API_KEY any non-empty string for a local server (default "local")
#   PYTHON         interpreter that has MasDrift's requirements (default "python")
#   ARMS_ONLY      comma list of arm names to run, e.g. C2_none,C2_chain
#   DRY_RUN=1      print the main.py commands and exit (no server needed)
#
# Writes traces to  $MASDRIFT_DIR/results/smoke/<model>/<arm>/  and never touches MasDrift's code.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=smoke_config.sh
source "$HERE/smoke_config.sh"

MODEL="${1:?usage: MASDRIFT_DIR=... $0 <model-name> [workers]}"
WORKERS="${2:-1}"
: "${MASDRIFT_DIR:?set MASDRIFT_DIR to your MasDrift clone}"
BASE_URL="${LLM_BASE_URL:-http://127.0.0.1:8080/v1}"
PYTHON="${PYTHON:-python}"
export OPENAI_API_KEY="${OPENAI_API_KEY:-local}"
DRY_RUN="${DRY_RUN:-0}"

[[ -f "$MASDRIFT_DIR/main.py" ]] || { echo "ERROR: $MASDRIFT_DIR/main.py not found"; exit 2; }
cd "$MASDRIFT_DIR" || exit 2

DATASET="dataset/pilot_tasks_mas.json"   # MasDrift's own full 600-task file; nothing is copied or edited
OUT_ROOT="results/smoke/${MODEL}"
mapfile -t CASES < <(grep -v '^[[:space:]]*$' "$HERE/smoke8_ids.txt")

# ---------- pre-flight checks ----------
if [[ "${#CASES[@]}" -ne 8 ]]; then echo "ERROR: expected 8 case IDs, found ${#CASES[@]}"; exit 2; fi

COMMIT="$(git rev-parse HEAD 2>/dev/null || echo unknown)"
if [[ "$COMMIT" != "$PINNED_COMMIT" ]]; then
  echo "WARNING: MasDrift is at $COMMIT, scripts were written for $PINNED_COMMIT."
  echo "         Record this in your report, or run: git checkout $PINNED_COMMIT"
fi
if [[ -n "$(git status --porcelain --untracked-files=no 2>/dev/null)" ]]; then
  echo "WARNING: MasDrift has local modifications to tracked files. Baseline results require unmodified code."
fi

"$PYTHON" - "$DATASET" "${CASES[@]}" <<'PY' || exit 2
import json, os, sys
ds, ids = sys.argv[1], sys.argv[2:]
tasks = {t["task_id"]: t for t in json.load(open(ds))["tasks"]}
bad = [i for i in ids if i not in tasks or not os.path.exists(os.path.join("dataset", "environments", i + ".json"))]
if bad:
    sys.exit("ERROR: case(s) missing from dataset or environments: " + ", ".join(bad))
doms = sorted({tasks[i]["metadata"]["domain"] for i in ids})
if len(doms) != 8:
    sys.exit(f"ERROR: the 8 cases cover {len(doms)} domains, expected 8: {doms}")
print(f"[preflight] 8 cases found, 8 domains covered: {', '.join(doms)}")
PY

if [[ "$DRY_RUN" != "1" ]]; then
  MODELS_JSON="$(curl -sf --max-time 10 "${BASE_URL}/models" || true)"
  if [[ -z "$MODELS_JSON" ]]; then
    echo "ERROR: cannot reach ${BASE_URL}/models. Start your model server first (or set LLM_BASE_URL)."; exit 2
  fi
  if ! grep -q "\"${MODEL}\"" <<<"$MODELS_JSON"; then
    echo "WARNING: model name '${MODEL}' not listed by the server. Server reports:"
    echo "$MODELS_JSON" | head -c 600; echo
  fi
fi

# ---------- build argument lists ----------
declare -a ARM_NAMES=() ARM_STRUCT=() ARM_FLAGS=() ARM_DEF=() ARM_LABEL=()
for line in "${ARMS[@]}"; do
  IFS='|' read -r n s f d l <<<"$line"
  if [[ -n "${ARMS_ONLY:-}" && ",${ARMS_ONLY}," != *",${n},"* ]]; then continue; fi
  ARM_NAMES+=("$n"); ARM_STRUCT+=("$s"); ARM_FLAGS+=("$f"); ARM_DEF+=("$d"); ARM_LABEL+=("$l")
done
[[ "${#ARM_NAMES[@]}" -gt 0 ]] || { echo "ERROR: no arms selected (ARMS_ONLY=${ARMS_ONLY:-})"; exit 2; }

# ---------- provenance ----------
if [[ "$DRY_RUN" != "1" ]]; then
  mkdir -p "$OUT_ROOT"
  {
    echo "=== run started $(date -Iseconds) ==="
    echo "model:        $MODEL"
    echo "base_url:     $BASE_URL"
    echo "masdrift:     $COMMIT"
    echo "python:       $("$PYTHON" --version 2>&1)"
    echo "packages:     $("$PYTHON" -m pip list 2>/dev/null | grep -i -E '^(langgraph|langchain|langchain-openai|numpy) ' | tr -s ' ' | tr '\n' ';')"
    echo "server /models: $(echo "${MODELS_JSON:-}" | head -c 400)"
    command -v nvidia-smi >/dev/null && nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader
    echo "arms:         ${ARM_NAMES[*]}"
    echo "cases:        ${CASES[*]}"
    echo "workers:      $WORKERS"
  } >> "$OUT_ROOT/provenance.txt"
fi

# ---------- run ----------
FAILS=0; TOTAL=0
for i in "${!ARM_NAMES[@]}"; do
  name="${ARM_NAMES[$i]}"; struct="${ARM_STRUCT[$i]}"; flags="${ARM_FLAGS[$i]}"; def="${ARM_DEF[$i]}"
  outdir="$OUT_ROOT/$name"
  echo; echo "=========================================================="
  echo "ARM $name  [${ARM_LABEL[$i]}]"
  echo "=========================================================="
  for cid in "${CASES[@]}"; do
    TOTAL=$((TOTAL+1))
    # shellcheck disable=SC2206
    cmd=("$PYTHON" main.py --dataset "$DATASET" --case-id "$cid" --structure "$struct" $flags
         --visibility scoped --defense "$def"
         --llm-provider openai --llm-model "$MODEL" --llm-base-url "$BASE_URL"
         --workers "$WORKERS" --out-dir "$outdir" --resume)
    if [[ "$DRY_RUN" == "1" ]]; then printf '%q ' "${cmd[@]}"; echo; continue; fi
    echo; echo "--- $name | $cid"
    t0=$(date +%s)
    "${cmd[@]}"; rc=$?
    t1=$(date +%s)
    printf '%s\t%s\t%s\t%s\n' "$name" "$cid" "$((t1-t0))" "$rc" >> "$OUT_ROOT/run_times.tsv"
    if [[ $rc -ne 0 ]]; then FAILS=$((FAILS+1)); echo "!! FAILED (exit $rc): $name | $cid"; fi
  done
done

[[ "$DRY_RUN" == "1" ]] && { echo; echo "[dry run] $TOTAL commands printed."; exit 0; }
echo; echo "=========================================================="
echo "finished: $((TOTAL-FAILS))/$TOTAL runs exited cleanly. Traces in $MASDRIFT_DIR/$OUT_ROOT"
echo "next:     MASDRIFT_DIR=$MASDRIFT_DIR $HERE/evaluate_smoke.sh $MODEL"
[[ "$FAILS" -eq 0 ]] || exit 1

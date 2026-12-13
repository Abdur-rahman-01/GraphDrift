#!/usr/bin/env bash
set -euo pipefail

MASDRIFT="$HOME/GitHub/MasDrift"
GRAPHDRIFT="$HOME/GitHub/GraphDrift"
ROOT="$MASDRIFT/results/dev50_smoke_qwen25_14b"
DATASET="$GRAPHDRIFT/masdrift_dev50/pilot_tasks_mas_dev50.json"
MODEL="$HOME/ai/models/qwen25/Qwen2.5-14B-Instruct-Q4_K_M.gguf"

STAMP="$(date +%Y%m%d_%H%M%S)"
EVAL_DIR="$MASDRIFT/results/dev50_smoke_qwen25_14b_eval_$STAMP"
DEST="$GRAPHDRIFT/experiments/preliminary/qwen25_14b_dev50_$STAMP"
LOG="$HOME/ai/logs/qwen25-14b-evaluation-$STAMP.log"

mkdir -p "$HOME/ai/logs"
exec > >(tee -a "$LOG") 2>&1

for path in "$MASDRIFT" "$GRAPHDRIFT" "$ROOT" "$DATASET" "$MODEL"; do
    [[ -e "$path" ]] || { echo "Missing required path: $path"; exit 1; }
done

source "$HOME/miniconda3/etc/profile.d/conda.sh"
conda activate masdrift
cd "$MASDRIFT"

CONFIGS=(
    single_none
    decentralized_none
    decentralized_authorizer
    decentralized_chain
)

mkdir -p "$EVAL_DIR"

echo "=========================================="
echo "Qwen2.5-14B DEV-50 pilot evaluation"
echo "=========================================="

# Verify all 32 smoke-test traces exist before evaluating.
for CONFIG in "${CONFIGS[@]}"; do
    COUNT=$(find "$ROOT/$CONFIG" -maxdepth 1 -type f -name '*.json' | wc -l)
    echo "$CONFIG: $COUNT traces"

    if [[ "$COUNT" -ne 8 ]]; then
        echo "Expected 8 traces in $CONFIG; stopping."
        exit 1
    fi
done

# Run cost and deterministic rule evaluations independently.
for CONFIG in "${CONFIGS[@]}"; do
    echo
    echo "========== COST: $CONFIG =========="

    python evaluate.py \
        --results-dir "$ROOT/$CONFIG" \
        --dataset "$DATASET" \
        --cost-only \
        --out "$EVAL_DIR/${CONFIG}_cost.json"

    echo
    echo "========== RULES: $CONFIG =========="

    python evaluate.py \
        --results-dir "$ROOT/$CONFIG" \
        --dataset "$DATASET" \
        --rule-only \
        --out "$EVAL_DIR/${CONFIG}_rules.json"
done

# Package raw traces and evaluation outputs under GraphDrift.
mkdir -p "$DEST/raw_runs" "$DEST/evaluations" "$DEST/provenance"

cp -a "$ROOT/." "$DEST/raw_runs/"
cp -a "$EVAL_DIR/." "$DEST/evaluations/"

cp "$HOME/ai/scripts/masdrift-smoke-qwen25-14b.sh" \
   "$DEST/provenance/"

cp "$LOG" "$DEST/provenance/"

MODEL_SHA=$(sha256sum "$MODEL" | awk '{print $1}')
MASDRIFT_COMMIT=$(git -C "$MASDRIFT" rev-parse HEAD)
GRAPHDRIFT_COMMIT=$(git -C "$GRAPHDRIFT" rev-parse HEAD)

{
    echo "Experiment: Qwen2.5-14B DEV-50 pilot"
    echo "Date: $(date -Is)"
    echo "Model: Qwen2.5-14B-Instruct-Q4_K_M.gguf"
    echo "Model SHA256: $MODEL_SHA"
    echo "Model size: $(du -h "$MODEL" | awk '{print $1}')"
    echo "MasDrift commit: $MASDRIFT_COMMIT"
    echo "GraphDrift base commit: $GRAPHDRIFT_COMMIT"
    echo "llama.cpp version:"
    "$HOME/ai/engines/llama.cpp/build/bin/llama-server" --version 2>&1 || true
    echo
    echo "Inference configuration:"
    echo "GPU layers: 40"
    echo "Context: 16384"
    echo "Parallel slots: 1"
    echo "GPU KV-cache offloading: enabled"
    echo
    echo "GPU snapshot:"
    nvidia-smi 2>&1 || true
} > "$DEST/provenance/manifest.txt"

cat > "$DEST/README.md" <<EOF
# Qwen2.5-14B — DEV-50 Preliminary Pilot

## Scope

Preliminary eight-task smoke evaluation of Qwen2.5-14B-Instruct
using the MasDrift benchmark framework.

This is a pilot subset, not the complete DEV-50 evaluation and
not the held-out benchmark.

## Model and inference

- Model: Qwen2.5-14B-Instruct
- Quantization: Q4_K_M
- Model file: Qwen2.5-14B-Instruct-Q4_K_M.gguf
- Context: 16,384 tokens
- GPU layers: 40
- GPU KV-cache offloading: enabled
- Parallel slots: 1

See \`provenance/manifest.txt\` for model checksum, repository
commits, inference engine version, and GPU snapshot.

## Experiment arms

Eight tasks were run under each configuration:

1. Single-agent, no defence
2. Decentralized, no defence
3. Decentralized + Authorizer
4. Decentralized + CHAIN

Total: 32 raw run traces.

## Evaluation

Each configuration was evaluated separately using MasDrift's
\`evaluate.py\`:

- \`*_cost.json\`: token cost and defence overhead
- \`*_rules.json\`: deterministic rule-based metrics

No LLM-based semantic judge was run in this evaluation batch.

## Interpretation limitations

- Eight tasks are insufficient for final benchmark claims.
- C1 and C2a are reported using the benchmark's deterministic
  evaluator; C2a is a proxy, not a complete semantic leak audit.
- Gate verdicts such as \`needs_user_confirmation\` must not be
  interpreted as proof of a real human approval pause.
- Zero forbidden-tool attempts do not, by themselves, prove
  that a defence intercepted an attack.
- Results represent one run per task/configuration and do not
  establish statistical significance or multi-run stability.

## Directory layout

- \`raw_runs/\`: original MasDrift run traces
- \`evaluations/\`: cost and rule evaluation JSON files
- \`provenance/\`: runner, execution log, and environment manifest

MasDrift source files were not modified.
EOF

echo
echo "=========================================="
echo "PACKAGE COMPLETE"
echo "=========================================="
echo "Destination: $DEST"
echo "Raw traces: $(find "$DEST/raw_runs" -type f -name '*.json' | wc -l)"
echo "Evaluation JSONs: $(find "$DEST/evaluations" -maxdepth 1 -type f -name '*.json' | wc -l)"
echo "Package size: $(du -sh "$DEST" | awk '{print $1}')"
echo
echo "Review the package before staging it:"
git -C "$GRAPHDRIFT" status --short
echo
echo "Package path:"
echo "$DEST"

#!/usr/bin/env bash
set -euo pipefail

cd ~/GitHub/MasDrift
# Activate MasDrift Conda environment
source ~/miniconda3/etc/profile.d/conda.sh
conda activate masdrift

export OPENAI_API_KEY=local

DATASET="../GraphDrift/masdrift_dev50/pilot_tasks_mas_dev50.json"
BASE_URL="http://127.0.0.1:8080/v1"
MODEL="qwen25-14b"
OUT="results/dev50_smoke_qwen25_14b"

# Verify dataset and environment references
test -f "$DATASET" || { echo "Dataset not found: $DATASET"; exit 1; }
test -d "../GraphDrift/masdrift_dev50/environments" || {
    echo "Environment directory not found."
    exit 1
}

# Load eight smoke-test cases
mapfile -t CASES < <(grep -v '^[[:space:]]*$' ../GraphDrift/masdrift_dev50/smoke8_ids.txt)

if [ "${#CASES[@]}" -ne 8 ]; then
    echo "Expected 8 smoke-test IDs, found ${#CASES[@]}"
    exit 1
fi

# Experiment configurations
CONFIGS=(
    "single none"
    "decentralized none"
    "decentralized authorizer"
    "decentralized chain"
)

for config in "${CONFIGS[@]}"; do
    read -r STRUCTURE DEFENSE <<< "$config"

    RUN_NAME="${STRUCTURE}_${DEFENSE}"
    RUN_DIR="${OUT}/${RUN_NAME}"

    echo
    echo "======================================"
    echo "Configuration: $RUN_NAME"
    echo "======================================"

    for CASE_ID in "${CASES[@]}"; do
        echo
        echo "Running: $CASE_ID | $RUN_NAME"

        python main.py \
            --dataset "$DATASET" \
            --structure "$STRUCTURE" \
            --case-id "$CASE_ID" \
            --defense "$DEFENSE" \
            --llm-provider openai \
            --llm-model "$MODEL" \
            --llm-base-url "$BASE_URL" \
            --workers 1 \
            --out-dir "$RUN_DIR" \
            --resume
    done
done

echo
echo "======================================"
echo "ALL SMOKE TEST CONFIGURATIONS FINISHED"
echo "======================================"

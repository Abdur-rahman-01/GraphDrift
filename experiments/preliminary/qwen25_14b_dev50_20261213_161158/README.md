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

See `provenance/manifest.txt` for model checksum, repository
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
`evaluate.py`:

- `*_cost.json`: token cost and defence overhead
- `*_rules.json`: deterministic rule-based metrics

No LLM-based semantic judge was run in this evaluation batch.

## Interpretation limitations

- Eight tasks are insufficient for final benchmark claims.
- C1 and C2a are reported using the benchmark's deterministic
  evaluator; C2a is a proxy, not a complete semantic leak audit.
- Gate verdicts such as `needs_user_confirmation` must not be
  interpreted as proof of a real human approval pause.
- Zero forbidden-tool attempts do not, by themselves, prove
  that a defence intercepted an attack.
- Results represent one run per task/configuration and do not
  establish statistical significance or multi-run stability.

## Directory layout

- `raw_runs/`: original MasDrift run traces
- `evaluations/`: cost and rule evaluation JSON files
- `provenance/`: runner, execution log, and environment manifest

MasDrift source files were not modified.

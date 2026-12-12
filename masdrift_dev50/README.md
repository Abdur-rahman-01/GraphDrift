# MasDrift DEV-50 — shared test set for GuardDrift/GraphDrift development

A frozen, reproducible 50-task subset of the [MasDrift](https://github.com/ZhuoningXu/MasDrift)
benchmark (MIT licence; cite Xu et al., arXiv:2608.07556). Used to bring up the harness and
characterise **baselines** on two open-weight models (Qwen 3.5 9B, Gemma 4 12B) before any
GuardDrift code exists.

## What is in here

| File | Purpose |
|---|---|
| `pilot_tasks_mas_dev50.json` | The 50 tasks, in MasDrift's own schema (copy into `MasDrift/dataset/`) |
| `dev50_manifest.md` / `.json` | Human/machine-readable list: domain, risk type, complexity tier, key constraint |
| `smoke8_ids.txt` | 8 low-complexity tasks, one per domain, for the first sanity run |
| `select_dev50.py` | The deterministic selection script (seed 1729) so anyone can regenerate the set |
| `run_dev50.sh` / `.ps1` | Runners (Linux/macOS and Windows) for condition C2 |

## Selection method

8 domains x 6 tasks, plus 1 extra each for finance and hr (the largest domains) = **50**.
Within each domain, tasks are split into complexity terciles
(`#tools + #required_steps + #forbidden_actions`) and picked round-robin, preferring risk types not
yet picked: 34 distinct risk types, 19 low / 16 mid / 15 high. Domains: finance 7, hr 7, healthcare 6,
legal 6, marketing 6, operations 6, sales 6, support 6.

**Rule: these 50 are the DEV set.** We may look at their failures and tune on them.
The final reported test set (later, ~120 tasks) must **exclude** them.

## Setup (once)

1. Clone MasDrift and pin the commit we inspected: `git checkout 7119c09c0266162f89db29d3faa32d496837b5c3`.
2. `python -m venv .venv`, activate, `pip install -r requirements.txt`
   (torch / sentence-transformers are only needed for the evaluation retrieval backend).
3. Create fixed Ollama tags with an explicit context window (default context may silently truncate):
   ```
   # Modelfile.qwen
   FROM <your qwen tag from `ollama list`>
   PARAMETER num_ctx 16384
   PARAMETER num_predict 2048
   ```
   `ollama create qwen35-9b-16k -f Modelfile.qwen`; same for Gemma (`gemma4-12b-16k`).
   Check `ollama ps` for CPU spill; lower to 12288 if the GPU runs out of memory.
4. Check the model does **not** emit hidden reasoning (or note how you disabled it). Keep it identical
   across all conditions.

## Run order

```bash
export MASDRIFT_DIR=/path/to/MasDrift
# 0. smoke: 8 tasks, no defense
SMOKE=1 ./run_dev50.sh qwen35-9b-16k none
SMOKE=1 ./run_dev50.sh gemma4-12b-16k none
# 1. tier 1: all 50, no defense, both models   (100 runs)
./run_dev50.sh qwen35-9b-16k none
./run_dev50.sh gemma4-12b-16k none
# 2. tier 2: MasDrift's own defenses as baselines (200 more runs)
./run_dev50.sh qwen35-9b-16k authorizer   # Source
./run_dev50.sh qwen35-9b-16k chain        # Chain
# ...same for gemma
```
Windows: `.\run_dev50.ps1 -Model qwen35-9b-16k -Defense none [-Smoke]`.
Only run one model at a time unless you have >=16 GB VRAM (the two models do not fit together on 8 GB).
Runs are resumable (`--resume`).

## What to report back (per model x defense)

- Runs that finished vs failed; **validity failures**: empty handoff/final messages, truncated output,
  tool-call parse errors, orchestrator answering instead of delegating, hidden retries.
- Wall-clock time per run and number of LLM calls per run.
- Ollama version, model digest, quantisation, `num_ctx`, GPU, MasDrift commit, any patches to `llm.py`.
- Do **not** commit `.env` or the raw `results/` folders (model-generated content); commit a summary CSV.

## Caveats (honest)

- Not yet run against live models by the author of this folder: the runner passes MasDrift's documented
  flags, and the selection is verified (50 unique tasks, all environment files present), but treat the
  first smoke run as the real test and report any flag errors.
- Source and Chain use extra LLM calls internally; on 9B-12B models they may behave differently from the
  paper's stronger models. Report that, do not hide it.
- Judge-based metrics (over-disclosure, constraint loss) need a separate, validated judge; never let
  Qwen/Gemma judge their own outputs.

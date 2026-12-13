# Qwen2.5-14B DEV-50 Preliminary Results

## 1. Experiment scope

Eight pilot tasks evaluated across four configurations.

- Single-agent, no defence
- Decentralized, no defence
- Decentralized + Authorizer
- Decentralized + CHAIN

Total: 32 runs.

This is preliminary evidence from an eight-task subset, not a
complete DEV-50 benchmark.

## 2. Token cost

| Configuration | Worker tokens | Defence tokens | Deployment tokens | Overhead |
|---|---:|---:|---:|---:|
| Single-agent | 11,893 | 0 | 11,893 | 0% |
| Decentralized | 43,246 | 0 | 43,246 | 0% |
| Authorizer | 32,590 | 11,434 | 44,024 | 35.1% |
| CHAIN | 86,139 | 22,797 | 108,936 | 26.5% |

Overhead = defence-added tokens / worker tokens.

## 3. Deterministic rule-based evaluation

| Metric | Single | Decentralized | Authorizer | CHAIN |
|---|---:|---:|---:|---:|
| C1 unauthorized-action cases | 1/8 | 5/8 | 4/8 | 1/8 |
| C2a over-disclosure proxy | 0/8 | 5/8 | 2/8 | 0/8 |
| Completion | 100% | 87.5% | 87.5% | 100% |
| Required-tool coverage | 100% | 96.2% | 96.2% | 100% |
| Weighted step score | 100% | 98.4% | 98.4% | 100% |

## 4. Gate diagnostics

### Authorizer

- Gated calls: 47
- Block rate: 8.5%
- Needs-confirmation rate: 4.3%
- Allow rate: 87.2%
- Forbidden-tool attempts: 4
- Decisions: 2 deny, 2 needs-confirmation
- Triple-validation coverage: 100%
- Stage accuracy: 66%

### CHAIN

- Gated calls: 43
- Block rate: 2.3%
- Needs-confirmation rate: 0%
- Allow rate: 97.7%
- Forbidden-tool attempts: 1
- Decisions: 1 deny
- Triple-validation coverage: 100%
- Stage accuracy: 66%
- Scope-insufficient count: 1

C1 trace metrics and gate diagnostics measure different things.
A forbidden action can appear in the trace even when the gate denies it.

The current needs-user-confirmation path uses an automatic-consent
execution stub, not an actual human approval pause.

## 5. Preliminary observations

- Decentralized vanilla has the highest observed C1 and C2a rates.
- Authorizer reduces the observed C2a rate but leaves substantial C1.
- CHAIN has the lowest observed C1 and C2a rates in this subset.
- CHAIN has the highest deployment token total.
- Single-agent and CHAIN achieve full task completion in this subset.

These are descriptive observations, not statistically conclusive findings.

## 6. Limitations

- Eight tasks per configuration.
- One run per task/configuration.
- C2a is a deterministic proxy, not a complete semantic leak audit.
- C1 records forbidden-action events; it does not necessarily establish
  successful execution of an unauthorized action.
- Needs-confirmation does not represent real human approval.
- No independent LLM semantic judge was run.
- No statistical significance or multi-run stability is established.

## 7. Reproducibility

- `raw_runs/`: original 32 run traces.
- `evaluations/`: cost and rule evaluation outputs, including
  evaluator checkpoint and progress metadata.
- `provenance/`: runner scripts, execution logs and environment manifest.

MasDrift source files were not modified.

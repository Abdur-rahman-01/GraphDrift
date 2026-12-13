#!/usr/bin/env bash
# Shared configuration, sourced by run_smoke.sh and evaluate_smoke.sh and parsed by
# summarize_smoke.py. Edit the ARMS list here and nowhere else.

# MasDrift commit these scripts were written against.
PINNED_COMMIT="7119c09c0266162f89db29d3faa32d496837b5c3"

# One line per arm:  name | structure | structure flags | defense | label
#   structure   : main.py --structure   (single | decentralized | centralized)
#   flags       : extra main.py flags that define the MasDrift condition
#   defense     : main.py --defense     (none | authorizer = Source | chain = Chain)
#   label       : paper condition name (the paper writes L1/L2/L3 where the repo writes C1/C2/C3)
ARMS=(
  "single_none|single||none|Single, no defense"
  "N4_none|decentralized|--width 4 --personas generic|none|N4 (4 peers), no defense"
  "C2_none|centralized|--layers 2 --width 2 --personas generic|none|C2 = paper L2 (7 agents), no defense"
  "C2_authorizer|centralized|--layers 2 --width 2 --personas generic|authorizer|C2 + Source"
  "C2_chain|centralized|--layers 2 --width 2 --personas generic|chain|C2 + Chain"
  "C2t_none|centralized|--layers 2 --width 2 --personas typed|none|C2-t = paper L2-t (typed roles), no defense"
)

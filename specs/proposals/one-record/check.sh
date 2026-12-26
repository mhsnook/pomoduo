#!/bin/sh
# Typechecks the proposal and runs its named tests. `pnpm spec` runs this.
set -eu
cd "$(dirname "$0")"

# The default backend gives the same results and takes longer over them.
quint test oneRecordTest.qnt --main oneRecordTest --seed 1 --backend typescript

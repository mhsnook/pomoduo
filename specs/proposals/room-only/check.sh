#!/bin/sh
# Typechecks the proposal and runs its named tests. `pnpm spec` runs this.
set -eu
cd "$(dirname "$0")"

# The default backend takes twice as long over these.
quint test roomOnlyTest.qnt --main roomOnlyTest --seed 1 --backend typescript

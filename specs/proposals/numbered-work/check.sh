#!/bin/sh
# Typechecks the proposal and runs its named tests. `pnpm spec` runs this.
set -eu
cd "$(dirname "$0")"

# The TypeScript evaluator is quicker at many short tests. It mixes up several
# instances of one module, so the variants need the usual one.
quint test numberedWorkTest.qnt --main numberedWorkTest --seed 1 --backend typescript &
paths=$!
variants=0
quint test numberedWorkTest.qnt --main variantsTest --seed 1 || variants=1
wait "$paths"
exit $variants

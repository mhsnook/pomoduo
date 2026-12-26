#!/bin/sh
# Typechecks the proposal and runs its named tests. `pnpm spec` runs this. The
# mistakes put in on purpose are in `check-fully.sh`, to keep this to one start of
# Quint.
set -eu
cd "$(dirname "$0")"

# The TypeScript evaluator is quicker at many short tests. It mixes up several
# instances of one module, so a file run with it can have only one.
quint test numberedWorkTest.qnt --main numberedWorkTest --seed 1 --backend typescript

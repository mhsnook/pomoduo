#!/bin/sh
# Typechecks the proposal and runs its named tests. `pnpm spec` runs this.
set -eu
cd "$(dirname "$0")"

# The TypeScript evaluator is quicker at many short tests. It mixes up several
# instances of one module, so a file run with it can have only one.
quint test combinedTest.qnt --main combinedTest --seed 1 --backend typescript

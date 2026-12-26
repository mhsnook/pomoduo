#!/bin/sh
# Typechecks the proposal and runs its named tests. `pnpm spec` runs this.
set -eu
cd "$(dirname "$0")"

quint test numberedWorkTest.qnt --main numberedWorkTest --seed 1

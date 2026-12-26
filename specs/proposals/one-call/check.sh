#!/bin/sh
# Runs the proposal's named tests. `pnpm spec` runs this.
set -eu
cd "$(dirname "$0")"

quint test oneCallTest.qnt --main oneCallTest --seed 1

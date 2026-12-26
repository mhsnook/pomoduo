#!/bin/sh
# Type-checks the proposal and runs its named tests, which `pnpm spec` does too.
set -eu
cd "$(dirname "$0")"
quint test proposalTest.qnt --main proposalTest --seed 1

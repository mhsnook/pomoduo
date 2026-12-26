#!/bin/sh
# Typechecks the proposal and runs its named tests.
set -eu
cd "$(dirname "$0")"

quint test pictureTest.qnt --main pictureTest --seed 1 --backend typescript

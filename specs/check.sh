#!/bin/sh
# Typechecks the specs and runs their named tests: `pnpm spec`. What the app
# breaks today is a named test that passes.
set -eu
cd "$(dirname "$0")"

tests() {
  quint test "$1" --main "$2" --seed 1
}

quint typecheck instances.qnt
quint typecheck pomoduoTest.qnt
quint typecheck clockCheck.qnt
quint typecheck roomCheck.qnt

tests clockCheck.qnt clockCheckTest
tests roomCheck.qnt roomCheckTest
tests pomoduoTest.qnt asBuiltTest
tests pomoduoTest.qnt withFixTest
tests pomoduoTest.qnt withFixUndoneTest
tests pomoduoTest.qnt mistakesTest

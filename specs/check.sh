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
tests pomoduoTest.qnt mistakesTest

# Each proposal checks itself. They run side by side to keep this under a minute.
pids=""
for check in proposals/*/check.sh; do
  [ -f "$check" ] || continue
  sh "$check" > "$check.log" 2>&1 &
  pids="$pids $!:$check"
done
failed=0
for entry in $pids; do
  if ! wait "${entry%%:*}"; then failed=1; fi
  cat "${entry#*:}.log"
  rm -f "${entry#*:}.log"
done
exit $failed

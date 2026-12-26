#!/bin/sh
# Type-checks the proposal and runs its named tests: `pnpm spec` runs this. The
# TypeScript evaluator is the quicker one here, because the other starts again for
# each test. The two run side by side to save time.
set -eu
cd "$(dirname "$0")"

tests() {
  quint test "$1" --main "$2" --seed 1 --backend typescript
}

tests intentionTest.qnt intentionTest > intentionTest.log 2>&1 &
failed=0
tests checkTest.qnt checkTest || failed=1
wait $! || failed=1
cat intentionTest.log
rm -f intentionTest.log
exit $failed

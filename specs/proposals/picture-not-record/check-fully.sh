#!/bin/sh
# Random runs with fixed seeds, then every run of a small model, each stopped after
# five minutes. The last part needs Java. `pnpm spec` does not run this.
set -eu
cd "$(dirname "$0")"
trap 'rm -rf _apalache-out' EXIT

promise3="noWorkLost noWorkTwice noWorkMerged onePomoOpen everyMinuteCounted pageHearsEveryChange"
always="filedStaysFiled ignoringChangesNothing noAnswerGuessed cardNeedsNoRoom \
  pressesAreAnswered devicesAgree friendSeesNothingFromABreak"

# instance, what can happen, then the properties that must hold
runs() {
  main=$1 step=$2
  shift 2
  echo "$main, $step: $*"
  timeout 300 quint run instances.qnt --main "$main" --step "$step" --invariants "$@" \
    --max-steps 50 --max-samples 3000 --seed 1 --verbosity 1
}

quint test aloneAsBuilt.qnt --main aloneAsBuilt --seed 1
runs pictureOfTwo withOvertaking $promise3 $always
runs pictureOfTwo withDropouts $promise3 $always
runs pictureOfTwo step onePomoOpen pageHearsEveryChange $always
runs pictureAlone withDropouts $promise3 $always
runs pictureAlone step onePomoOpen pageHearsEveryChange $always

# instance, init, then the properties
all_runs() {
  main=$1 init=$2
  shift 2
  timeout 300 quint verify instances.qnt --main "$main" --init "$init" --step withDropouts \
    --invariants "$@" --backend tlc --verbosity 1
}

echo "pictureSmall, withDropouts, every run: $promise3 $always"
all_runs pictureSmall init $promise3 $always
echo "The same with PressIsRecorded put in, which has to be noticed"
all_runs pictureSpoiled initSpoiled noWorkLost 2>&1 | grep -F "[violation]"
